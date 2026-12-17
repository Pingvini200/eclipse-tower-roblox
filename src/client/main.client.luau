--!strict
-- ECLIPSE TOWER Client Entry Point
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local UIController = require(script.Parent.UIController)

UIController.Init()

local function updateCamera(battleState: any)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	if battleState and battleState.screen == "battle" and battleState.battleCamCF then
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = battleState.battleCamCF
	else
		cam.CameraType = Enum.CameraType.Custom
	end
end

-- Server -> Client event listeners
Net.Get("ProfileUpdated").OnClientEvent:Connect(function(profile)
	UIController.SetProfile(profile)
end)

Net.Get("PartyUpdated").OnClientEvent:Connect(function(parties)
	UIController.SetParties(parties)
end)

Net.Get("CombatState").OnClientEvent:Connect(function(battleState)
	updateCamera(battleState)
	UIController.SetBattleState(battleState)
end)

Net.Get("QtePrompt").OnClientEvent:Connect(function(qteData)
	UIController.ShowQte(qteData)
end)

Net.Get("CutInEvent").OnClientEvent:Connect(function(cutInData)
	UIController.ShowCutIn(cutInData)
end)

Net.Get("ToastMessage").OnClientEvent:Connect(function(msg, kind)
	UIController.ShowToast(msg, kind)
end)

-- Spacebar hotkey for QTE attacks & parries
UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end
	if input.KeyCode == Enum.KeyCode.Space then
		UIController.TriggerQteHit()
	end
end)

-- Request initial profile & party list
Net.Get("RequestProfile"):FireServer()
print("[ECLIPSE TOWER] Client ready!")
