class_name Elements
## The names and colours of the elements, in the order of DamageCalculator.Element.

## How the server writes each one (home_spells.effect, home_item.protecao_elementos).
const KEYS: Array[String] = ["physical", "fire", "energy", "ice", "earth", "holy", "death"]
const NAMES: Array[String] = ["Físico", "Fogo", "Energia", "Gelo", "Terra", "Luz", "Morte"]
## What an arrow with the element looks like.
const COLORS: Array[Color] = [Color.WHITE, Color("#FF9A5C"), Color("#FFE66B"), Color("#8FD8FF"), Color("#9BE070"), Color("#FFF3A8"), Color("#C58BFF")]


## "Fogo 5%, Gelo -3%", from what the server sends: {"fire": 5, "ice": -3}.
static func shares_text(shares: Dictionary) -> String:
	var parts: PackedStringArray = []
	for index in KEYS.size():
		if shares.has(KEYS[index]):
			parts.append("%s %d%%" % [NAMES[index], int(shares[KEYS[index]])])
	return ", ".join(parts)


## The elements with a resistance above zero or, with `weak`, below it: "Fogo, Gelo".
static func names_in(resistances: Dictionary, weak: bool) -> String:
	var parts: PackedStringArray = []
	for index in NAMES.size():
		var share := float(resistances.get(index, 0.0))
		if (share < 0.0) if weak else (share > 0.0):
			parts.append(NAMES[index])
	return ", ".join(parts)
