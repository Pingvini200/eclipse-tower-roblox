--!strict
-- Client audio controller with safe asset hooks (replace SoundIds with your own uploaded Roblox audio)
local SoundService = game:GetService("SoundService")

local SoundController = {}
SoundController.Enabled = true

-- Optional Roblox audio IDs (leave empty string to stay silent until you upload custom SFX)
local SOUND_IDS: { [string]: string } = {
	click = "rbxassetid://6895079853",
	roll = "rbxassetid://4612375233",
	ult = "rbxassetid://9114221895",
	qte = "rbxassetid://6895079853",
}

function SoundController.Play(name: string, volume: number?)
	if not SoundController.Enabled then
		return
	end
	local id = SOUND_IDS[name]
	if not id or id == "" then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume or 0.45
	s.Parent = SoundService
	s:Play()
	s.Ended:Connect(function()
		s:Destroy()
	end)
end

return SoundController
