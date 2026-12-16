extends AbilityUpgrade
class_name SpellUpgrade
## A choice from the stage's spell bar: learn a vocation spell, or improve
## one already learned (more damage, a bigger area or a shorter recharge).

enum Kind { LEARN, DAMAGE, AREA, COOLDOWN }

var spell: SpellData
var kind: Kind = Kind.LEARN
