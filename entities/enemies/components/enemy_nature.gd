class_name EnemyNature
## What a common monster is made of: the element of its blows, the one it
## resists and the one that hurts it more. Each monster only says its nature
## (enemy_roster.json, or its own scene); bosses have their own resistances in
## entities/bosses/data. The pairs keep the four vocations even over the stages:
## changing one means checking the others.

const RESISTS := 0.15
const SUFFERS := -0.15

const _E := DamageCalculator.Element
const KINDS := {
	&"fire": {"attack": _E.FIRE, "resistances": {_E.FIRE: RESISTS, _E.ICE: SUFFERS}},
	&"ice": {"attack": _E.ICE, "resistances": {_E.ICE: RESISTS, _E.FIRE: SUFFERS}},
	&"water": {"attack": _E.ICE, "resistances": {_E.ICE: RESISTS, _E.EARTH: SUFFERS}},
	&"earth": {"attack": _E.EARTH, "resistances": {_E.EARTH: RESISTS, _E.FIRE: SUFFERS}},
	&"storm": {"attack": _E.ENERGY, "resistances": {_E.ENERGY: RESISTS, _E.ICE: SUFFERS}},
	&"light": {"attack": _E.HOLY, "resistances": {_E.HOLY: RESISTS, _E.PHYSICAL: SUFFERS}},
	&"undead": {"attack": _E.DEATH, "resistances": {_E.DEATH: RESISTS, _E.FIRE: SUFFERS}},
	&"armored": {"attack": _E.PHYSICAL, "resistances": {_E.PHYSICAL: RESISTS, _E.ICE: SUFFERS}},
	&"beast": {"attack": _E.PHYSICAL, "resistances": {_E.HOLY: SUFFERS}},
}
