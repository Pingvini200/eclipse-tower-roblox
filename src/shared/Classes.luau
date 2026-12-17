--!strict
-- DMCA-safe anime archetype classes inspired by iconic action/JRPG heroes
local Types = require(script.Parent.Types)

local Classes = {}

Classes.List = {
	{
		id = "healer",
		name = "Spirit Shrine",
		role = "Саппорт / Свет и Щиты",
		rarity = "Rare",
		weight = 40,
		color = Color3.fromRGB(16, 185, 129),
		maxHp = 120,
		maxSp = 95,
		atk = 18,
		def = 12,
		crit = 14,
		passiveName = "Rejection",
		passiveDesc = "В начале каждого раунда лечит всех союзников на +6 HP и +4 SP.",
		quote = "Я отвергаю эту рану! Мы выстоим вместе.",
		skills = {
			{
				id = "hl_1",
				name = "Луч Духа",
				element = "light",
				spCost = 0,
				power = 0.95,
				halfTurn = false,
				qte = false,
				actionType = "attack",
				desc = "Атака Светом — пробивает ядра и демонов.",
			},
			{
				id = "hl_2",
				name = "Двойной Щит",
				element = "light",
				spCost = 16,
				power = 0,
				halfTurn = true,
				qte = false,
				actionType = "heal_party",
				amount = 46,
				desc = "0.5 хода! Лечит всю команду на 46 HP.",
			},
			{
				id = "hl_3",
				name = "Благословение",
				element = "light",
				spCost = 12,
				power = 0,
				halfTurn = true,
				qte = false,
				actionType = "buff_party",
				buff = { atk = 0.30, turns = 3 },
				desc = "0.5 хода! +30% АТК всей команде на 3 хода.",
			},
			{
				id = "hl_ult",
				name = "Святилище Отвержения",
				element = "light",
				spCost = 26,
				power = 1.9,
				halfTurn = false,
				qte = true,
				isUlt = true,
				actionType = "attack",
				healParty = 40,
				desc = "УЛЬТА (Свет). Урон + лечение команды на 40 HP.",
			},
		},
	},
	{
		id = "swordsman",
		name = "Black Swordsman",
		role = "Танк / Сокрушитель брони",
		rarity = "Epic",
		weight = 21,
		color = Color3.fromRGB(245, 158, 11),
		maxHp = 160,
		maxSp = 55,
		atk = 25,
		def = 15,
		crit = 18,
		passiveName = "Berserker Will",
		passiveDesc = "Один раз за бой переживает смертельный удар с 1 HP и получает +40% АТК.",
		quote = "Слишком велик, чтобы называться мечом... скорее глыба железа.",
		skills = {
			{
				id = "bs_1",
				name = "Убийца Драконов",
				element = "slash",
				spCost = 0,
				power = 1.1,
				halfTurn = false,
				qte = false,
				actionType = "attack",
				desc = "Тяжёлый удар двуручным мечом.",
			},
			{
				id = "bs_2",
				name = "Ручная Пушка",
				element = "fire",
				spCost = 14,
				power = 1.6,
				halfTurn = false,
				qte = true,
				limbBonus = 1.35,
				actionType = "attack",
				desc = "QTE (Огонь). Ломает броню и конечности.",
			},
			{
				id = "bs_3",
				name = "Железная Воля",
				element = "phys",
				spCost = 10,
				power = 0,
				halfTurn = true,
				qte = false,
				actionType = "buff_self",
				buff = { def = 0.40, atk = 0.25, turns = 3 },
				desc = "0.5 хода! +40% ЗАЩ и +25% АТК себе.",
			},
			{
				id = "bs_ult",
				name = "Зверь Тьмы",
				element = "dark",
				spCost = 24,
				power = 2.5,
				halfTurn = false,
				qte = true,
				isUlt = true,
				actionType = "attack",
				desc = "УЛЬТА (Тень). Огромный урон ценой 15 HP.",
			},
		},
	},
	{
		id = "ogre",
		name = "The Ogre",
		role = "Берсерк / Ломатель конечностей",
		rarity = "Epic",
		weight = 18,
		color = Color3.fromRGB(239, 68, 68),
		maxHp = 145,
		maxSp = 60,
		atk = 24,
		def = 13,
		crit = 20,
		passiveName = "Demon Back",
		passiveDesc = "При HP < 55% наносит +30% урона. +25% урона по Ногам и Рукам.",
		quote = "Техника? Слабым нужны приёмы — мне хватит одного удара!",
		skills = {
			{
				id = "ogre_1",
				name = "Хлыст-удар",
				element = "phys",
				spCost = 0,
				power = 1.0,
				halfTurn = false,
				qte = false,
				limbBonus = 1.25,
				actionType = "attack",
				desc = "Базовый физический удар с бонусом по конечностям.",
			},
			{
				id = "ogre_2",
				name = "Землетрясение",
				element = "phys",
				spCost = 14,
				power = 1.65,
				halfTurn = false,
				qte = true,
				limbBonus = 1.40,
				actionType = "attack",
				desc = "QTE удар. Идеально ломает Ноги и Руки боссов.",
			},
			{
				id = "ogre_3",
				name = "Рёв Демона",
				element = "phys",
				spCost = 10,
				power = 0,
				halfTurn = true,
				qte = false,
				actionType = "buff_self",
				buff = { atk = 0.35, crit = 20, turns = 3 },
				desc = "0.5 хода! +35% АТК и +20% Крит себе.",
			},
			{
				id = "ogre_ult",
				name = "Абсолютная Мощь",
				element = "fire",
				spCost = 24,
				power = 2.35,
				halfTurn = false,
				qte = true,
				isUlt = true,
				actionType = "attack",
				desc = "УЛЬТА (Огонь). Сокрушительный удар с QTE.",
			},
		},
	},
	{
		id = "stormblade",
		name = "Stormblade",
		role = "Спидстер / Криты",
		rarity = "Legendary",
		weight = 10,
		color = Color3.fromRGB(59, 130, 246),
		maxHp = 115,
		maxSp = 80,
		atk = 26,
		def = 10,
		crit = 30,
		passiveName = "Motivation",
		passiveDesc = "Каждый КРИТ возвращает +10 SP и добавляет +8% к Chain Burst.",
		quote = "Где твоя мотивация? Покажи мне свою силу.",
		skills = {
			{
				id = "sb_1",
				name = "Ямато-разрез",
				element = "slash",
				spCost = 0,
				power = 1.05,
				halfTurn = false,
				qte = false,
				actionType = "attack",
				desc = "Быстрый разрез катаной (Меч).",
			},
			{
				id = "sb_2",
				name = "Разрез Суда",
				element = "wind",
				spCost = 16,
				power = 1.75,
				halfTurn = false,
				qte = true,
				actionType = "attack",
				desc = "QTE (Шторм). +25% к шансу крита.",
			},
			{
				id = "sb_3",
				name = "Стойка Концентрации",
				element = "wind",
				spCost = 10,
				power = 0,
				halfTurn = true,
				qte = false,
				actionType = "buff_party",
				buff = { crit = 20, turns = 2 },
				desc = "0.5 хода! Вся команда получает +20% Крита.",
			},
			{
				id = "sb_ult",
				name = "Грядущий Шторм",
				element = "slash",
				spCost = 26,
				power = 2.5,
				halfTurn = false,
				qte = true,
				isUlt = true,
				aoeParts = true,
				actionType = "attack",
				desc = "УЛЬТА (Меч). Режет ВСЕ части врага одновременно!",
			},
		},
	},
	{
		id = "monarch",
		name = "Shadow Monarch",
		role = "Ассасин / Дебаффер",
		rarity = "Mythic",
		weight = 6,
		color = Color3.fromRGB(139, 92, 246),
		maxHp = 122,
		maxSp = 85,
		atk = 27,
		def = 11,
		crit = 26,
		passiveName = "Arise",
		passiveDesc = "Когда команда ломает часть босса, вся пати получает +18 HP и +10 SP.",
		quote = "Восстань. Теперь ты сражаешься на моей стороне.",
		skills = {
			{
				id = "mon_1",
				name = "Парные Кинжалы",
				element = "dark",
				spCost = 0,
				power = 1.05,
				halfTurn = false,
				qte = false,
				actionType = "attack",
				desc = "Удар Тенью. +30% урона по дебаффнутым врагам.",
			},
			{
				id = "mon_2",
				name = "Оковы Теней",
				element = "dark",
				spCost = 12,
				power = 0,
				halfTurn = true,
				qte = false,
				actionType = "debuff_enemy",
				buff = { def = 0.30, turns = 3 },
				desc = "0.5 хода! Снижает защиту врага на 30% (3 хода).",
			},
			{
				id = "mon_3",
				name = "Удар Ассасина",
				element = "slash",
				spCost = 15,
				power = 1.7,
				halfTurn = false,
				qte = true,
				actionType = "attack",
				desc = "QTE (Меч). Смертоносный выпад по уязвимостям.",
			},
			{
				id = "mon_ult",
				name = "Легион Теней",
				element = "dark",
				spCost = 28,
				power = 2.55,
				halfTurn = false,
				qte = true,
				isUlt = true,
				aoeParts = true,
				actionType = "attack",
				desc = "УЛЬТА (Тень). Теневая армия бьёт все части врага.",
			},
		},
	},
	{
		id = "infinity",
		name = "Infinity Sorcerer",
		role = "Маг-контроль / Уязвимости",
		rarity = "Mythic",
		weight = 5,
		color = Color3.fromRGB(6, 182, 212),
		maxHp = 118,
		maxSp = 100,
		atk = 28,
		def = 11,
		crit = 22,
		passiveName = "Limitless",
		passiveDesc = "Стартовый барьер 45 в каждом бою. +20% бонус-урона по уязвимостям.",
		quote = "Не переживай. Ведь я — сильнейший.",
		skills = {
			{
				id = "inf_1",
				name = "Лазурный Импульс",
				element = "void",
				spCost = 0,
				power = 1.0,
				halfTurn = false,
				qte = false,
				actionType = "attack",
				desc = "Атака Пустотой без затрат SP.",
			},
			{
				id = "inf_2",
				name = "Алый Взрыв",
				element = "fire",
				spCost = 16,
				power = 1.65,
				halfTurn = false,
				qte = true,
				actionType = "attack",
				desc = "QTE (Огонь). Мощный направленный взрыв.",
			},
			{
				id = "inf_3",
				name = "Барьер Бесконечности",
				element = "void",
				spCost = 14,
				power = 0,
				halfTurn = true,
				qte = false,
				actionType = "shield_party",
				amount = 34,
				desc = "0.5 хода! Щит +34 на всю команду.",
			},
			{
				id = "inf_ult",
				name = "Полое Затмение",
				element = "void",
				spCost = 30,
				power = 2.75,
				halfTurn = false,
				qte = true,
				isUlt = true,
				aoeParts = true,
				actionType = "attack",
				desc = "УЛЬТА (Пустота). Стирает все части врага лучом.",
			},
		},
	},
} :: { Types.ClassDef }

