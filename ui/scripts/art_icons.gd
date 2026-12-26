class_name ArtIcons
extends RefCounted
## The framed pictures the game already has, by what they stand for in the
## windows: services of the townspeople, enchantments and attributes.

const _TALENTS := "res://abilities/icons/talents/%s.png"
const _PICTURES := {
	"trade": "res://ui/art/icons/bar_bag.png",
	"gold": "res://ui/art/gold/coin.png",
	"gem": "res://ui/art/gems/gem.png",
	"dust": "res://ui/art/icons/dust.png",
	"roulette": "res://ui/art/icons/roulette.png",
	"chest_wood": "res://ui/art/icons/chest_wood.png",
	"chest_iron": "res://ui/art/icons/chest_iron.png",
	"chest_bronze": "res://ui/art/icons/chest_bronze.png",
	"chest_silver": "res://ui/art/icons/chest_silver.png",
	"chest_gold": "res://ui/art/icons/chest_gold.png",
	"chest_platinum": "res://ui/art/icons/chest_platinum.png",
	"player_market": _TALENTS % "second_wind",
	"catalog": _TALENTS % "spell_slot",
	"forge": _TALENTS % "weapon_mastery",
	"repair": _TALENTS % "bulwark",
	"enchant": _TALENTS % "mana_affinity",
	"training": _TALENTS % "battle_rhythm",
	"tasks": _TALENTS % "hunter_instinct",
	"ranking": _TALENTS % "vocation_master",
	"duel": _TALENTS % "critical_strike",
	"loyalty": _TALENTS % "regeneration",
	"bosses": _TALENTS % "berserker",
	"outfits": "res://ui/art/icons/bar_person.png",
	"person": "res://ui/art/icons/bar_person.png",
	"guild": _TALENTS % "hardy",
	"talents": "res://ui/art/icons/bar_talent.png",
	"options": "res://ui/art/icons/bar_gear.png",
	"feedback": "res://ui/art/icons/bar_letter.png",
	"switch": "res://ui/art/icons/bar_swap.png",
	"bans": "res://ui/art/icons/bar_ban.png",
	"menu": "res://ui/art/icons/bar_menu.png",
	"talk": "res://ui/art/icons/bar_chat.png",
	"portal": _TALENTS % "spell_reach",
	"experience": _TALENTS % "quick_cast",
	"health": _TALENTS % "vigor",
	"mana": _TALENTS % "mana_affinity",
	"defense": _TALENTS % "bulwark",
	"speed": _TALENTS % "movement_training",
	"lamina_ardente": _TALENTS % "berserker",
	"pele_de_pedra": _TALENTS % "tough_skin",
	"sangue_forte": _TALENTS % "vigor",
	"furia_elemental": _TALENTS % "critical_strike",
	"mente_veloz": _TALENTS % "quick_cast",
	"golpe_amplo": _TALENTS % "spell_reach",
	"couraca_runica": _TALENTS % "bulwark",
	"bencao_vital": _TALENTS % "regeneration",
	"passo_leve": _TALENTS % "movement_training",
}


## The enchantments' picture also serves one this version doesn't know yet.
static func texture(meaning: String) -> Texture2D:
	return load(_PICTURES.get(meaning, _PICTURES["enchant"])) as Texture2D


## Puts the picture at the start of a button.
static func on_button(button: Button, meaning: String) -> void:
	button.icon = texture(meaning)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_constant_override("icon_max_width", 28)
