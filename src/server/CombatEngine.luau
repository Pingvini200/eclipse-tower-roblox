--!strict
-- Server-Authoritative Turn-Based Roguelike Combat Engine
-- Implements Press Turn (0.5/1.0 gems), Multi-Part Limb Breaking, Server-Verified QTE,
-- Co-op Chain Burst, AI Squadmates, Shuffle Time, and Floor Events.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local Classes = require(Shared:WaitForChild("Classes"))
local Elements = require(Shared:WaitForChild("Elements"))
local Encounters = require(Shared:WaitForChild("Encounters"))
local ShuffleCards = require(Shared:WaitForChild("ShuffleCards"))
local Net = require(Shared:WaitForChild("Net"))

local ProfileService = require(script.Parent.ProfileService)
local PartyService = require(script.Parent.PartyService)
local ArenaBuilder = require(script.Parent.ArenaBuilder)

type HeroUnit = {
	uid: string,
	userId: number?, -- nil if AI squadmate
	name: string,
	classId: string,
	isAI: boolean,
	maxHp: number,
	hp: number,
	maxSp: number,
	sp: number,
	atk: number,
	def: number,
	crit: number,
	shield: number,
	gutsUsed: boolean,
	buffs: { atk: number, def: number, crit: number, turns: number },
}

type EnemyPartState = {
	id: "legs" | "arms" | "core",
	name: string,
	role: string,
	maxHp: number,
	hp: number,
	weak: { Types.ElementId },
	resist: { Types.ElementId },
	isCore: boolean?,
	broken: boolean,
}

type EnemyIntent = {
	intentType: "normal" | "special",
	name: string,
	dmgMult: number,
	aoe: boolean,
	desc: string,
}

type ActiveRun = {
	partyId: string,
	memberIds: { number },
	screen: "battle" | "shuffle" | "event" | "victory" | "defeat",
	floorIdx: number,
	heroes: { HeroUnit },
	synergy: number,
	mods: {
		extraTurn: number,
		limbMult: number,
		critHeal: number,
		weakSp: number,
		dmgMult: number,
		critBonus: number,
		synergyMult: number,
	},
	relics: { { id: string, title: string } },
	stats: {
		totalDamage: number,
		weaknessesHit: number,
		critsLanded: number,
		partsBroken: number,
		parriesPerfect: number,
	},
	-- Battle fields
	zone: string,
	subtitle: string,
	round: number,
	phase: "player" | "busy" | "enemy",
	maxTurns: number,
	turnGems: { Types.TurnGemState },
	activeHeroIdx: number,
	selectedPartId: string,
	enemy: {
		name: string,
		title: string,
		atk: number,
		specialName: string,
		isBoss: boolean,
		color: Color3,
		parts: { EnemyPartState },
		debuffs: { defDown: number, turns: number },
		intent: EnemyIntent,
	}?,
	log: { string },
	-- Shuffle & Event fields
	shuffleChoices: { Types.ShuffleCardDef }?,
	eventResult: { title: string, text: string }?,
	-- Pending QTE
	pendingQte: {
		token: string,
		expectedUserIds: { [number]: boolean },
		results: { [number]: Types.QteGrade },
		center: number,
		perfHalf: number,
		goodHalf: number,
		speed: number,
		startedAt: number,
	}?,
}

local CombatEngine = {}
local runsByParty: { [string]: ActiveRun } = {}
local playerRunMap: { [number]: string } = {}

local AI_FALLBACK_CLASSES = { "ogre", "healer", "swordsman", "stormblade" }

local function getRunPlayers(run: ActiveRun): { Player }
	local out: { Player } = {}
	for _, uid in ipairs(run.memberIds) do
		local plr = Players:GetPlayerByUserId(uid)
		if plr then
			table.insert(out, plr)
		end
	end
	return out
end

local function addLog(run: ActiveRun, msg: string)
	table.insert(run.log, 1, msg)
	if #run.log > 20 then
		table.remove(run.log)
	end
end

local function broadcastRun(run: ActiveRun)
	local camCF, _ = ArenaBuilder.GetBattleCameraCFrames()
	local payload = {
		screen = run.screen,
		floorIdx = run.floorIdx,
		zone = run.zone,
		subtitle = run.subtitle,
		round = run.round,
		phase = run.phase,
		turnGems = run.turnGems,
		activeHeroIdx = run.activeHeroIdx,
		selectedPartId = run.selectedPartId,
		synergy = run.synergy,
		heroes = run.heroes,
		enemy = run.enemy,
		relics = run.relics,
		log = run.log,
		shuffleChoices = run.shuffleChoices,
		eventResult = run.eventResult,
		stats = run.stats,
		battleCamCF = camCF,
	}
	local remote = Net.Get("CombatState")
	for _, plr in ipairs(getRunPlayers(run)) do
		remote:FireClient(plr, payload)
	end
end

