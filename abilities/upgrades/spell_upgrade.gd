extends AbilityUpgrade
class_name SpellUpgrade
## A choice from the stage's spell bar: learn a vocation spell, or improve
## one already learned. Spells with stars (SpellData.star_effects) go up one
## star at a time (STAR); the others get more damage, a bigger area or a
## shorter recharge.

enum Kind { LEARN, DAMAGE, AREA, COOLDOWN, STAR }

var spell: SpellData
var kind: Kind = Kind.LEARN
