--!strict
local Types = require(script.Parent.Types)

export type ElementInfo = {
	id: Types.ElementId,
	label: string,
	icon: string,
	color: Color3,
}

local Elements: { [Types.ElementId]: ElementInfo } = {
	phys = {
		id = "phys",
		label = "Физ",
		icon = "👊",
		color = Color3.fromRGB(239, 68, 68),
	},
	slash = {
		id = "slash",
		label = "Меч",
		icon = "⚔️",
		color = Color3.fromRGB(148, 163, 184),
	},
	fire = {
		id = "fire",
		label = "Огонь",
		icon = "🔥",
		color = Color3.fromRGB(249, 115, 22),
	},
	wind = {
		id = "wind",
		label = "Шторм",
		icon = "⚡",
		color = Color3.fromRGB(59, 130, 246),
	},
	void = {
		id = "void",
		label = "Пустота",
		icon = "🌀",
		color = Color3.fromRGB(6, 182, 212),
	},
	dark = {
		id = "dark",
		label = "Тень",
		icon = "🌑",
		color = Color3.fromRGB(139, 92, 246),
	},
	light = {
		id = "light",
		label = "Свет",
		icon = "✨",
		color = Color3.fromRGB(250, 204, 21),
	},
}

return Elements
