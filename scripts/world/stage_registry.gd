class_name StageRegistry
## Every hunting ground the town portal can open.  To add a stage, add a row
## here with its scene; rows with an empty scene show as "Em breve".

const STAGES := [
	{
		"id": "lich_inferno",
		"title": "Inferno de Lich",
		"description": "Arena clássica com ondas variadas de monstros.",
		"scene": "res://scenes/main/main.tscn",
		"level": 1,
	},
	{
		"id": "dark_forest",
		"title": "Floresta Sombria",
		"description": "Esqueletos, slimes, arqueiros e magos do mato.",
		"scene": "res://scenes/stages/dark_forest.tscn",
		"level": 1,
	},
	{
		"id": "ancient_ruins",
		"title": "Ruínas Antigas",
		"description": "Soldados esqueleto, slimes sombrios e espíritos da terra.",
		"scene": "res://scenes/stages/ancient_ruins.tscn",
		"level": 1,
	},
	{
		"id": "ice_caverns",
		"title": "Cavernas Geladas",
		"description": "Criaturas do gelo e um chefe no fim do caminho.",
		"scene": "res://scenes/stages/ice_caverns.tscn",
		"level": 1,
	},
	{
		"id": "forgotten_crypt",
		"title": "Cripta Esquecida",
		"description": "Mortos-vivos guardam os túmulos dos antigos reis.",
		"scene": "",
		"level": 20,
	},
	{
		"id": "poison_swamp",
		"title": "Pântano Venenoso",
		"description": "Serpentes, sapos gigantes e névoa tóxica.",
		"scene": "",
		"level": 35,
	},
]


static func all() -> Array:
	return STAGES


static func is_available(stage: Dictionary) -> bool:
	var scene := str(stage.get("scene", ""))
	return not scene.is_empty() and ResourceLoader.exists(scene)
