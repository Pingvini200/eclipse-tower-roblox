--!strict
-- Procedural Mobile+PC ScreenGui for ECLIPSE TOWER
-- Handles Lobby/Gacha/Party, Battle HUD (Press Turn, Limb Targets, Skills, Log),
-- Live QTE Timing Bar, Anime Cut-In Banner, Shuffle Time, Coin Event, and End Screen.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Classes = require(Shared:WaitForChild("Classes"))
local Elements = require(Shared:WaitForChild("Elements"))
local Net = require(Shared:WaitForChild("Net"))
local SoundController = require(script.Parent.SoundController)

local localPlayer = Players.LocalPlayer

local UIController = {}

-- Cached state
local currentProfile: any = nil
local currentParties: { any } = {}
local currentBattle: any = nil

-- Root GUI references
local gui: ScreenGui
local lobbyRoot: Frame
local battleRoot: Frame
local modalRoot: Frame
local qteFrame: Frame
local cutInFrame: Frame
local toastLabel: TextLabel

-- Active QTE state
local activeQte: {
	token: string,
	pos: number,
	speed: number,
	conn: RBXScriptConnection?,
	cursor: Frame,
}? = nil

-- Theme palette
local C_BG = Color3.fromRGB(16, 18, 28)
local C_CARD = Color3.fromRGB(26, 29, 44)
local C_SUB = Color3.fromRGB(34, 38, 56)
local C_BORDER = Color3.fromRGB(62, 68, 96)
local C_PRIMARY = Color3.fromRGB(99, 102, 241)
local C_GOLD = Color3.fromRGB(250, 204, 21)
local C_RED = Color3.fromRGB(239, 68, 68)
local C_GREEN = Color3.fromRGB(16, 185, 129)
local C_BLUE = Color3.fromRGB(56, 189, 248)
local C_TEXT = Color3.fromRGB(245, 247, 255)
local C_MUTED = Color3.fromRGB(160, 168, 198)

local RARITY_COLORS: { [string]: Color3 } = {
	Rare = C_BLUE,
	Epic = C_PRIMARY,
	Legendary = C_GOLD,
	Mythic = C_RED,
}

-- UI Helper builders
local function round(parent: Instance, radius: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 10)
	c.Parent = parent
end

local function stroke(parent: Instance, color: Color3?, thickness: number?)
	local s = Instance.new("UIStroke")
	s.Color = color or C_BORDER
	s.Thickness = thickness or 1.5
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

local function pad(parent: Instance, px: number, py: number?)
	local p = Instance.new("UIPadding")
	local y = py or px
	p.PaddingLeft = UDim.new(0, px)
	p.PaddingRight = UDim.new(0, px)
	p.PaddingTop = UDim.new(0, y)
	p.PaddingBottom = UDim.new(0, y)
	p.Parent = parent
end

local function makeFrame(parent: Instance, size: UDim2, pos: UDim2?, bg: Color3?, trans: number?): Frame
	local f = Instance.new("Frame")
	f.Size = size
	f.Position = pos or UDim2.new(0, 0, 0, 0)
	f.BackgroundColor3 = bg or C_CARD
	f.BackgroundTransparency = trans or 0
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function makeLabel(parent: Instance, text: string, size: UDim2, textSize: number?, color: Color3?, bold: boolean?, alignX: Enum.TextXAlignment?): TextLabel
	local l = Instance.new("TextLabel")
	l.Size = size
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextSize = textSize or 14
	l.TextColor3 = color or C_TEXT
	l.Font = if bold then Enum.Font.GothamBold else Enum.Font.Gotham
	l.TextXAlignment = alignX or Enum.TextXAlignment.Left
	l.TextWrapped = true
	l.Parent = parent
	return l
end

