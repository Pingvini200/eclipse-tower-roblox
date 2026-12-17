--!strict
local Types = require(script.Parent.Types)

local ShuffleCards = {}

ShuffleCards.List = {
	{
		id = "overclock",
		arcana = "Аркана Мага",
		title = "+1 Ход в каждом раунде",
		tag = "Экономика ходов",
		desc = "Команда начинает каждый раунд с +1 дополнительным ромбом хода.",
		effect = { extraTurn = 1 },
	},
	{
		id = "limb_breaker",
		arcana = "Аркана Силы",
		title = "+45% урона по частям тела",
		tag = "Тактика",
		desc = "Все атаки по Ногам, Рукам и Крыльям врагов наносят на 45% больше урона.",
		effect = { limbMult = 0.45 },
	},
	{
		id = "vampire_crit",
		arcana = "Аркана Дьявола",
		title = "Криты лечат 12 HP",
		tag = "Выживание",
		desc = "Каждый критический удар или попадание в уязвимость лечит героя на 12 HP.",
		effect = { critHeal = 12 },
	},
	{
		id = "sp_siphon",
		arcana = "Аркана Звезды",
		title = "+14 SP за уязвимость",
		tag = "Энергия",
		desc = "Попадание в уязвимость врага восстанавливает герою +14 SP.",
		effect = { weakSp = 14 },
	},
	{
		id = "glass_cannon",
		arcana = "Аркана Башни",
		title = "+35% к урону и +15% Крит",
		tag = "Урон",
		desc = "Все герои наносят +35% урона и получают +15% к шансу крита.",
		effect = { dmgMult = 0.35, critBonus = 15 },
	},
	{
		id = "synergy_rush",
		arcana = "Аркана Солнца",
		title = "Быстрый Chain Burst + Хил",
		tag = "Кооп-ульта",
		desc = "Chain Burst копится в 1.6× быстрее + полное лечение всей команды.",
		effect = { synergyMult = 0.6, fullHeal = true },
	},
} :: { Types.ShuffleCardDef }

ShuffleCards.ById = {} :: { [string]: Types.ShuffleCardDef }
for _, card in ipairs(ShuffleCards.List) do
	ShuffleCards.ById[card.id] = card
end

function ShuffleCards.PickRandom(count: number): { Types.ShuffleCardDef }
	local pool = table.clone(ShuffleCards.List)
	local result: { Types.ShuffleCardDef } = {}
	for _ = 1, math.min(count, #pool) do
		local idx = math.random(1, #pool)
		table.insert(result, table.remove(pool, idx) :: Types.ShuffleCardDef)
	end
	return result
end

return ShuffleCards