local function pickEnemyIntent(enemy: any): EnemyIntent
	local armsBroken = false
	for _, p in ipairs(enemy.parts) do
		if p.id == "arms" and p.broken then
			armsBroken = true
		end
	end
	if not armsBroken and math.random() < 0.48 then
		return {
			intentType = "special",
			name = enemy.specialName,
			dmgMult = enemy.isBoss and 1.35 or 1.28,
			aoe = enemy.isBoss,
			desc = enemy.isBoss and "Мощная АоЕ атака! Сломай Когти!" or "Тяжёлый удар! Сломай Руку/Оружие!",
		}
	end
	return {
		intentType = "normal",
		name = "Яростный Выпад",
		dmgMult = 1.0,
		aoe = false,
		desc = "Атака по одному герою (можно спарировать!).",
	}
end

local function consumeTurn(run: ActiveRun, isHalf: boolean)
	local gems = run.turnGems
	if isHalf then
		for i, g in ipairs(gems) do
			if g == "full" then
				gems[i] = "half"
				return
			end
		end
		for i, g in ipairs(gems) do
			if g == "half" then
				gems[i] = "empty"
				return
			end
		end
	else
		for i, g in ipairs(gems) do
			if g == "half" then
				gems[i] = "empty"
				return
			end
		end
		for i, g in ipairs(gems) do
			if g == "full" then
				gems[i] = "empty"
				return
			end
		end
	end
end

local function hasTurnsLeft(run: ActiveRun): boolean
	for _, g in ipairs(run.turnGems) do
		if g ~= "empty" then
			return true
		end
	end
	return false
end

local function advanceActiveHero(run: ActiveRun)
	local n = #run.heroes
	for offset = 1, n do
		local idx = ((run.activeHeroIdx - 1 + offset) % n) + 1
		if run.heroes[idx].hp > 0 then
			run.activeHeroIdx = idx
			return
		end
	end
end

local function ensureValidTarget(run: ActiveRun)
	if not run.enemy then
		return
	end
	for _, p in ipairs(run.enemy.parts) do
		if p.id == run.selectedPartId and not p.broken then
			return
		end
	end
	for _, p in ipairs(run.enemy.parts) do
		if not p.broken then
			run.selectedPartId = p.id
			return
		end
	end
end

-- Server-timed QTE prompt (validates elapsed time against moving cursor speed)
local function runServerQte(
	run: ActiveRun,
	targetPlayers: { Player },
	mode: "attack" | "parry",
	title: string,
	desc: string,
	speed: number
): Types.QteGrade
	if #targetPlayers == 0 then
		return "good"
	end

	local token = tostring(os.clock()) .. "_" .. tostring(math.random(1000, 9999))
	local center = 52 + math.random() * 20
	local perfHalf = mode == "parry" and 9.0 or 8.0
	local goodHalf = mode == "parry" and 18.5 or 17.5

	local expected: { [number]: boolean } = {}
	for _, plr in ipairs(targetPlayers) do
		expected[plr.UserId] = true
	end

	run.pendingQte = {
		token = token,
		expectedUserIds = expected,
		results = {},
		center = center,
		perfHalf = perfHalf,
		goodHalf = goodHalf,
		speed = speed,
		startedAt = os.clock(),
	}

	local qteRemote = Net.Get("QtePrompt")
	for _, plr in ipairs(targetPlayers) do
		qteRemote:FireClient(plr, {
			token = token,
			mode = mode,
			title = title,
			desc = desc,
			center = center,
			perfHalf = perfHalf,
			goodHalf = goodHalf,
			speed = speed,
		})
	end

	local maxDuration = (1.0 / speed) + 0.35
	local deadline = os.clock() + maxDuration
	while os.clock() < deadline do
		local pq = run.pendingQte
		if not pq then
			break
		end
		local allDone = true
		for uid in pairs(pq.expectedUserIds) do
			if not pq.results[uid] then
				allDone = false
				break
			end
		end
		if allDone then
			break
		end
		task.wait(0.05)
	end

	-- Pick best grade among participating players (co-op friendly!)
	local best: Types.QteGrade = "miss"
	if run.pendingQte then
		for _, grade in pairs(run.pendingQte.results) do
			if grade == "perfect" then
				best = "perfect"
				break
			elseif grade == "good" then
				best = "good"
			end
		end
	end
	run.pendingQte = nil
	return best
end

function CombatEngine.HandleQteResponse(player: Player, token: string, clientPos: number)
	local pid = playerRunMap[player.UserId]
	if not pid then
		return
	end
	local run = runsByParty[pid]
	if not run or not run.pendingQte then
		return
	end
	local pq = run.pendingQte
	if pq.token ~= token or not pq.expectedUserIds[player.UserId] or pq.results[player.UserId] then
		return
	end

	-- Server-side sanity verification (tolerates normal network latency)
	local elapsed = os.clock() - pq.startedAt
	local serverExpectedPos = elapsed * 100 * pq.speed
	local clampedPos = if math.abs(clientPos - serverExpectedPos) <= 24 then clientPos else serverExpectedPos
	local dist = math.abs(clampedPos - pq.center)

	if dist <= pq.perfHalf then
		pq.results[player.UserId] = "perfect"
	elseif dist <= pq.goodHalf then
		pq.results[player.UserId] = "good"
	else
		pq.results[player.UserId] = "miss"
	end
