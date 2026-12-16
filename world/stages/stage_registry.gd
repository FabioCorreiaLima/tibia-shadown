class_name StageRegistry
## Every hunting ground the town portal can open.  To add a stage, add a row
## here with its scene; rows with an empty scene show as "Em breve".

const STAGES := [
	{
		"id": "lich_inferno",
		"title": "Inferno de Lich",
		"description": "Arena clássica com ondas variadas de monstros.",
		"scene": "res://world/arena/main.tscn",
		"level": 1,
	},
	{
		"id": "dark_forest",
		"title": "Floresta Sombria",
		"description": "Esqueletos, slimes, arqueiros e magos do mato. Chefe: Matriarca dos Espinhos.",
		"scene": "res://world/stages/dark_forest.tscn",
		"level": 1,
	},
	{
		"id": "ancient_ruins",
		"title": "Ruínas Antigas",
		"description": "Soldados esqueleto, slimes sombrios e espíritos da terra. Chefe: Olho Coroado.",
		"scene": "res://world/stages/ancient_ruins.tscn",
		"level": 1,
	},
	{
		"id": "ice_caverns",
		"title": "Cavernas Geladas",
		"description": "Criaturas do gelo. Chefe: Colosso Glacial.",
		"scene": "res://world/stages/ice_caverns.tscn",
		"level": 1,
	},
	{
		"id": "forgotten_crypt",
		"title": "Cripta Esquecida",
		"description": "Mortos-vivos guardam os túmulos dos antigos reis. Chefe: Rei Ossário.",
		"scene": "res://world/stages/forgotten_crypt.tscn",
		"level": 20,
	},
	{
		"id": "poison_swamp",
		"title": "Pântano Venenoso",
		"description": "Slimes venenosos e criaturas do lodo. Chefe: Hidra do Lodo.",
		"scene": "res://world/stages/poison_swamp.tscn",
		"level": 35,
	},
	{
		"id": "praca_da_capela",
		"title": "Praça da Capela",
		"description": "A praça calçada em frente à capela branca. Chefe: Gárgula do Campanário.",
		"scene": "res://world/stages/praca_da_capela.tscn",
		"level": 10,
	},
	{
		"id": "nave_da_catedral",
		"title": "Nave da Catedral",
		"description": "Tapete azul, bancos de madeira e o altar das bacias. Chefe: Cavaleiro do Vitral.",
		"scene": "res://world/stages/nave_da_catedral.tscn",
		"level": 15,
	},
	{
		"id": "claustro_dos_monges",
		"title": "Claustro dos Monges",
		"description": "O jardim cercado de colunas onde os monges rezavam. Chefe: Abadessa Espectral.",
		"scene": "res://world/stages/claustro_dos_monges.tscn",
		"level": 25,
	},
	{
		"id": "salao_das_estatuas",
		"title": "Salão das Estátuas",
		"description": "Fileiras de estátuas de heróis com suas armas. Chefe: Estátua Desperta.",
		"scene": "res://world/stages/salao_das_estatuas.tscn",
		"level": 40,
	},
	{
		"id": "catedral_profanada",
		"title": "Catedral Profanada",
		"description": "A catedral à noite, com bancos quebrados e runas verdes. Chefe: Arcebispo Profano.",
		"scene": "res://world/stages/catedral_profanada.tscn",
		"level": 50,
	},
]


static func all() -> Array:
	return STAGES


static func is_available(stage: Dictionary) -> bool:
	var scene := str(stage.get("scene", ""))
	return not scene.is_empty() and ResourceLoader.exists(scene)
