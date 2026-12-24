class_name StageRegistry
## Every hunting ground the town portal can open.  To add a stage, add a row
## here with its scene; rows with an empty scene show as "Em breve".
## "portal" is the colour of the way there (PortalEffects.THEMES; arcane when left out).

const STAGES := [
	{
		"id": "lich_inferno",
		"title": "Inferno de Lich",
		"description": "O salão do lich, cercado de fogo das almas. Chefe: Behemoth Abissal.",
		"scene": "res://world/stages/lich_inferno.tscn",
		"level": 1,
		"portal": "ember",
	},
	{
		"id": "dark_forest",
		"title": "Floresta Sombria",
		"description": "Esqueletos, slimes, arqueiros e magos do mato. Chefe: Matriarca dos Espinhos.",
		"scene": "res://world/stages/dark_forest.tscn",
		"level": 1,
		"portal": "verdant",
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
		"portal": "tide",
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
		"portal": "verdant",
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
	{
		"id": "oasis_das_dunas",
		"title": "Oásis das Dunas",
		"description": "Areia quente, palmeiras em volta de um lago e tendas de viajantes. Chefe: Escaravelho das Dunas.",
		"scene": "res://world/stages/oasis_das_dunas.tscn",
		"level": 5,
		"portal": "ember",
	},
	{
		"id": "acampamento_orc",
		"title": "Acampamento Orc",
		"description": "Tendas de couro e fogueiras atrás de uma paliçada, com tambores de guerra e jaulas. Chefe: Chefe Urzok.",
		"scene": "res://world/stages/acampamento_orc.tscn",
		"level": 28,
		"portal": "ember",
	},
	{
		"id": "porto_naufragado",
		"title": "Porto Naufragado",
		"description": "Píeres de madeira sobre o mar, caixotes e um mastro partido na praia. Chefe: Caranguejo Couraçado.",
		"scene": "res://world/stages/porto_naufragado.tscn",
		"level": 30,
		"portal": "tide",
	},
	{
		"id": "forja_vulcanica",
		"title": "Forja Vulcânica",
		"description": "Rios de lava, bigornas e braseiros no chão de basalto. Chefe: Ferreiro de Magma.",
		"scene": "res://world/stages/forja_vulcanica.tscn",
		"level": 45,
		"portal": "ember",
	},
	{
		"id": "bosque_dos_cogumelos",
		"title": "Bosque dos Cogumelos",
		"description": "Um bosque escuro de cogumelos gigantes que brilham. Chefe: Ancião do Bosque.",
		"scene": "res://world/stages/bosque_dos_cogumelos.tscn",
		"level": 55,
		"portal": "verdant",
	},
	{
		"id": "cidadela_celeste",
		"title": "Cidadela Celeste",
		"description": "Plataformas de pedra sobre as nuvens, ligadas por pontes. Chefe: Senhor da Tempestade.",
		"scene": "res://world/stages/cidadela_celeste.tscn",
		"level": 65,
		"portal": "tide",
	},
	{
		"id": "mina_abandonada",
		"title": "Mina Abandonada",
		"description": "Galerias de pedra com trilhos, carrinhos de minério e buracos sem fundo. Chefe: Golem de Minério.",
		"scene": "res://world/stages/mina_abandonada.tscn",
		"level": 72,
	},
	{
		"id": "caverna_de_cristal",
		"title": "Caverna de Cristal",
		"description": "Uma caverna escura iluminada por cristais roxos em volta de lagos que brilham. Chefe: Aranha de Cristal.",
		"scene": "res://world/stages/caverna_de_cristal.tscn",
		"level": 80,
		"portal": "tide",
	},
	{
		"id": "campo_de_cinzas",
		"title": "Campo de Cinzas",
		"description": "Uma planície queimada, com árvores mortas, colunas de fogo e rachaduras em chamas. Chefe: Titã de Fogo e Gelo.",
		"scene": "res://world/stages/campo_de_cinzas.tscn",
		"level": 90,
		"portal": "ember",
	},
	{
		"id": "bosque_das_ruinas",
		"title": "Bosque das Ruínas",
		"description": "Árvores mágicas crescem sobre torres e colunas caídas, e um culto se esconde entre elas. Chefe: Arquimago Rubro.",
		"scene": "res://world/stages/bosque_das_ruinas.tscn",
		"level": 18,
		"portal": "verdant",
	},
	{
		"id": "templo_em_ruinas",
		"title": "Templo em Ruínas",
		"description": "Salões de pedra com altar, estátuas e tesouros, tomados por um culto. Chefe: Profeta do Templo.",
		"scene": "res://world/stages/templo_em_ruinas.tscn",
		"level": 60,
	},
	{
		"id": "terra_dos_mortos",
		"title": "Terra dos Mortos",
		"description": "Um vale de ossos, tronos e lagos verdes, onde o rei gigante ainda tenta sair do chão. Chefe: Lorde Vampiro.",
		"scene": "res://world/stages/terra_dos_mortos.tscn",
		"level": 100,
	},
	{
		"id": "fortaleza_dos_anoes",
		"title": "Fortaleza dos Anões",
		"description": "Salões de pedra e ouro em volta de um rio de lava, com forjas, tesouro e banquete. Chefe: Rei Durgan.",
		"scene": "res://world/stages/fortaleza_dos_anoes.tscn",
		"level": 110,
		"portal": "ember",
	},
	{
		"id": "terra_amaldicoada",
		"title": "Terra Amaldiçoada",
		"description": "A terra virou carne: raízes vermelhas, plantas com dentes e olhos por toda parte. Chefe: Feiticeiro da Carne.",
		"scene": "res://world/stages/terra_amaldicoada.tscn",
		"level": 120,
	},
	{
		"id": "templo_submerso",
		"title": "Templo Submerso",
		"description": "Salões de mosaico e coral ligados por pontes sobre o abismo, à luz de pérolas gigantes. Chefe: Rei Afogado.",
		"scene": "res://world/stages/templo_submerso.tscn",
		"level": 130,
		"portal": "tide",
	},
]


static func all() -> Array:
	return STAGES


## The stage whose scene this is, or empty for any other scene.
static func id_of_scene(scene_path: String) -> String:
	for stage in STAGES:
		if stage["scene"] == scene_path and not scene_path.is_empty():
			return stage["id"]
	return ""


## The stage's name, or the id itself when the game doesn't know it.
static func title_of(stage_id: String) -> String:
	for stage in all():
		if stage["id"] == stage_id:
			return stage["title"]
	return stage_id


## The level a stage is made for; 1 when there is no such stage.
static func level_of(stage_id: String) -> int:
	for stage in STAGES:
		if stage["id"] == stage_id:
			return int(stage["level"])
	return 1


## The picture of the stage shown in the portal, or null. Made by
## tools/world/build_stage_previews.gd.
static func preview(stage_id: String) -> Texture2D:
	var path := "res://world/stages/previews/%s.jpg" % stage_id
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


static func is_available(stage: Dictionary) -> bool:
	var scene := str(stage.get("scene", ""))
	return not scene.is_empty() and ResourceLoader.exists(scene)


## The portal's colour for a stage, by its id or its scene.
static func portal_theme(id_or_scene: String) -> String:
	for stage in STAGES:
		if stage["id"] == id_or_scene or stage["scene"] == id_or_scene:
			return stage.get("portal", PortalEffects.DEFAULT_THEME)
	return PortalEffects.DEFAULT_THEME