Classes.ById = {} :: { [string]: Types.ClassDef }
for _, c in ipairs(Classes.List) do
	Classes.ById[c.id] = c
end

function Classes.Get(id: string): Types.ClassDef
	return Classes.ById[id] or Classes.List[1]
end

-- Pity-aware weighted class roll (30 = guaranteed Legendary+, 75 = guaranteed Mythic)
function Classes.RollWithPity(pityCounter: number): (Types.ClassDef, boolean)
	local minRarity: Types.Rarity? = nil
	local resetPity = false

	if pityCounter >= 75 then
		minRarity = "Mythic"
		resetPity = true
	elseif pityCounter > 0 and pityCounter % 30 == 0 then
		minRarity = "Legendary"
	end

	local pool: { Types.ClassDef } = {}
	local totalWeight = 0
	for _, c in ipairs(Classes.List) do
		local ok = true
		if minRarity == "Mythic" then
			ok = (c.rarity == "Mythic")
		elseif minRarity == "Legendary" then
			ok = (c.rarity == "Legendary" or c.rarity == "Mythic")
		end
		if ok then
			table.insert(pool, c)
			totalWeight += c.weight
		end
	end

	local roll = math.random() * totalWeight
	for _, c in ipairs(pool) do
		roll -= c.weight
		if roll <= 0 then
			if c.rarity == "Mythic" then
				resetPity = true
			end
			return c, resetPity
		end
	end

	local fallback = pool[1] or Classes.List[1]
	return fallback, fallback.rarity == "Mythic"
end

return Classes
