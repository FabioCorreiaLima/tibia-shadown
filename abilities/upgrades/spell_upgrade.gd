extends AbilityUpgrade
class_name SpellUpgrade
## A choice from the stage's spell bar: learn a vocation spell, or improve
## one already learned. Spells with stars (SpellData.star_effects) go up one
## star at a time (STAR); the others get more damage, a bigger area or a
## shorter recharge.

enum Kind { LEARN, DAMAGE, AREA, COOLDOWN, STAR }

var spell: SpellData
var kind: Kind = Kind.LEARN
## Star flow shown on the card for spells with stars: stars the spell has now,
## the star this choice gives, and the most it can reach (0 = no stars).
var stars_now := 0
var stars_next := 0
var stars_max := 0
