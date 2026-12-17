--!strict
-- Shared Luau type definitions for ECLIPSE TOWER

export type ElementId = "phys" | "slash" | "fire" | "wind" | "void" | "dark" | "light"
export type Rarity = "Rare" | "Epic" | "Legendary" | "Mythic"
export type TurnGemState = "full" | "half" | "empty"
export type QteGrade = "perfect" | "good" | "miss"

export type BuffSpec = {
	atk: number?,
	def: number?,
	crit: number?,
	turns: number,
}

export type SkillDef = {
	id: string,
	name: string,
	element: ElementId,
	spCost: number,
	power: number,
	halfTurn: boolean,
	qte: boolean,
	isUlt: boolean?,
	aoeParts: boolean?,
	limbBonus: number?,
	actionType: ("attack" | "buff_self" | "buff_party" | "heal_party" | "shield_party" | "debuff_enemy")?,
	buff: BuffSpec?,
	amount: number?,
	healParty: number?,
	desc: string,
}

export type ClassDef = {
	id: string,
	name: string,
	role: string,
	rarity: Rarity,
	weight: number,
	color: Color3,
	maxHp: number,
	maxSp: number,
	atk: number,
	def: number,
	crit: number,
	passiveName: string,
	passiveDesc: string,
	quote: string,
	skills: { SkillDef },
}

export type EnemyPartDef = {
	id: "legs" | "arms" | "core",
	name: string,
	role: string,
	maxHp: number,
	weak: { ElementId },
	resist: { ElementId },
	isCore: boolean?,
}

export type EnemyDef = {
	name: string,
	title: string,
	atk: number,
	specialName: string,
	specialPart: "arms" | "legs",
	isBoss: boolean?,
	color: Color3,
	parts: { EnemyPartDef },
}

export type EncounterDef = {
	floor: number,
	encounterType: "battle" | "event",
	zone: string,
	subtitle: string,
	enemy: EnemyDef?,
}

export type ShuffleCardDef = {
	id: string,
	arcana: string,
	title: string,
	tag: string,
	desc: string,
	effect: {
		extraTurn: number?,
		limbMult: number?,
		critHeal: number?,
		weakSp: number?,
		dmgMult: number?,
		critBonus: number?,
		synergyMult: number?,
		fullHeal: boolean?,
	},
}

return {}
