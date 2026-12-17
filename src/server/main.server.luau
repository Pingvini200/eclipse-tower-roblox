--!strict
-- ECLIPSE TOWER Server Entry Point
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))

-- 1. Create RemoteEvents first
Net.Init()

local ProfileService = require(script.Parent.ProfileService)
local PartyService = require(script.Parent.PartyService)
local ArenaBuilder = require(script.Parent.ArenaBuilder)
local CombatEngine = require(script.Parent.CombatEngine)

-- 2. Build 3D test arena in Workspace
ArenaBuilder.Init()

-- 3. Player lifecycle
Players.PlayerAdded:Connect(function(player: Player)
	ProfileService.Load(player)
	PartyService.Broadcast()
end)

Players.PlayerRemoving:Connect(function(player: Player)
	CombatEngine.OnPlayerRemoving(player)
	PartyService.Leave(player)
	ProfileService.Unload(player)
end)

game:BindToClose(function()
	for _, plr in ipairs(Players:GetPlayers()) do
		ProfileService.Save(plr)
	end
end)

-- 4. Route Client RemoteEvents
Net.Get("RequestProfile").OnServerEvent:Connect(function(player: Player)
	ProfileService.Sync(player)
	PartyService.Broadcast()
end)

Net.Get("RollClass").OnServerEvent:Connect(function(player: Player)
	ProfileService.RollClass(player)
end)

Net.Get("EquipClass").OnServerEvent:Connect(function(player: Player, classId: any)
	if type(classId) == "string" then
		ProfileService.EquipClass(player, classId)
	end
end)

Net.Get("RedeemCode").OnServerEvent:Connect(function(player: Player, code: any)
	if type(code) == "string" then
		ProfileService.RedeemCode(player, code)
	end
end)

Net.Get("PartyAction").OnServerEvent:Connect(function(player: Player, payload: any)
	if type(payload) ~= "table" then
		return
	end
	if payload.action == "create" then
		PartyService.Create(player, payload.fillWithAI)
	elseif payload.action == "join" and type(payload.partyId) == "string" then
		PartyService.Join(player, payload.partyId)
	elseif payload.action == "leave" then
		PartyService.Leave(player)
	elseif payload.action == "toggle_ai" then
		PartyService.ToggleAI(player)
	elseif payload.action == "start" then
		local party = PartyService.GetPlayerParty(player)
		if not party then
			party = PartyService.Create(player, true)
		end
		if party and party.leaderId == player.UserId and not party.inRun then
			CombatEngine.StartRun(party)
		end
	end
end)

Net.Get("CombatAction").OnServerEvent:Connect(function(player: Player, payload: any)
	if type(payload) == "table" then
		CombatEngine.HandleCombatAction(player, payload)
	end
end)

Net.Get("QteResponse").OnServerEvent:Connect(function(player: Player, token: any, pos: any)
	if type(token) == "string" and type(pos) == "number" then
		CombatEngine.HandleQteResponse(player, token, pos)
	end
end)

Net.Get("ShufflePick").OnServerEvent:Connect(function(player: Player, cardId: any)
	if type(cardId) == "string" then
		CombatEngine.HandleShufflePick(player, cardId)
	end
end)

Net.Get("EventPick").OnServerEvent:Connect(function(player: Player, choice: any)
	if type(choice) == "string" then
		CombatEngine.HandleEventPick(player, choice)
	end
end)

Net.Get("ReturnLobby").OnServerEvent:Connect(function(player: Player)
	CombatEngine.ReturnToLobby(player)
end)

print("[ECLIPSE TOWER] Server initialized successfully!")
