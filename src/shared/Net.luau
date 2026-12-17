--!strict
-- Centralized RemoteEvent registry for Client <-> Server communication
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local EVENT_NAMES = {
	-- Lobby / Profile / Gacha
	"RequestProfile",
	"ProfileUpdated",
	"RollClass",
	"EquipClass",
	"RedeemCode",
	"ToastMessage",

	-- Party / Co-op
	"PartyAction", -- create | join | leave | start
	"PartyUpdated",

	-- Combat / QTE / Shuffle / Event
	"CombatState",      -- Server -> Clients: full snapshot of active battle/run
	"CombatAction",     -- Client -> Server: skill | pass | chain_burst | select_part
	"QtePrompt",        -- Server -> Client(s): show QTE timing bar
	"QteResponse",      -- Client -> Server: submit timing hit
	"CutInEvent",       -- Server -> Clients: anime ultimate cut-in overlay
	"ShufflePick",      -- Client -> Server: choose Shuffle Time card
	"EventPick",        -- Client -> Server: rest | coin
	"ReturnLobby",      -- Client -> Server: exit completed run
}

local Net = {}
local remotesFolder: Folder? = nil

local function getFolder(): Folder
	if remotesFolder then
		return remotesFolder
	end
	if RunService:IsServer() then
		local existing = ReplicatedStorage:FindFirstChild("EclipseRemotes")
		if existing and existing:IsA("Folder") then
			remotesFolder = existing
		else
			local folder = Instance.new("Folder")
			folder.Name = "EclipseRemotes"
			folder.Parent = ReplicatedStorage
			remotesFolder = folder
		end
		for _, name in ipairs(EVENT_NAMES) do
			if not (remotesFolder :: Folder):FindFirstChild(name) then
				local re = Instance.new("RemoteEvent")
				re.Name = name
				re.Parent = remotesFolder
			end
		end
	else
		remotesFolder = ReplicatedStorage:WaitForChild("EclipseRemotes") :: Folder
	end
	return remotesFolder :: Folder
end

function Net.Init()
	getFolder()
end

function Net.Get(name: string): RemoteEvent
	local folder = getFolder()
	if RunService:IsServer() then
		return folder:FindFirstChild(name) :: RemoteEvent
	end
	return folder:WaitForChild(name) :: RemoteEvent
end

return Net
