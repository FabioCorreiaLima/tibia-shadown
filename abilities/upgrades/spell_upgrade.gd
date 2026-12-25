extends AbilityUpgrade
class_name SpellUpgrade
## A choice from the stage's spell bar: learn a vocation spell, or give one
## more star to a spell already learned (SpellData.star_effects).

enum Kind { LEARN, STAR }

var spell: SpellData
var kind: Kind = Kind.LEARN
## Shown on the card: the stars the spell has now, the star this choice gives
## and the most it can reach.
var stars_now := 0
var stars_next := 0
var stars_max := 0
