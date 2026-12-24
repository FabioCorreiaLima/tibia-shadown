class_name DeathStyle
extends RefCounted
## How a creature whose drawing has no death animation dies, by the kind of body
## it has. A family that isn't here falls to its side.

const TOPPLE := &"topple"    # people and giants: fall to one side and lie there
const FLIP := &"flip"        # beasts: jump and land on their backs
const SHATTER := &"shatter"  # bones, stone and wood: break into pieces
const MELT := &"melt"        # slimes: spread into a puddle
const VANISH := &"vanish"    # spirits: go up in pieces, like smoke

const STYLES := {
	FLIP: ["abyssshark", "coralcrab", "giantant", "jackal",
		"shadowjackal", "shadowwolf"],
	SHATTER: ["bonedragon", "bushmage", "bushsniper", "evil_tree", "forest_elder", "glass_angel", "hornedskeleton",
		"ore_golem", "skeleton", "skeletonarcher", "skeletonmage", "skeletonwarrior", "stone_king", "stonegolem"],
	MELT: ["bloodslime", "bubbleslime", "knightslime"],
	VANISH: ["electricsprite", "firesprite", "lich", "reapermage", "shadowdragon", "storm_lord"],
}


## The style of the creature these frames draw: their file has the family's name.
static func of(frames: SpriteFrames) -> StringName:
	var family := frames.resource_path.get_file().get_basename()
	for style: StringName in STYLES:
		if family in STYLES[style]:
			return style
	return TOPPLE
