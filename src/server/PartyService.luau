--!strict
-- Co-op Party Manager (1-4 players) with optional AI squadmates for solo testing
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local ProfileService = require(script.Parent.ProfileService)

export type Party = {
	id: string,
	leaderId: number,
	memberIds: { number },
	fillWithAI: boolean,
	inRun: boolean,
}

local PartyService = {}
local parties: { [string]: Party } = {}
local playerPartyMap: { [number]: string } = {}
local nextPartySeq = 1

local function serializeParties(): { any }
	local out = {}
	for _, p in pairs(parties) do
		local members = {}
		for _, uid in ipairs(p.memberIds) do
			local plr = Players:GetPlayerByUserId(uid)
			if plr then
				local prof = ProfileService.Get(plr)
				table.insert(members, {
					userId = uid,
					name = plr.Name,
					classId = prof.equippedClass,
					isLeader = (uid == p.leaderId),
				})
			end
		end
		table.insert(out, {
			id = p.id,
			leaderId = p.leaderId,
			members = members,
			fillWithAI = p.fillWithAI,
			inRun = p.inRun,
		})
	end
	return out
end

function PartyService.Broadcast()
	local payload = serializeParties()
	Net.Get("PartyUpdated"):FireAllClients(payload)
end

function PartyService.GetPlayerParty(player: Player): Party?
	local pid = playerPartyMap[player.UserId]
	return if pid then parties[pid] else nil
end

function PartyService.Leave(player: Player)
	local pid = playerPartyMap[player.UserId]
	if not pid then
		return
	end
	playerPartyMap[player.UserId] = nil
	local party = parties[pid]
	if not party then
		return
	end

	for i, uid in ipairs(party.memberIds) do
		if uid == player.UserId then
			table.remove(party.memberIds, i)
			break
		end
	end

	if #party.memberIds == 0 then
		parties[pid] = nil
	elseif party.leaderId == player.UserId then
		party.leaderId = party.memberIds[1]
	end
	PartyService.Broadcast()
end

function PartyService.Create(player: Player, fillWithAI: boolean?): Party
	PartyService.Leave(player)
	local pid = "party_" .. tostring(nextPartySeq)
	nextPartySeq += 1

	local party: Party = {
		id = pid,
		leaderId = player.UserId,
		memberIds = { player.UserId },
		fillWithAI = if fillWithAI ~= nil then fillWithAI else true,
		inRun = false,
	}
	parties[pid] = party
	playerPartyMap[player.UserId] = pid
	PartyService.Broadcast()
	return party
end

function PartyService.Join(player: Player, partyId: string)
	local party = parties[partyId]
	if not party then
		Net.Get("ToastMessage"):FireClient(player, "Пати не найдена.", "error")
		return
	end
	if party.inRun then
		Net.Get("ToastMessage"):FireClient(player, "Эта пати уже в Башне!", "warning")
		return
	end
	if #party.memberIds >= 4 then
		Net.Get("ToastMessage"):FireClient(player, "Пати заполнена (макс. 4 игрока).", "warning")
		return
	end
	PartyService.Leave(player)
	table.insert(party.memberIds, player.UserId)
	playerPartyMap[player.UserId] = partyId
	PartyService.Broadcast()
end

function PartyService.ToggleAI(player: Player)
	local party = PartyService.GetPlayerParty(player)
	if not party or party.leaderId ~= player.UserId then
		return
	end
	party.fillWithAI = not party.fillWithAI
	PartyService.Broadcast()
end

function PartyService.GetMemberPlayers(party: Party): { Player }
	local result: { Player } = {}
	for _, uid in ipairs(party.memberIds) do
		local plr = Players:GetPlayerByUserId(uid)
		if plr then
			table.insert(result, plr)
		end
	end
	return result
end

return PartyService