end

-- Forward declarations
local enterFloor: (ActiveRun, number) -> ()
local finishPlayerAction: (ActiveRun) -> ()
local executeSkill: (ActiveRun, HeroUnit, Types.SkillDef, Player?) -> ()

local function endRun(run: ActiveRun, won: boolean)
	run.screen = won and "victory" or "defeat"
	run.phase = "busy"
	ArenaBuilder.ClearBoss()

	local humanCount = #run.memberIds
	for _, plr in ipairs(getRunPlayers(run)) do
		ProfileService.GrantRunReward(plr, won, humanCount)
	end
	broadcastRun(run)
end

local function handleBattleWin(run: ActiveRun)
	ArenaBuilder.ClearBoss()
	if run.floorIdx + 1 > #Encounters then
		endRun(run, true)
		return
	end
	run.shuffleChoices = ShuffleCards.PickRandom(3)
	run.screen = "shuffle"
	run.phase = "player"
	broadcastRun(run)
end

local function runEnemyTurn(run: ActiveRun)
	local enemy = run.enemy
	if not enemy then
		return
	end
	run.phase = "enemy"
	broadcastRun(run)
	task.wait(0.45)

	local aliveHeroes: { HeroUnit } = {}
	for _, h in ipairs(run.heroes) do
		if h.hp > 0 then
			table.insert(aliveHeroes, h)
		end
	end
	if #aliveHeroes == 0 then
		endRun(run, false)
		return
	end

	local intent = enemy.intent
	local targets: { HeroUnit } = if intent.aoe
		then aliveHeroes
		else { aliveHeroes[math.random(1, #aliveHeroes)] }

	-- Send Parry QTE to targeted human players (or leader if AI targeted)
	local parryPlayers: { Player } = {}
	for _, h in ipairs(targets) do
		if h.userId then
			local plr = Players:GetPlayerByUserId(h.userId)
			if plr then
				table.insert(parryPlayers, plr)
			end
		end
	end
	if #parryPlayers == 0 then
		local humans = getRunPlayers(run)
		if humans[1] then
			table.insert(parryPlayers, humans[1])
		end
	end

	local parryGrade = runServerQte(
		run,
		parryPlayers,
		"parry",
		string.format("%s: «%s»", enemy.name, intent.name),
		"Поймай золотую зону: -65% урона + 18% Chain Burst!",
		intent.intentType == "special" and 1.18 or 1.05
	)

	local dmgMult = 1.0
	if parryGrade == "perfect" then
		dmgMult = 0.35
		run.stats.parriesPerfect += 1
		run.synergy = math.min(100, run.synergy + 18)
		addLog(run, "🛡 ИДЕАЛЬНОЕ ПАРИРОВАНИЕ! Урон снижен на 65%, +18% Chain Burst!")
	elseif parryGrade == "good" then
		dmgMult = 0.70
		run.synergy = math.min(100, run.synergy + 8)
		addLog(run, "🛡 Блок! Урон снижен на 30%.")
	end

	local legsBroken = false
	for _, p in ipairs(enemy.parts) do
		if p.id == "legs" and p.broken then
			legsBroken = true
		end
	end

	for _, h in ipairs(targets) do
		local raw = enemy.atk * intent.dmgMult * dmgMult * (legsBroken and 0.85 or 1.0)
		raw *= (1 - (h.buffs.def or 0))
		raw = math.max(4, math.round(raw - h.def * 0.35))

		local rem = raw
		if h.shield > 0 then
			local absorbed = math.min(h.shield, rem)
			h.shield -= absorbed
			rem -= absorbed
		end

		h.hp = math.max(0, h.hp - rem)
		if h.hp == 0 and h.classId == "swordsman" and not h.gutsUsed then
			h.hp = 1
			h.gutsUsed = true
			h.buffs.atk = math.max(h.buffs.atk, 0.40)
			h.buffs.turns = math.max(h.buffs.turns, 2)
			addLog(run, "🔥 " .. h.name .. " выжил с 1 HP (Berserker Will)!")
		end
	end

	addLog(run, string.format("👹 %s использовал «%s».", enemy.name, intent.name))

	local anyAlive = false
	for _, h in ipairs(run.heroes) do
		if h.hp > 0 then
			anyAlive = true
			break
		end
	end
	if not anyAlive then
		endRun(run, false)
		return
	end

	-- Next player round
	run.round += 1
	if enemy.debuffs.turns > 0 then
		enemy.debuffs.turns -= 1
		if enemy.debuffs.turns == 0 then
			enemy.debuffs.defDown = 0
		end
	end

	local hasHealer = false
	for _, h in ipairs(run.heroes) do
		if h.hp > 0 and h.classId == "healer" then
			hasHealer = true
		end
	end

	for _, h in ipairs(run.heroes) do
		if h.buffs.turns > 0 then
			h.buffs.turns -= 1
			if h.buffs.turns == 0 then
				h.buffs = { atk = 0, def = 0, crit = 0, turns = 0 }
			end
		end
		if h.hp > 0 and hasHealer then
			h.hp = math.min(h.maxHp, h.hp + 6)
			h.sp = math.min(h.maxSp, h.sp + 4)
		end
	end

	enemy.intent = pickEnemyIntent(enemy)
	run.turnGems = table.create(run.maxTurns, "full")
	for i, h in ipairs(run.heroes) do
		if h.hp > 0 then
			run.activeHeroIdx = i
			break
		end
	end
	run.phase = "player"
	broadcastRun(run)

	local nextHero = run.heroes[run.activeHeroIdx]
	if nextHero and nextHero.isAI then
		task.delay(0.55, function()
			if runsByParty[run.partyId] and run.screen == "battle" and run.phase == "player" then
				local def = Classes.Get(nextHero.classId)
				executeSkill(run, nextHero, def.skills[1], nil)
			end
		end)
	end
end

finishPlayerAction = function(run: ActiveRun)
	if not hasTurnsLeft(run) then
		runEnemyTurn(run)
		return
	end
	advanceActiveHero(run)
	run.phase = "player"
	broadcastRun(run)

	local active = run.heroes[run.activeHeroIdx]
	if active and active.isAI then
		task.delay(0.55, function()
			if not runsByParty[run.partyId] or run.screen ~= "battle" or run.phase ~= "player" then
				return
			end
			local def = Classes.Get(active.classId)
			-- Simple smart AI: heal low ally, else hit weakness, else basic attack
			for _, h in ipairs(run.heroes) do
				if h.hp > 0 and h.hp < h.maxHp * 0.58 then
					for _, sk in ipairs(def.skills) do
						if sk.actionType == "heal_party" and active.sp >= sk.spCost then
							executeSkill(run, active, sk, nil)
							return
						end
					end
				end
			end
			ensureValidTarget(run)
			if run.enemy then
				local targetPart: EnemyPartState? = nil
				for _, p in ipairs(run.enemy.parts) do
					if p.id == run.selectedPartId then
						targetPart = p
						break
					end
				end
				if targetPart then
					for _, sk in ipairs(def.skills) do
						if sk.actionType == "attack" and active.sp >= sk.spCost and table.find(targetPart.weak, sk.element) then
							executeSkill(run, active, sk, nil)
							return
						end
					end
				end
			end
			executeSkill(run, active, def.skills[1], nil)
		end)
	end
end

executeSkill = function(run: ActiveRun, hero: HeroUnit, skill: Types.SkillDef, actingPlayer: Player?)
	local enemy = run.enemy
	if not enemy then
		return
	end

	run.phase = "busy"
	hero.sp = math.max(0, hero.sp - skill.spCost)

	-- Support / Buff / Debuff skills cost 0.5 Turn
	if skill.actionType == "buff_self" and skill.buff then
		hero.buffs.atk = math.max(hero.buffs.atk, skill.buff.atk or 0)
		hero.buffs.def = math.max(hero.buffs.def, skill.buff.def or 0)
		hero.buffs.crit = math.max(hero.buffs.crit, skill.buff.crit or 0)
		hero.buffs.turns = skill.buff.turns
		addLog(run, string.format("✨ %s усиливает себя «%s» (0.5 хода)!", hero.name, skill.name))
		consumeTurn(run, true)
		broadcastRun(run)
		task.wait(0.25)
		finishPlayerAction(run)
		return
	elseif skill.actionType == "buff_party" and skill.buff then
		for _, h in ipairs(run.heroes) do
			if h.hp > 0 then
				h.buffs.atk = math.max(h.buffs.atk, skill.buff.atk or 0)
				h.buffs.def = math.max(h.buffs.def, skill.buff.def or 0)
				h.buffs.crit = math.max(h.buffs.crit, skill.buff.crit or 0)
				h.buffs.turns = skill.buff.turns
			end
		end
		addLog(run, string.format("✨ %s баффает команду «%s» (0.5 хода)!", hero.name, skill.name))
		consumeTurn(run, true)
		broadcastRun(run)
		task.wait(0.25)
		finishPlayerAction(run)
		return
	elseif skill.actionType == "heal_party" and skill.amount then
		for _, h in ipairs(run.heroes) do
			if h.hp > 0 then
				h.hp = math.min(h.maxHp, h.hp + skill.amount)
			end
		end
		addLog(run, string.format("💚 %s лечит команду на +%d HP (0.5 хода)!", hero.name, skill.amount))
		consumeTurn(run, true)
		broadcastRun(run)
		task.wait(0.25)
		finishPlayerAction(run)
		return
	elseif skill.actionType == "shield_party" and skill.amount then
		for _, h in ipairs(run.heroes) do
			if h.hp > 0 then
				h.shield += skill.amount
			end
		end
		addLog(run, string.format("🛡 %s накладывает Барьер +%d на команду (0.5 хода)!", hero.name, skill.amount))
		consumeTurn(run, true)
		broadcastRun(run)
		task.wait(0.25)
		finishPlayerAction(run)
		return
	elseif skill.actionType == "debuff_enemy" and skill.buff then
		enemy.debuffs.defDown = math.max(enemy.debuffs.defDown, skill.buff.def or 0.30)
		enemy.debuffs.turns = skill.buff.turns
		addLog(run, string.format("🌑 %s ослабляет броню врага на -30%% (0.5 хода)!", hero.name))
		consumeTurn(run, true)
		broadcastRun(run)
		task.wait(0.25)
		finishPlayerAction(run)
		return
	end

	-- Ultimate anime cut-in broadcast
	if skill.isUlt then
		local def = Classes.Get(hero.classId)
		local cutInRemote = Net.Get("CutInEvent")
		for _, plr in ipairs(getRunPlayers(run)) do
			cutInRemote:FireClient(plr, {
				sub = "ULTIMATE • " .. string.upper(def.name),
				title = string.upper(skill.name),
				quote = def.quote,
				color = def.color,
			})
		end
		if hero.classId == "swordsman" then
			hero.hp = math.max(1, hero.hp - 15)
		end
		task.wait(1.1)
	end

	-- Attack QTE (only for human-controlled hero)
	local qteGrade: Types.QteGrade = "good"
	if skill.qte and actingPlayer then
		qteGrade = runServerQte(
			run,
			{ actingPlayer },
			"attack",
			skill.name,
			"Золотая зона = +35% урона + КРИТ (0.5 хода)!",
			skill.isUlt and 1.05 or 1.16
		)
	end

	ensureValidTarget(run)
	local targets: { EnemyPartState } = {}
	if skill.aoeParts then
		for _, p in ipairs(enemy.parts) do
			if not p.broken then
				table.insert(targets, p)
			end
		end
	else
		for _, p in ipairs(enemy.parts) do
			if p.id == run.selectedPartId and not p.broken then
				table.insert(targets, p)
				break
			end
		end
	end

	local legsBroken = false
	for _, p in ipairs(enemy.parts) do
		if p.id == "legs" and p.broken then
			legsBroken = true
		end
	end

	local triggeredHalfTurn = false
	for _, part in ipairs(targets) do
		if not legsBroken and enemy.isBoss and not skill.isUlt and qteGrade ~= "perfect" and math.random() < 0.14 then
			addLog(run, "💨 Босс уклонился! Сломай Крылья/Ноги, чтобы убрать уклонение.")
			continue
		end

		local isWeak = table.find(part.weak, skill.element) ~= nil
		local isResist = table.find(part.resist, skill.element) ~= nil

		local mult = skill.power * (1 + hero.buffs.atk + run.mods.dmgMult)
		if hero.classId == "ogre" and hero.hp < hero.maxHp * 0.55 then
			mult *= 1.30
		end
		if hero.classId == "monarch" and enemy.debuffs.turns > 0 then
			mult *= 1.30
		end
		if part.isCore and legsBroken then
			mult *= 1.45
		end
		if not part.isCore then
			mult *= ((skill.limbBonus or 1.0) + run.mods.limbMult)
			if hero.classId == "ogre" then
				mult *= 1.25
			end
		end
		if enemy.debuffs.defDown > 0 then
			mult *= (1 + enemy.debuffs.defDown)
		end

		if isWeak then
			mult *= (hero.classId == "infinity" and 1.65 or 1.45)
			triggeredHalfTurn = true
			run.stats.weaknessesHit += 1
		elseif isResist then
			mult *= 0.60
		end

		if qteGrade == "perfect" then
			mult *= 1.35
		elseif qteGrade == "miss" then
			mult *= 0.80
		end

		local critChance = hero.crit + hero.buffs.crit + run.mods.critBonus + (skill.id == "sb_2" and 25 or 0)
		local isCrit = (qteGrade == "perfect") or (math.random() * 100 < critChance)
		if isCrit then
			mult *= 1.40
			triggeredHalfTurn = true
			run.stats.critsLanded += 1
			if hero.classId == "stormblade" then
				hero.sp = math.min(hero.maxSp, hero.sp + 10)
				run.synergy = math.min(100, run.synergy + 8)
			end
		end

		local dmg = math.max(8, math.round(hero.atk * mult * (0.94 + math.random() * 0.12)))
		part.hp = math.max(0, part.hp - dmg)
		run.stats.totalDamage += dmg

		local synGain = math.round((isWeak and 14 or isCrit and 11 or 6) * run.mods.synergyMult)
		run.synergy = math.min(100, run.synergy + synGain)

		if (isCrit or isWeak) and run.mods.critHeal > 0 then
			hero.hp = math.min(hero.maxHp, hero.hp + run.mods.critHeal)
		end
		if isWeak and run.mods.weakSp > 0 then
			hero.sp = math.min(hero.maxSp, hero.sp + run.mods.weakSp)
		end

		local elIcon = Elements[skill.element].icon
		addLog(run, string.format(
			"%s %s → %s («%s»): %d ур.%s%s",
			elIcon,
			hero.name,
			part.name,
			skill.name,
			dmg,
			isWeak and " [УЯЗВ!]" or "",
			isCrit and " [КРИТ!]" or ""
		))

		if part.hp <= 0 and not part.broken then
			part.broken = true
			run.stats.partsBroken += 1
			ArenaBuilder.BreakPartVisual(part.id)
			addLog(run, "💥 ЧАСТЬ СЛОМАНА: " .. part.name .. "!")

			-- Shadow Monarch Arise passive
			for _, h in ipairs(run.heroes) do
				if h.classId == "monarch" and h.hp > 0 then
					for _, ally in ipairs(run.heroes) do
						if ally.hp > 0 then
							ally.hp = math.min(ally.maxHp, ally.hp + 18)
							ally.sp = math.min(ally.maxSp, ally.sp + 10)
						end
					end
					addLog(run, "🌑 Arise: команда лечится +18 HP / +10 SP!")
					break
				end
			end

			if part.id == "arms" and enemy.intent.intentType == "special" then
				enemy.intent = pickEnemyIntent(enemy)
				addLog(run, "🛡 Спецатака босса СОРВАНА!")
			end
		end
	end

	if skill.healParty then
		for _, h in ipairs(run.heroes) do
			if h.hp > 0 then
				h.hp = math.min(h.maxHp, h.hp + skill.healParty)
			end
		end
	end

	-- Check victory (Core destroyed)
	for _, p in ipairs(enemy.parts) do
		if p.isCore and (p.broken or p.hp <= 0) then
			handleBattleWin(run)
			return
		end
	end

	ensureValidTarget(run)
	consumeTurn(run, triggeredHalfTurn)
	if triggeredHalfTurn then
		addLog(run, "⚡ PRESS TURN! Потрачено всего 0.5 хода!")
	end

	broadcastRun(run)
	task.wait(0.32)
	finishPlayerAction(run)
end

enterFloor = function(run: ActiveRun, idx: number)
	run.floorIdx = idx
	local enc = Encounters[idx]
	if not enc then
		endRun(run, true)
		return
	end

	run.zone = enc.zone
	run.subtitle = enc.subtitle
	run.shuffleChoices = nil
	run.eventResult = nil

	for _, h in ipairs(run.heroes) do
		if h.hp <= 0 then
			h.hp = math.round(h.maxHp * 0.45)
		end
		h.shield = if h.classId == "infinity" then 45 else 0
		h.gutsUsed = false
		h.buffs = { atk = 0, def = 0, crit = 0, turns = 0 }
	end

	if enc.encounterType == "event" then
		ArenaBuilder.ClearBoss()
		run.enemy = nil
		run.screen = "event"
		run.phase = "player"
		broadcastRun(run)
		return
	end

	local enemyDef = enc.enemy :: Types.EnemyDef
	local scale = if #run.heroes == 1 then 0.58 elseif #run.heroes == 2 then 0.78 elseif #run.heroes == 3 then 1.0 else 1.24

	local parts: { EnemyPartState } = {}
	for _, p in ipairs(enemyDef.parts) do
		local hpScaled = math.round(p.maxHp * scale)
		table.insert(parts, {
			id = p.id,
			name = p.name,
			role = p.role,
			maxHp = hpScaled,
			hp = hpScaled,
			weak = table.clone(p.weak),
			resist = table.clone(p.resist),
			isCore = p.isCore,
			broken = false,
		})
	end

	local enemyState = {
		name = enemyDef.name,
		title = enemyDef.title,
		atk = enemyDef.atk,
		specialName = enemyDef.specialName,
		isBoss = enemyDef.isBoss == true,
		color = enemyDef.color,
		parts = parts,
		debuffs = { defDown = 0, turns = 0 },
		intent = { intentType = "normal" :: "normal", name = "", dmgMult = 1, aoe = false, desc = "" },
	}
	enemyState.intent = pickEnemyIntent(enemyState)

	run.enemy = enemyState
	run.maxTurns = math.clamp(#run.heroes, 2, 4) + run.mods.extraTurn
	run.turnGems = table.create(run.maxTurns, "full")
	run.activeHeroIdx = 1
	run.selectedPartId = parts[1].id
	run.round = 1
	run.phase = "player"
	run.screen = "battle"
	run.log = {
		"⚔️ " .. enc.zone .. ": против вас " .. enemyDef.name .. "!",
		"💡 Бей в уязвимости (0.5 хода) и ломай Ноги/Руки!",
	}

	ArenaBuilder.PositionParty(getRunPlayers(run))
	ArenaBuilder.SpawnBoss(enemyDef.name, enemyDef.color, enemyState.isBoss)
	broadcastRun(run)
end

-- Public Entry: Start Run from Party
function CombatEngine.StartRun(party: PartyService.Party)
	local members = PartyService.GetMemberPlayers(party)
	if #members == 0 then
		return
	end
	party.inRun = true
	PartyService.Broadcast()

	local heroes: { HeroUnit } = {}
	for i, plr in ipairs(members) do
		local prof = ProfileService.Get(plr)
		local def = Classes.Get(prof.equippedClass)
		table.insert(heroes, {
			uid = "p_" .. tostring(plr.UserId),
			userId = plr.UserId,
			name = plr.Name .. " (" .. def.name .. ")",
			classId = def.id,
			isAI = false,
			maxHp = def.maxHp,
			hp = def.maxHp,
			maxSp = def.maxSp,
			sp = def.maxSp,
			atk = def.atk,
			def = def.def,
			crit = def.crit,
			shield = if def.id == "infinity" then 45 else 0,
			gutsUsed = false,
			buffs = { atk = 0, def = 0, crit = 0, turns = 0 },
		})
	end

	-- Fill up to 3 heroes with AI squadmates if FillWithAI is enabled
	if party.fillWithAI then
		local aiIdx = 1
		while #heroes < 3 and aiIdx <= #AI_FALLBACK_CLASSES do
			local cDef = Classes.Get(AI_FALLBACK_CLASSES[aiIdx])
			table.insert(heroes, {
				uid = "ai_" .. tostring(aiIdx),
				userId = nil,
				name = "[AI] " .. cDef.name,
				classId = cDef.id,
				isAI = true,
				maxHp = cDef.maxHp,
				hp = cDef.maxHp,
				maxSp = cDef.maxSp,
				sp = cDef.maxSp,
				atk = cDef.atk,
				def = cDef.def,
				crit = cDef.crit,
				shield = if cDef.id == "infinity" then 45 else 0,
				gutsUsed = false,
				buffs = { atk = 0, def = 0, crit = 0, turns = 0 },
			})
			aiIdx += 1
		end
	end

	local run: ActiveRun = {
		partyId = party.id,
		memberIds = table.clone(party.memberIds),
		screen = "battle",
		floorIdx = 1,
		heroes = heroes,
		synergy = 25,
		mods = {
			extraTurn = 0,
			limbMult = 0,
			critHeal = 0,
			weakSp = 0,
			dmgMult = 0,
			critBonus = 0,
			synergyMult = 1.0,
		},
		relics = {},
		stats = {
			totalDamage = 0,
			weaknessesHit = 0,
			critsLanded = 0,
			partsBroken = 0,
			parriesPerfect = 0,
		},
		zone = "",
		subtitle = "",
		round = 1,
		phase = "player",
		maxTurns = 3,
		turnGems = {},
		activeHeroIdx = 1,
		selectedPartId = "legs",
		enemy = nil,
		log = {},
		shuffleChoices = nil,
		eventResult = nil,
		pendingQte = nil,
	}

	runsByParty[party.id] = run
	for _, uid in ipairs(run.memberIds) do
		playerRunMap[uid] = party.id
	end

	enterFloor(run, 1)
end

function CombatEngine.HandleCombatAction(player: Player, payload: any)
	local pid = playerRunMap[player.UserId]
	if not pid then
		return
	end
	local run = runsByParty[pid]
	if not run or run.screen ~= "battle" or run.phase ~= "player" then
		return
	end

	if payload.action == "select_part" and type(payload.partId) == "string" and run.enemy then
		for _, p in ipairs(run.enemy.parts) do
			if p.id == payload.partId and not p.broken then
				run.selectedPartId = p.id
				broadcastRun(run)
				return
			end
		end
		return
	end

	if payload.action == "chain_burst" and run.synergy >= 100 and run.enemy then
		run.phase = "busy"
		run.synergy = 0
		local totalAtk = 0
		for _, h in ipairs(run.heroes) do
			if h.hp > 0 then
				totalAtk += h.atk
			end
		end
		local burstDmg = math.round(totalAtk * 1.55 * (1 + run.mods.dmgMult))

		local cutInRemote = Net.Get("CutInEvent")
		for _, plr in ipairs(getRunPlayers(run)) do
			cutInRemote:FireClient(plr, {
				sub = "CO-OP SYNERGY 100%",
				title = "ALL-OUT CHAIN BURST!",
				quote = "Отряд наносит сокрушительный совместный удар!",
				color = Color3.fromRGB(250, 204, 21),
			})
		end
		task.wait(1.1)

		for _, p in ipairs(run.enemy.parts) do
			if not p.broken then
				p.hp = math.max(0, p.hp - burstDmg)
				run.stats.totalDamage += burstDmg
				if p.hp <= 0 then
					p.broken = true
					run.stats.partsBroken += 1
					ArenaBuilder.BreakPartVisual(p.id)
				end
			end
		end
		addLog(run, string.format("🔥 ALL-OUT CHAIN BURST! Все части врага получили %d урона!", burstDmg))

		for _, p in ipairs(run.enemy.parts) do
			if p.isCore and (p.broken or p.hp <= 0) then
				handleBattleWin(run)
				return
			end
		end
		ensureValidTarget(run)
		run.phase = "player"
		broadcastRun(run)
		return
	end

	-- Only active hero's owner may act (or any party member if hero belongs to disconnected user)
	local activeHero = run.heroes[run.activeHeroIdx]
	if not activeHero or (activeHero.userId and activeHero.userId ~= player.UserId) then
		Net.Get("ToastMessage"):FireClient(player, "Сейчас ход союзника: " .. (activeHero and activeHero.name or ""), "warning")
		return
	end

	if payload.action == "pass" then
		activeHero.sp = math.min(activeHero.maxSp, activeHero.sp + 12)
		addLog(run, "⏭ " .. activeHero.name .. " передаёт ход (0.5 хода) и получает +12 SP.")
		run.phase = "busy"
		consumeTurn(run, true)
		broadcastRun(run)
		task.wait(0.2)
		finishPlayerAction(run)
		return
	end

	if payload.action == "skill" and type(payload.skillId) == "string" then
		local def = Classes.Get(activeHero.classId)
		for _, sk in ipairs(def.skills) do
			if sk.id == payload.skillId and activeHero.sp >= sk.spCost then
				executeSkill(run, activeHero, sk, player)
				return
			end
		end
	end
end

function CombatEngine.HandleShufflePick(player: Player, cardId: string)
	local pid = playerRunMap[player.UserId]
	if not pid then
		return
	end
	local run = runsByParty[pid]
	if not run or run.screen ~= "shuffle" then
		return
	end
	local card = ShuffleCards.ById[cardId]
	if not card then
		return
	end

	local eff = card.effect
	run.mods.extraTurn += eff.extraTurn or 0
	run.mods.limbMult += eff.limbMult or 0
	run.mods.critHeal += eff.critHeal or 0
	run.mods.weakSp += eff.weakSp or 0
	run.mods.dmgMult += eff.dmgMult or 0
	run.mods.critBonus += eff.critBonus or 0
	run.mods.synergyMult += eff.synergyMult or 0
	if eff.fullHeal then
		for _, h in ipairs(run.heroes) do
			h.hp = h.maxHp
			h.sp = h.maxSp
		end
	end

	table.insert(run.relics, { id = card.id, title = card.title })
	enterFloor(run, run.floorIdx + 1)
end

function CombatEngine.HandleEventPick(player: Player, choice: string)
	local pid = playerRunMap[player.UserId]
	if not pid then
		return
	end
	local run = runsByParty[pid]
	if not run or run.screen ~= "event" then
		return
	end

	if choice == "next" and run.eventResult then
		enterFloor(run, run.floorIdx + 1)
		return
	end
	if run.eventResult then
		return
	end

	if choice == "rest" then
		for _, h in ipairs(run.heroes) do
			h.hp = h.maxHp
			h.sp = h.maxSp
		end
		run.eventResult = {
			title = "🔥 Отдых у Костра",
			text = "Вся команда полностью восстановила HP и SP перед финальным боссом!",
		}
	elseif choice == "coin" then
		if math.random() < 0.55 then
			run.mods.dmgMult += 0.35
			run.synergy = 100
			run.eventResult = {
				title = "🪙 ОРЁЛ! Благословение Судьбы",
				text = "+35% к урону и 100% Chain Burst прямо на старте Босса!",
			}
		else
			for _, h in ipairs(run.heroes) do
				h.hp = math.max(20, math.round(h.hp * 0.78))
			end
			run.mods.critBonus += 18
			run.eventResult = {
				title = "🪙 РЕШКА! Кровавая Сделка",
				text = "Потеряно 22% HP, но получено +18% к шансу Крита!",
			}
		end
	end
	broadcastRun(run)
end

function CombatEngine.ReturnToLobby(player: Player)
	local pid = playerRunMap[player.UserId]
	if not pid then
		Net.Get("CombatState"):FireClient(player, nil)
		return
	end
	local run = runsByParty[pid]
	playerRunMap[player.UserId] = nil
	Net.Get("CombatState"):FireClient(player, nil)

	if run then
		local stillInRun = false
		for _, uid in ipairs(run.memberIds) do
			if playerRunMap[uid] == pid then
				stillInRun = true
				break
			end
		end
		if not stillInRun then
			runsByParty[pid] = nil
			ArenaBuilder.ClearBoss()
			local party = PartyService.GetPlayerParty(player)
			if party then
				party.inRun = false
				PartyService.Broadcast()
			end
		end
	end
end

function CombatEngine.OnPlayerRemoving(player: Player)
	CombatEngine.ReturnToLobby(player)
end

return CombatEngine
