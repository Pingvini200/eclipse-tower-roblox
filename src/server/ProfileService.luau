--!strict
-- Player profile persistence (DataStore with automatic Studio fallback), Pity Rerolls & Promo Codes
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Classes = require(Shared:WaitForChild("Classes"))
local Net = require(Shared:WaitForChild("Net"))

export type PlayerProfile = {
	rerolls: number,
	shards: number,
	pity: number,
	equippedClass: string,
	unlockedClasses: { [string]: boolean },
	redeemedCodes: { [string]: boolean },
	runsCleared: number,
}

local PROMO_CODES: { [string]: number } = {
	RELEASE = 15,
	GRIM = 10,
	ANIME2026 = 15,
}

local ProfileService = {}
local profiles: { [number]: PlayerProfile } = {}
local store: DataStore? = nil

do
	local ok, ds = pcall(function()
		return DataStoreService:GetDataStore("EclipseTower_Profiles_v1")
	end)
	if ok then
		store = ds
	else
		warn("[ProfileService] DataStore unavailable (Studio API access off) — running in-memory test mode.")
	end
end

local function createDefaultProfile(): PlayerProfile
	return {
		rerolls = 30,
		shards = 0,
		pity = 0,
		equippedClass = "stormblade",
		unlockedClasses = {
			healer = true,
			swordsman = true,
			ogre = true,
			stormblade = true,
		},
		redeemedCodes = {},
		runsCleared = 0,
	}
end

function ProfileService.Load(player: Player): PlayerProfile
	local data: PlayerProfile? = nil
	if store then
		local ok, loaded = pcall(function()
			return (store :: DataStore):GetAsync("u_" .. tostring(player.UserId))
		end)
		if ok and type(loaded) == "table" then
			data = loaded :: PlayerProfile
		end
	end

	local profile = data or createDefaultProfile()
	-- Ensure defaults exist if schema evolves
	profile.unlockedClasses = profile.unlockedClasses or { healer = true, ogre = true }
	profile.redeemedCodes = profile.redeemedCodes or {}
	profile.rerolls = profile.rerolls or 30
	profile.shards = profile.shards or 0
	profile.pity = profile.pity or 0
	profile.runsCleared = profile.runsCleared or 0
	if not profile.equippedClass or not Classes.ById[profile.equippedClass] then
		profile.equippedClass = "ogre"
	end

	profiles[player.UserId] = profile
	ProfileService.Sync(player)
	return profile
end

function ProfileService.Save(player: Player)
	local profile = profiles[player.UserId]
	if not profile or not store then
		return
	end
	pcall(function()
		(store :: DataStore):SetAsync("u_" .. tostring(player.UserId), profile)
	end)
end

function ProfileService.Unload(player: Player)
	ProfileService.Save(player)
	profiles[player.UserId] = nil
end

function ProfileService.Get(player: Player): PlayerProfile
	return profiles[player.UserId] or ProfileService.Load(player)
end

function ProfileService.Sync(player: Player)
	local profile = profiles[player.UserId]
	if not profile then
		return
	end
	Net.Get("ProfileUpdated"):FireClient(player, profile)
end

function ProfileService.RollClass(player: Player)
	local profile = ProfileService.Get(player)
	if profile.rerolls <= 0 then
		Net.Get("ToastMessage"):FireClient(player, "Недостаточно рероллов! Используй код RELEASE.", "error")
		return
	end

	profile.rerolls -= 1
	profile.pity += 1

	local rolled, resetPity = Classes.RollWithPity(profile.pity)
	if resetPity then
		profile.pity = 0
	end

	local isNew = not profile.unlockedClasses[rolled.id]
	profile.unlockedClasses[rolled.id] = true
	profile.equippedClass = rolled.id

	ProfileService.Sync(player)
	local msg = string.format(
		"🎲 Выпал класс: %s (%s)%s",
		rolled.name,
		rolled.rarity,
		isNew and " [НОВЫЙ!]" or ""
	)
	Net.Get("ToastMessage"):FireClient(player, msg, (rolled.rarity == "Mythic" or rolled.rarity == "Legendary") and "warning" or "success")
end

function ProfileService.EquipClass(player: Player, classId: string)
	local profile = ProfileService.Get(player)
	if not Classes.ById[classId] then
		return
	end
	if not profile.unlockedClasses[classId] then
		Net.Get("ToastMessage"):FireClient(player, "Класс ещё не открыт — выбей его в рероллах!", "error")
		return
	end
	profile.equippedClass = classId
	ProfileService.Sync(player)
end

function ProfileService.RedeemCode(player: Player, rawCode: string)
	local profile = ProfileService.Get(player)
	local code = string.upper(string.gsub(rawCode, "%s+", ""))
	if code == "" then
		return
	end
	if profile.redeemedCodes[code] then
		Net.Get("ToastMessage"):FireClient(player, "Код " .. code .. " уже использован!", "warning")
		return
	end
	local reward = PROMO_CODES[code]
	if not reward then
		Net.Get("ToastMessage"):FireClient(player, "Неизвестный код. Попробуй: RELEASE", "error")
		return
	end
	profile.redeemedCodes[code] = true
	profile.rerolls += reward
	ProfileService.Sync(player)
	Net.Get("ToastMessage"):FireClient(player, string.format("✅ Код %s: +%d рероллов!", code, reward), "success")
end

function ProfileService.GrantRunReward(player: Player, won: boolean, partySize: number)
	local profile = ProfileService.Get(player)
	local coopMult = 1 + math.max(0, partySize - 1) * 0.20 -- +20% per friend (Intentional Co-Play!)
	local bonusRolls = won and 10 or 3
	local bonusShards = math.round((won and 120 or 35) * coopMult)

	profile.rerolls += bonusRolls
	profile.shards += bonusShards
	if won then
		profile.runsCleared += 1
	end
	ProfileService.Sync(player)
end

return ProfileService