local function makeButton(parent: Instance, text: string, size: UDim2, bg: Color3?, onClick: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.BackgroundColor3 = bg or C_PRIMARY
	b.Text = text
	b.TextSize = 14
	b.TextColor3 = C_TEXT
	b.Font = Enum.Font.GothamBold
	b.AutoButtonColor = true
	b.TextWrapped = true
	b.BorderSizePixel = 0
	round(b, 8)
	b.MouseButton1Click:Connect(function()
		SoundController.Play("click", 0.35)
		onClick()
	end)
	b.Parent = parent
	return b
end

local function clearChildren(container: Instance)
	for _, ch in ipairs(container:GetChildren()) do
		if not ch:IsA("UIListLayout") and not ch:IsA("UIGridLayout") and not ch:IsA("UIPadding") and not ch:IsA("UICorner") and not ch:IsA("UIStroke") then
			ch:Destroy()
		end
	end
end

-- =========================================================================
-- LOBBY RENDERING (Class Rerolls + Codes + Co-Op Party)
-- =========================================================================
local function renderLobby()
	clearChildren(lobbyRoot)
	if not currentProfile then
		makeLabel(lobbyRoot, "Загрузка профиля ECLIPSE TOWER...", UDim2.fromScale(1, 1), 18, C_TEXT, true, Enum.TextXAlignment.Center)
		return
	end

	-- Header bar
	local header = makeFrame(lobbyRoot, UDim2.new(1, 0, 0, 52), UDim2.new(0, 0, 0, 0), C_CARD)
	round(header, 12)
	stroke(header)
	pad(header, 14, 8)

	makeLabel(header, "⚔️ ECLIPSE TOWER  •  Anime Roguelike JRPG (Test Build)", UDim2.new(0.65, 0, 1, 0), 16, C_TEXT, true)
	local statsText = string.format(
		"🎲 Рероллы: %d   •   💎 Осколки: %d   •   Pity: %d/75",
		currentProfile.rerolls or 0,
		currentProfile.shards or 0,
		currentProfile.pity or 0
	)
	makeLabel(header, statsText, UDim2.new(0.35, 0, 1, 0), 13, C_GOLD, true, Enum.TextXAlignment.Right).Position = UDim2.new(0.65, 0, 0, 0)

	-- Split body: Left (Classes & Rerolls 60%) | Right (Party & Launch 38%)
	local left = makeFrame(lobbyRoot, UDim2.new(0.60, -6, 1, -64), UDim2.new(0, 0, 0, 62), C_CARD)
	round(left, 12)
	stroke(left)
	pad(left, 12, 10)

	local right = makeFrame(lobbyRoot, UDim2.new(0.40, -6, 1, -64), UDim2.new(0.60, 6, 0, 62), C_CARD)
	round(right, 12)
	stroke(right)
	pad(right, 12, 10)

	-- LEFT: Title + Roll Button
	local topLeft = makeFrame(left, UDim2.new(1, 0, 0, 38), UDim2.new(0, 0, 0, 0), C_CARD, 1)
	makeLabel(topLeft, "1. Аниме-Классы и Рероллы", UDim2.new(0.6, 0, 1, 0), 15, C_TEXT, true)
	local rollBtn = makeButton(topLeft, "🎲 Крутить Класс", UDim2.new(0.38, 0, 1, 0), C_PRIMARY, function()
		SoundController.Play("roll", 0.5)
		Net.Get("RollClass"):FireServer()
	end)
	rollBtn.Position = UDim2.new(0.62, 0, 0, 0)

	-- Class Grid
	local gridFrame = makeFrame(left, UDim2.new(1, 0, 0.56, 0), UDim2.new(0, 0, 0, 44), C_CARD, 1)
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.49, -4, 0.32, -4)
	grid.CellPadding = UDim2.fromOffset(8, 6)
	grid.Parent = gridFrame

	for _, c in ipairs(Classes.List) do
		local unlocked = currentProfile.unlockedClasses and currentProfile.unlockedClasses[c.id] == true
		local equipped = currentProfile.equippedClass == c.id
		local card = makeButton(
			gridFrame,
			string.format(
				"%s [%s]\n%s",
				c.name,
				c.rarity,
				unlocked and c.role or "🔒 Выбей в рероллах"
			),
			UDim2.fromScale(1, 1),
			equipped and Color3.fromRGB(45, 52, 92) or C_SUB,
			function()
				if unlocked then
					Net.Get("EquipClass"):FireServer(c.id)
				end
			end
		)
		card.TextSize = 12
		card.TextColor3 = unlocked and C_TEXT or C_MUTED
		stroke(card, equipped and C_GOLD or (unlocked and RARITY_COLORS[c.rarity] or C_BORDER), equipped and 2 or 1)
	end

	-- Selected Class Summary
	local eqDef = Classes.Get(currentProfile.equippedClass or "ogre")
	local infoBox = makeFrame(left, UDim2.new(1, 0, 0.24, -8), UDim2.new(0, 0, 0.65, 4), C_SUB)
	round(infoBox, 8)
	pad(infoBox, 10, 6)
	makeLabel(
		infoBox,
		string.format(
			"%s (%s) • HP %d | SP %d | ATK %d | CRIT %d%%\nПассивка (%s): %s",
			eqDef.name,
			eqDef.rarity,
			eqDef.maxHp,
			eqDef.maxSp,
			eqDef.atk,
			eqDef.crit,
			eqDef.passiveName,
			eqDef.passiveDesc
		),
		UDim2.fromScale(1, 1),
		12,
		C_TEXT,
		false
	)

	-- Promo Code row
	local codeRow = makeFrame(left, UDim2.new(1, 0, 0, 34), UDim2.new(0, 0, 1, -34), C_CARD, 1)
	local codeInput = Instance.new("TextBox")
	codeInput.Size = UDim2.new(0.64, -6, 1, 0)
	codeInput.BackgroundColor3 = C_BG
	codeInput.Text = ""
	codeInput.PlaceholderText = "Промокод (введи RELEASE)"
	codeInput.PlaceholderColor3 = C_MUTED
	codeInput.TextColor3 = C_TEXT
	codeInput.TextSize = 13
	codeInput.Font = Enum.Font.Gotham
	codeInput.ClearTextOnFocus = false
	round(codeInput, 8)
	stroke(codeInput)
	codeInput.Parent = codeRow

	local codeBtn = makeButton(codeRow, "Активировать", UDim2.new(0.36, 0, 1, 0), C_GREEN, function()
		Net.Get("RedeemCode"):FireServer(codeInput.Text)
		codeInput.Text = ""
	end)
	codeBtn.Position = UDim2.new(0.64, 0, 0, 0)
	codeBtn.TextSize = 13

	-- RIGHT: Co-Op Party Lobby
	makeLabel(right, "2. Кооп-Отряд (1–4 игрока)", UDim2.new(1, 0, 0, 26), 15, C_TEXT, true)

	local myParty: any = nil
	for _, p in ipairs(currentParties) do
		for _, m in ipairs(p.members) do
			if m.userId == localPlayer.UserId then
				myParty = p
				break
			end
		end
	end

	local partyList = makeFrame(right, UDim2.new(1, 0, 1, -138), UDim2.new(0, 0, 0, 32), C_SUB)
	round(partyList, 8)
	pad(partyList, 8, 8)
	local plistLayout = Instance.new("UIListLayout")
	plistLayout.Padding = UDim.new(0, 6)
	plistLayout.Parent = partyList

	if myParty then
		makeLabel(partyList, "Твоя Пати (" .. tostring(#myParty.members) .. "/4):", UDim2.new(1, 0, 0, 20), 13, C_GOLD, true)
		for _, m in ipairs(myParty.members) do
			local mDef = Classes.Get(m.classId)
			makeLabel(
				partyList,
				string.format("• %s — %s%s", m.name, mDef.name, m.isLeader and " ★" or ""),
				UDim2.new(1, 0, 0, 20),
				13,
				C_TEXT,
				false
			)
		end
		makeLabel(
			partyList,
			myParty.fillWithAI and "🤖 Авто-напарники ИИ: ВКЛ (добьёт отряд до 3)" or "🤖 Авто-напарники ИИ: ВЫКЛ (чистый Соло/Кооп)",
			UDim2.new(1, 0, 0, 24),
			12,
			C_MUTED,
			false
		)

		if myParty.leaderId == localPlayer.UserId then
			makeButton(partyList, "🔄 Переключить ИИ-напарников", UDim2.new(1, 0, 0, 30), C_CARD, function()
				Net.Get("PartyAction"):FireServer({ action = "toggle_ai" })
			end).TextSize = 12
		end
		makeButton(partyList, "Выйти из пати", UDim2.new(1, 0, 0, 28), C_RED, function()
			Net.Get("PartyAction"):FireServer({ action = "leave" })
		end).TextSize = 12
	else
		makeButton(partyList, "+ Создать Кооп-Пати", UDim2.new(1, 0, 0, 34), C_BLUE, function()
			Net.Get("PartyAction"):FireServer({ action = "create", fillWithAI = true })
		end).TextSize = 13

		if #currentParties == 0 then
			makeLabel(partyList, "Нет активных пати на сервере. Нажми «Начать Забег» ниже для быстрого старта!", UDim2.new(1, 0, 0, 44), 12, C_MUTED, false)
		else
			makeLabel(partyList, "Открытые пати:", UDim2.new(1, 0, 0, 18), 12, C_GOLD, true)
			for _, p in ipairs(currentParties) do
				if not p.inRun and #p.members < 4 then
					local leaderName = p.members[1] and p.members[1].name or "Пати"
					makeButton(partyList, string.format("Войти к %s (%d/4)", leaderName, #p.members), UDim2.new(1, 0, 0, 30), C_CARD, function()
						Net.Get("PartyAction"):FireServer({ action = "join", partyId = p.id })
					end).TextSize = 12
				end
			end
		end
	end

	-- Start Run CTA
	local startBtn = makeButton(right, "⚔️ НАЧАТЬ ЗАБЕГ В БАШНЮ", UDim2.new(1, 0, 0, 48), C_PRIMARY, function()
		Net.Get("PartyAction"):FireServer({ action = "start" })
	end)
	startBtn.Position = UDim2.new(0, 0, 1, -92)
	startBtn.TextSize = 15
	stroke(startBtn, C_GOLD, 1.5)

	local tip = makeLabel(right, "4 этажа • Press Turn • Ломание частей босса • QTE (SPACE / Клик)", UDim2.new(1, 0, 0, 34), 11, C_MUTED, false, Enum.TextXAlignment.Center)
	tip.Position = UDim2.new(0, 0, 1, -38)
end

-- =========================================================================
-- BATTLE HUD RENDERING
-- =========================================================================
local function renderBattle()
	clearChildren(battleRoot)
	local b = currentBattle
	if not b or not b.enemy then
		return
	end

	local enemy = b.enemy
	local activeHero = b.heroes[b.activeHeroIdx]
	local isMyTurn = (b.phase == "player") and activeHero and (activeHero.userId == localPlayer.UserId)

	-- TOP BAR: Floor + Press Turn Gems + Chain Burst
	local topBar = makeFrame(battleRoot, UDim2.new(1, 0, 0, 56), UDim2.new(0, 0, 0, 0), C_CARD, 0.08)
	round(topBar, 12)
	stroke(topBar)
	pad(topBar, 12, 6)

	makeLabel(topBar, string.format("%s • Раунд %d", b.zone, b.round), UDim2.new(0.36, 0, 0.5, 0), 14, C_GOLD, true)
	local subLbl = makeLabel(topBar, b.subtitle, UDim2.new(0.36, 0, 0.5, 0), 11, C_MUTED, false)
	subLbl.Position = UDim2.new(0, 0, 0.5, 0)

	-- Press Turn Gems (Center)
	local gemHolder = makeFrame(topBar, UDim2.new(0.30, 0, 1, 0), UDim2.new(0.36, 0, 0, 0), C_CARD, 1)
	local gLayout = Instance.new("UIListLayout")
	gLayout.FillDirection = Enum.FillDirection.Horizontal
	gLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	gLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	gLayout.Padding = UDim.new(0, 12)
	gLayout.Parent = gemHolder

	for _, gemState in ipairs(b.turnGems) do
		local g = makeFrame(
			gemHolder,
			UDim2.fromOffset(18, 18),
			nil,
			if gemState == "full" then C_PRIMARY elseif gemState == "half" then C_GOLD else C_BG,
			gemState == "empty" and 0.65 or 0
		)
		g.Rotation = 45
		round(g, 4)
		stroke(g, gemState == "half" and C_GOLD or C_BORDER, 2)
	end

	-- Chain Burst (Right)
	local burstReady = (b.synergy or 0) >= 100
	local burstBtn = makeButton(
		topBar,
		string.format("🔥 CHAIN BURST: %d%%", b.synergy or 0),
		UDim2.new(0.30, 0, 0.85, 0),
		burstReady and C_GOLD or C_SUB,
		function()
			if burstReady and b.phase == "player" then
				Net.Get("CombatAction"):FireServer({ action = "chain_burst" })
			end
		end
	)
	burstBtn.Position = UDim2.new(0.70, 0, 0.08, 0)
	burstBtn.TextColor3 = burstReady and Color3.new(0, 0, 0) or C_TEXT
	burstBtn.TextSize = 13

	-- LEFT PANEL: Party Cards
	local partyCol = makeFrame(battleRoot, UDim2.new(0.30, 0, 0.52, 0), UDim2.new(0, 0, 0, 64), C_CARD, 1)
	local pLayout = Instance.new("UIListLayout")
	pLayout.Padding = UDim.new(0, 6)
	pLayout.Parent = partyCol

	for idx, h in ipairs(b.heroes) do
		local isAct = (idx == b.activeHeroIdx and b.phase == "player")
		local card = makeFrame(partyCol, UDim2.new(1, 0, 0, 66), nil, C_CARD, 0.1)
		round(card, 10)
		stroke(card, isAct and C_GOLD or C_BORDER, isAct and 2 or 1)
		pad(card, 8, 6)

		local title = string.format("%s%s", h.name, isAct and "  ◀ ХОД" or "")
		makeLabel(card, title, UDim2.new(1, 0, 0, 18), 12, isAct and C_GOLD or C_TEXT, true)

		local statsLine = string.format(
			"HP: %d/%d   |   SP: %d/%d%s",
			h.hp,
			h.maxHp,
			h.sp,
			h.maxSp,
			(h.shield or 0) > 0 and ("   🛡" .. tostring(h.shield)) or ""
		)
		local sl = makeLabel(card, statsLine, UDim2.new(1, 0, 0, 16), 11, h.hp <= 0 and C_RED or C_MUTED, true)
		sl.Position = UDim2.new(0, 0, 0, 20)

		-- Mini HP bar
		local barBg = makeFrame(card, UDim2.new(1, 0, 0, 7), UDim2.new(0, 0, 1, -9), C_BG)
		round(barBg, 4)
		local barFill = makeFrame(barBg, UDim2.new(math.clamp(h.hp / math.max(1, h.maxHp), 0, 1), 0, 1, 0), nil, C_GREEN)
		round(barFill, 4)
	end

	-- RIGHT PANEL: Multi-Part Boss Targeting
	local enemyCol = makeFrame(battleRoot, UDim2.new(0.34, 0, 0.54, 0), UDim2.new(0.66, 0, 0, 64), C_CARD, 0.1)
	round(enemyCol, 12)
	stroke(enemyCol, enemy.intent.intentType == "special" and C_RED or C_BORDER, 1.5)
	pad(enemyCol, 10, 8)

	local eLayout = Instance.new("UIListLayout")
	eLayout.Padding = UDim.new(0, 6)
	eLayout.Parent = enemyCol

	makeLabel(enemyCol, string.format("👹 %s (%s)", enemy.name, enemy.title), UDim2.new(1, 0, 0, 20), 13, C_TEXT, true)
	makeLabel(
		enemyCol,
		string.format("%s Готовит: %s — %s", enemy.intent.intentType == "special" and "⚠️" or "🗡", enemy.intent.name, enemy.intent.desc),
		UDim2.new(1, 0, 0, 28),
		11,
		enemy.intent.intentType == "special" and C_RED or C_MUTED,
		false
	)

	for _, part in ipairs(enemy.parts) do
		local selected = (b.selectedPartId == part.id) and not part.broken
		local weakIcons = {}
		for _, elId in ipairs(part.weak) do
			local el = Elements[elId]
			if el then
				table.insert(weakIcons, el.icon .. el.label)
			end
		end
		local label = if part.broken
			then string.format("💥 %s [СЛОМАНО]", part.name)
			else string.format(
				"%s%s  (%d/%d HP)\nУязв: %s  •  %s",
				selected and "🎯 " or "",
				part.name,
				part.hp,
				part.maxHp,
				table.concat(weakIcons, ", "),
				part.role
			)

		local pBtn = makeButton(
			enemyCol,
			label,
			UDim2.new(1, 0, 0, 48),
			part.broken and C_BG or (selected and Color3.fromRGB(68, 52, 26) or C_SUB),
			function()
				if not part.broken then
					Net.Get("CombatAction"):FireServer({ action = "select_part", partId = part.id })
				end
			end
		)
		pBtn.TextSize = 11
		pBtn.TextXAlignment = Enum.TextXAlignment.Left
		pad(pBtn, 8, 4)
		stroke(pBtn, selected and C_GOLD or C_BORDER, selected and 2 or 1)
	end

	-- BOTTOM DOCK: Skills (Left 66%) + Combat Log (Right 32%)
	local dock = makeFrame(battleRoot, UDim2.new(1, 0, 0, 152), UDim2.new(0, 0, 1, -152), C_CARD, 0.06)
	round(dock, 12)
	stroke(dock)
	pad(dock, 10, 8)

	local skillsArea = makeFrame(dock, UDim2.new(0.66, -6, 1, 0), UDim2.new(0, 0, 0, 0), C_CARD, 1)
	local sHeader = makeFrame(skillsArea, UDim2.new(1, 0, 0, 24), UDim2.new(0, 0, 0, 0), C_CARD, 1)
	makeLabel(
		sHeader,
		isMyTurn and ("⚡ Твой ход: " .. activeHero.name) or ("⏳ Ход: " .. (activeHero and activeHero.name or "Враг")),
		UDim2.new(0.65, 0, 1, 0),
		13,
		isMyTurn and C_GOLD or C_MUTED,
		true
	)

	local passBtn = makeButton(sHeader, "⏭ Пасс (+12 SP • 0.5 хода)", UDim2.new(0.35, 0, 1, 0), C_SUB, function()
		if isMyTurn then
			Net.Get("CombatAction"):FireServer({ action = "pass" })
		end
	end)
	passBtn.Position = UDim2.new(0.65, 0, 0, 0)
	passBtn.TextSize = 11

	local sGridFrame = makeFrame(skillsArea, UDim2.new(1, 0, 1, -28), UDim2.new(0, 0, 0, 28), C_CARD, 1)
	local sGrid = Instance.new("UIGridLayout")
	sGrid.CellSize = UDim2.new(0.5, -4, 0.5, -4)
	sGrid.CellPadding = UDim2.fromOffset(6, 6)
	sGrid.Parent = sGridFrame

	-- Selected part for weakness highlight
	local selPart: any = nil
	for _, p in ipairs(enemy.parts) do
		if p.id == b.selectedPartId then
			selPart = p
			break
		end
	end

	if activeHero then
		local hDef = Classes.Get(activeHero.classId)
		for _, sk in ipairs(hDef.skills) do
			local canUse = isMyTurn and (activeHero.sp >= sk.spCost)
			local isWeak = (sk.actionType == "attack") and selPart and (table.find(selPart.weak, sk.element) ~= nil)
			local el = Elements[sk.element]
			local tag = if isWeak then " [УЯЗВ! 0.5]" elseif sk.halfTurn then " [0.5 хода]" elseif sk.isUlt then " [УЛЬТА]" else ""
			local text = string.format("%s %s%s (%d SP)\n%s", el.icon, sk.name, tag, sk.spCost, sk.desc)
			local btn = makeButton(
				sGridFrame,
				text,
				UDim2.fromScale(1, 1),
				canUse and (isWeak and Color3.fromRGB(72, 58, 22) or (sk.isUlt and C_PRIMARY or C_SUB)) or C_BG,
				function()
					if canUse then
						Net.Get("CombatAction"):FireServer({ action = "skill", skillId = sk.id })
					end
				end
			)
			btn.TextSize = 11
			btn.TextXAlignment = Enum.TextXAlignment.Left
			btn.TextColor3 = canUse and C_TEXT or C_MUTED
			pad(btn, 8, 4)
			stroke(btn, isWeak and C_GOLD or C_BORDER, isWeak and 2 or 1)
		end
	end

	-- Combat Log
	local logBox = makeFrame(dock, UDim2.new(0.34, -4, 1, 0), UDim2.new(0.66, 4, 0, 0), C_BG, 0.15)
	round(logBox, 8)
	pad(logBox, 8, 6)
	local logList = Instance.new("UIListLayout")
	logList.Padding = UDim.new(0, 3)
	logList.Parent = logBox

	for i = 1, math.min(5, #b.log) do
		makeLabel(logBox, b.log[i], UDim2.new(1, 0, 0, 22), 11, i == 1 and C_TEXT or C_MUTED, i == 1)
	end
end

-- =========================================================================
-- SHUFFLE TIME / EVENT / END SCREEN MODALS
-- =========================================================================
local function renderModal()
	clearChildren(modalRoot)
	local b = currentBattle
	if not b then
		return
	end

	local panel = makeFrame(modalRoot, UDim2.new(0.84, 0, 0.72, 0), UDim2.new(0.08, 0, 0.14, 0), C_CARD)
	round(panel, 16)
	stroke(panel, C_GOLD, 2)
	pad(panel, 18, 16)

	if b.screen == "shuffle" and b.shuffleChoices then
		makeLabel(panel, "🃏 SHUFFLE TIME — Выбери 1 рогалик-карту", UDim2.new(1, 0, 0, 34), 20, C_GOLD, true, Enum.TextXAlignment.Center)
		local row = makeFrame(panel, UDim2.new(1, 0, 1, -48), UDim2.new(0, 0, 0, 44), C_CARD, 1)
		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.new(0.32, 0, 1, 0)
		grid.CellPadding = UDim2.fromOffset(12, 0)
		grid.HorizontalAlignment = Enum.HorizontalAlignment.Center
		grid.Parent = row

		for _, c in ipairs(b.shuffleChoices) do
			local cardBtn = makeButton(
				row,
				string.format("%s\n[%s]\n\n%s\n\n%s", c.arcana, c.tag, c.title, c.desc),
				UDim2.fromScale(1, 1),
				C_SUB,
				function()
					Net.Get("ShufflePick"):FireServer(c.id)
				end
			)
			cardBtn.TextSize = 13
			pad(cardBtn, 12, 12)
			stroke(cardBtn, C_PRIMARY, 1.5)
		end
	elseif b.screen == "event" then
		makeLabel(panel, "🪙 Этаж 3 • Святилище Монеты", UDim2.new(1, 0, 0, 34), 20, C_GOLD, true, Enum.TextXAlignment.Center)
		if b.eventResult then
			local resLbl = makeLabel(panel, b.eventResult.title .. "\n\n" .. b.eventResult.text, UDim2.new(1, 0, 0.55, 0), 16, C_TEXT, true, Enum.TextXAlignment.Center)
			resLbl.Position = UDim2.new(0, 0, 0, 48)
			local nextBtn = makeButton(panel, "⚔️ К ФИНАЛЬНОМУ БОССУ →", UDim2.new(0.5, 0, 0, 48), C_PRIMARY, function()
				Net.Get("EventPick"):FireServer("next")
			end)
			nextBtn.Position = UDim2.new(0.25, 0, 0.78, 0)
		else
			local b1 = makeButton(panel, "🔥 Отдых у Костра\nПолное восстановление HP и SP без риска", UDim2.new(0.46, 0, 0.52, 0), C_GREEN, function()
				Net.Get("EventPick"):FireServer("rest")
			end)
			b1.Position = UDim2.new(0.02, 0, 0.28, 0)

			local b2 = makeButton(panel, "🪙 Бросить Монету Судьбы\nОрёл (55%): +35% урона + 100% Chain Burst!\nРешка: -22% HP, но +18% Крита", UDim2.new(0.46, 0, 0.52, 0), C_GOLD, function()
				Net.Get("EventPick"):FireServer("coin")
			end)
			b2.Position = UDim2.new(0.52, 0, 0.28, 0)
			b2.TextColor3 = Color3.new(0, 0, 0)
		end
	else
		local won = (b.screen == "victory")
		makeLabel(panel, won and "🏆 БАШНЯ ЗАТМЕНИЯ ПОКОРЕНА!" or "💀 ОТРЯД ПАЛ В БОЮ", UDim2.new(1, 0, 0, 38), 22, won and C_GOLD or C_RED, true, Enum.TextXAlignment.Center)
		local st = b.stats
		local summary = string.format(
			"Всего урона: %d   •   Уязвимостей: %d   •   Критов: %d\nСломано частей боссов: %d   •   Идеальных парирований: %d\nНаграда: +%d рероллов!",
			st.totalDamage,
			st.weaknessesHit,
			st.critsLanded,
			st.partsBroken,
			st.parriesPerfect,
			won and 10 or 3
		)
		local sumLbl = makeLabel(panel, summary, UDim2.new(1, 0, 0.5, 0), 15, C_TEXT, false, Enum.TextXAlignment.Center)
		sumLbl.Position = UDim2.new(0, 0, 0, 56)

		local backBtn = makeButton(panel, "🎲 Забрать награду и вернуться в Лобби", UDim2.new(0.55, 0, 0, 48), C_PRIMARY, function()
			Net.Get("ReturnLobby"):FireServer()
		end)
		backBtn.Position = UDim2.new(0.225, 0, 0.78, 0)
	end
end

-- =========================================================================
-- QTE TIMING BAR & CUT-IN OVERLAY
-- =========================================================================
function UIController.TriggerQteHit()
	if not activeQte then
		return
	end
	local q = activeQte
	activeQte = nil
	if q.conn then
		q.conn:Disconnect()
	end
	qteFrame.Visible = false
	SoundController.Play("qte", 0.5)
	Net.Get("QteResponse"):FireServer(q.token, q.pos)
end

function UIController.ShowQte(data: any)
	if activeQte and activeQte.conn then
		activeQte.conn:Disconnect()
	end
	clearChildren(qteFrame)
	qteFrame.Visible = true

	local box = makeFrame(qteFrame, UDim2.new(0, 380, 0, 168), UDim2.new(0.5, -190, 0.5, -84), C_CARD)
	round(box, 14)
	stroke(box, data.mode == "parry" and C_RED or C_GOLD, 2)
	pad(box, 14, 12)

	makeLabel(box, (data.mode == "parry" and "🛡 ПАРИРОВАНИЕ: " or "⚡ QTE УДАР: ") .. data.title, UDim2.new(1, 0, 0, 22), 14, data.mode == "parry" and C_RED or C_GOLD, true, Enum.TextXAlignment.Center)
	local dLbl = makeLabel(box, data.desc, UDim2.new(1, 0, 0, 20), 11, C_MUTED, false, Enum.TextXAlignment.Center)
	dLbl.Position = UDim2.new(0, 0, 0, 24)

	-- Track
	local track = makeFrame(box, UDim2.new(1, 0, 0, 34), UDim2.new(0, 0, 0, 52), C_BG)
	round(track, 8)
	stroke(track)

	local goodZone = makeFrame(track, UDim2.new((data.goodHalf * 2) / 100, 0, 1, 0), UDim2.new((data.center - data.goodHalf) / 100, 0, 0, 0), C_PRIMARY, 0.55)
	local perfZone = makeFrame(track, UDim2.new((data.perfHalf * 2) / 100, 0, 1, 0), UDim2.new((data.center - data.perfHalf) / 100, 0, 0, 0), C_GOLD, 0.35)
	stroke(perfZone, C_GOLD, 1.5)
	local _ = goodZone

	local cursor = makeFrame(track, UDim2.new(0, 6, 1, 0), UDim2.new(0, 0, 0, 0), Color3.new(1, 1, 1))
	round(cursor, 3)

	local hitBtn = makeButton(box, data.mode == "parry" and "🛡 ПАРИРОВАТЬ! [SPACE]" or "⚡ УДАРИТЬ! [SPACE]", UDim2.new(1, 0, 0, 42), data.mode == "parry" and C_RED or C_PRIMARY, function()
		UIController.TriggerQteHit()
	end)
	hitBtn.Position = UDim2.new(0, 0, 1, -42)

	activeQte = {
		token = data.token,
		pos = 0,
		speed = data.speed,
		cursor = cursor,
		conn = nil,
	}

	activeQte.conn = RunService.RenderStepped:Connect(function(dt: number)
		if not activeQte then
			return
		end
		activeQte.pos += dt * 100 * activeQte.speed
		activeQte.cursor.Position = UDim2.new(math.clamp(activeQte.pos / 100, 0, 0.98), 0, 0, 0)
		if activeQte.pos >= 100 then
			UIController.TriggerQteHit()
		end
	end)
end

function UIController.ShowCutIn(data: any)
	SoundController.Play("ult", 0.65)
	clearChildren(cutInFrame)
	cutInFrame.Visible = true

	local banner = makeFrame(cutInFrame, UDim2.new(0.8, 0, 0, 108), UDim2.new(-0.8, 0, 0.4, 0), C_CARD)
	round(banner, 12)
	stroke(banner, data.color or C_GOLD, 3)
	pad(banner, 20, 12)

	makeLabel(banner, data.sub or "ULTIMATE ART", UDim2.new(1, 0, 0, 18), 12, data.color or C_GOLD, true)
	local tLbl = makeLabel(banner, data.title or "BURST!", UDim2.new(1, 0, 0, 38), 26, C_TEXT, true)
	tLbl.Position = UDim2.new(0, 0, 0, 20)
	local qLbl = makeLabel(banner, "«" .. (data.quote or "") .. "»", UDim2.new(1, 0, 0, 22), 13, C_MUTED, false)
	qLbl.Position = UDim2.new(0, 0, 0, 60)

	TweenService:Create(banner, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.1, 0, 0.4, 0),
	}):Play()

	task.delay(1.15, function()
		if cutInFrame then
			cutInFrame.Visible = false
		end
	end)
end

function UIController.ShowToast(message: string, kind: string?)
	toastLabel.Text = message
	toastLabel.BackgroundColor3 = if kind == "error" then C_RED elseif kind == "warning" then Color3.fromRGB(161, 98, 7) else C_GREEN
	toastLabel.Visible = true
	task.delay(2.8, function()
		if toastLabel.Text == message then
			toastLabel.Visible = false
		end
	end)
end

-- =========================================================================
-- PUBLIC LIFECYCLE & SYNC
-- =========================================================================
function UIController.RefreshVisibility()
	if not currentBattle then
		lobbyRoot.Visible = true
		battleRoot.Visible = false
		modalRoot.Visible = false
		renderLobby()
	elseif currentBattle.screen == "battle" then
		lobbyRoot.Visible = false
		battleRoot.Visible = true
		modalRoot.Visible = false
		renderBattle()
	else
		lobbyRoot.Visible = false
		battleRoot.Visible = false
		modalRoot.Visible = true
		renderModal()
	end
end

function UIController.SetProfile(profile: any)
	currentProfile = profile
	if not currentBattle then
		renderLobby()
	end
end

function UIController.SetParties(parties: { any })
	currentParties = parties
	if not currentBattle then
		renderLobby()
	end
end

function UIController.SetBattleState(battleState: any)
	currentBattle = battleState
	UIController.RefreshVisibility()
end

function UIController.Init()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	gui = Instance.new("ScreenGui")
	gui.Name = "EclipseTowerHUD"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.Parent = playerGui

	lobbyRoot = makeFrame(gui, UDim2.new(0.92, 0, 0.86, 0), UDim2.new(0.04, 0, 0.07, 0), C_BG, 1)
	battleRoot = makeFrame(gui, UDim2.new(0.96, 0, 0.94, 0), UDim2.new(0.02, 0, 0.03, 0), C_BG, 1)
	modalRoot = makeFrame(gui, UDim2.fromScale(1, 1), UDim2.new(0, 0, 0, 0), Color3.new(0, 0, 0), 0.45)
	qteFrame = makeFrame(gui, UDim2.fromScale(1, 1), UDim2.new(0, 0, 0, 0), Color3.new(0, 0, 0), 0.45)
	cutInFrame = makeFrame(gui, UDim2.fromScale(1, 1), UDim2.new(0, 0, 0, 0), Color3.new(0, 0, 0), 0.35)

	battleRoot.Visible = false
	modalRoot.Visible = false
	qteFrame.Visible = false
	cutInFrame.Visible = false

	toastLabel = makeLabel(gui, "", UDim2.new(0, 420, 0, 36), 13, C_TEXT, true, Enum.TextXAlignment.Center)
	toastLabel.Position = UDim2.new(0.5, -210, 0, 10)
	toastLabel.BackgroundTransparency = 0.08
	toastLabel.Visible = false
	round(toastLabel, 10)

	UIController.RefreshVisibility()
end

return UIController
