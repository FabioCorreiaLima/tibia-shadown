class_name ItemDatabase
extends RefCounted
## Every item the player can own, buy or equip.  Pure data, read by the
## PlayerInventory autoload, the item cards and the market.

const ICON_DIR := "res://assets/items/"

## Equipment slots in the order the paperdoll shows them.
const SLOTS := ["amulet", "head", "backpack", "weapon", "body", "shield", "ring", "legs", "boots"]

const SLOT_NAMES := {
	"amulet": "Amuleto",
	"head": "Cabeça",
	"backpack": "Mochila",
	"weapon": "Arma",
	"body": "Armadura",
	"shield": "Escudo",
	"ring": "Anel",
	"legs": "Pernas",
	"boots": "Botas",
}

## Icon drawn faintly inside an empty equipment slot.
const SLOT_PLACEHOLDER := {
	"amulet": "amulet_ruby",
	"head": "helmet_steel",
	"backpack": "backpack",
	"weapon": "sword_steel",
	"body": "armor_plate",
	"shield": "shield_iron",
	"ring": "ring_life",
	"legs": "legs_plate",
	"boots": "boots_steel",
}

const RARITIES := {
	"common": {"name": "Comum", "color": Color("#C9C2B4")},
	"uncommon": {"name": "Incomum", "color": Color("#7FD06A")},
	"rare": {"name": "Raro", "color": Color("#5EA8F0")},
	"epic": {"name": "Épico", "color": Color("#B57CF0")},
	"legendary": {"name": "Lendário", "color": Color("#F0A63C")},
}

const CATEGORIES := {
	"all": "Todos",
	"weapon": "Armas",
	"armor": "Defesa",
	"accessory": "Acessórios",
	"consumable": "Consumíveis",
}

const TYPE_NAMES := {
	"weapon": "Arma",
	"shield": "Escudo",
	"head": "Capacete",
	"body": "Armadura",
	"legs": "Calças",
	"boots": "Botas",
	"amulet": "Amuleto",
	"ring": "Anel",
	"backpack": "Mochila",
	"consumable": "Consumível",
	"tool": "Ferramenta",
}

const VOCATION_NAMES := {
	"knight": "Cavaleiro",
	"paladin": "Paladino",
	"sorcerer": "Feiticeiro",
	"druid": "Druida",
}

## Fields: name, type, slot (equipment slot or ""), rarity, icon, level,
## vocations (empty = all), attack, defense, armor, bonus (text), effect
## (consumables), price (buy), sell, stack, desc.
const ITEMS := {
	"sword_short": {"name": "Espada Curta", "type": "weapon", "slot": "weapon", "rarity": "common", "attack": 8, "defense": 6, "level": 1, "vocations": ["knight", "paladin"], "price": 60, "sell": 15, "desc": "Lâmina simples de ferro, boa para quem está começando."},
	"sword_steel": {"name": "Espada de Aço", "type": "weapon", "slot": "weapon", "rarity": "uncommon", "attack": 16, "defense": 12, "level": 8, "vocations": ["knight"], "price": 420, "sell": 110, "desc": "Forjada nas oficinas da cidade, equilibrada e resistente."},
	"sword_fire": {"name": "Lâmina Flamejante", "type": "weapon", "slot": "weapon", "rarity": "epic", "attack": 30, "defense": 18, "level": 30, "vocations": ["knight"], "bonus": "+10% dano de fogo", "price": 4800, "sell": 1200, "desc": "O metal nunca esfria. Queima quem estiver no caminho."},
	"axe": {"name": "Machado de Batalha", "type": "weapon", "slot": "weapon", "rarity": "uncommon", "attack": 20, "defense": 8, "level": 12, "vocations": ["knight"], "price": 640, "sell": 160, "desc": "Pesado, mas abre caminho entre escudos."},
	"mace": {"name": "Maça Cravejada", "type": "weapon", "slot": "weapon", "rarity": "rare", "attack": 24, "defense": 14, "level": 20, "vocations": ["knight"], "price": 1500, "sell": 380, "desc": "Cravos de aço que amassam qualquer armadura."},
	"bow": {"name": "Arco de Caça", "type": "weapon", "slot": "weapon", "rarity": "uncommon", "attack": 18, "defense": 0, "level": 8, "vocations": ["paladin"], "bonus": "Alcance 6", "price": 520, "sell": 130, "desc": "Madeira flexível e corda trançada. Preciso a distância."},
	"staff_wood": {"name": "Cajado da Floresta", "type": "weapon", "slot": "weapon", "rarity": "uncommon", "attack": 14, "defense": 4, "level": 8, "vocations": ["druid"], "bonus": "+8% cura", "price": 480, "sell": 120, "desc": "Uma esmeralda viva pulsa no topo do cajado."},
	"staff_arcane": {"name": "Cajado Arcano", "type": "weapon", "slot": "weapon", "rarity": "rare", "attack": 22, "defense": 6, "level": 20, "vocations": ["sorcerer"], "bonus": "+10% dano mágico", "price": 1800, "sell": 450, "desc": "Concentra energia arcana em um cristal violeta."},
	"shield_wood": {"name": "Escudo de Madeira", "type": "shield", "slot": "shield", "rarity": "common", "defense": 10, "level": 1, "vocations": [], "price": 40, "sell": 10, "desc": "Tábuas reforçadas com um disco de ferro."},
	"shield_iron": {"name": "Escudo de Ferro", "type": "shield", "slot": "shield", "rarity": "uncommon", "defense": 18, "level": 10, "vocations": ["knight", "paladin"], "price": 520, "sell": 130, "desc": "Chapa grossa que segura golpes pesados."},
	"shield_royal": {"name": "Escudo Real", "type": "shield", "slot": "shield", "rarity": "legendary", "defense": 32, "level": 40, "vocations": ["knight", "paladin"], "bonus": "+5% resistência a tudo", "price": 9500, "sell": 2400, "desc": "Carrega o brasão da antiga guarda do reino."},
	"helmet_leather": {"name": "Capacete de Couro", "type": "head", "slot": "head", "rarity": "common", "armor": 1, "level": 1, "vocations": [], "price": 25, "sell": 6, "desc": "Couro curtido que protege de arranhões."},
	"helmet_steel": {"name": "Elmo de Aço", "type": "head", "slot": "head", "rarity": "rare", "armor": 6, "level": 15, "vocations": ["knight", "paladin"], "price": 1100, "sell": 280, "desc": "Elmo com viseira e uma pluma vermelha."},
	"hood_mage": {"name": "Capuz Místico", "type": "head", "slot": "head", "rarity": "uncommon", "armor": 2, "level": 8, "vocations": ["sorcerer", "druid"], "bonus": "+5 mana", "price": 380, "sell": 95, "desc": "Tecido encantado que guarda energia mágica."},
	"armor_leather": {"name": "Armadura de Couro", "type": "body", "slot": "body", "rarity": "common", "armor": 4, "level": 1, "vocations": [], "price": 70, "sell": 18, "desc": "Leve e confortável para longas caçadas."},
	"armor_plate": {"name": "Armadura de Placas", "type": "body", "slot": "body", "rarity": "rare", "armor": 11, "level": 20, "vocations": ["knight", "paladin"], "price": 2200, "sell": 550, "desc": "Placas de aço sobrepostas. Pesada e muito segura."},
	"robe_mage": {"name": "Manto Azul", "type": "body", "slot": "body", "rarity": "uncommon", "armor": 5, "level": 10, "vocations": ["sorcerer", "druid"], "bonus": "+10 mana", "price": 640, "sell": 160, "desc": "Bordado com fios de ouro e runas de proteção."},
	"legs_leather": {"name": "Calça de Couro", "type": "legs", "slot": "legs", "rarity": "common", "armor": 1, "level": 1, "vocations": [], "price": 30, "sell": 8, "desc": "Proteção básica para as pernas."},
	"legs_plate": {"name": "Calça de Placas", "type": "legs", "slot": "legs", "rarity": "rare", "armor": 7, "level": 20, "vocations": ["knight", "paladin"], "price": 1600, "sell": 400, "desc": "Combina com a armadura de placas."},
	"boots_leather": {"name": "Botas de Couro", "type": "boots", "slot": "boots", "rarity": "common", "armor": 1, "level": 1, "vocations": [], "price": 20, "sell": 5, "desc": "Solado firme para andar longe."},
	"boots_steel": {"name": "Botas de Aço", "type": "boots", "slot": "boots", "rarity": "uncommon", "armor": 3, "level": 12, "vocations": [], "bonus": "+5 velocidade", "price": 700, "sell": 175, "desc": "Biqueira de aço e passos firmes."},
	"amulet_ruby": {"name": "Amuleto de Rubi", "type": "amulet", "slot": "amulet", "rarity": "rare", "armor": 1, "level": 15, "vocations": [], "bonus": "+20 vida", "price": 1300, "sell": 330, "desc": "A pedra aquece quando o perigo se aproxima."},
	"amulet_sapphire": {"name": "Amuleto de Safira", "type": "amulet", "slot": "amulet", "rarity": "epic", "armor": 2, "level": 25, "vocations": ["sorcerer", "druid"], "bonus": "+40 mana", "price": 3600, "sell": 900, "desc": "Guarda o brilho de um lago congelado."},
	"ring_life": {"name": "Anel da Vida", "type": "ring", "slot": "ring", "rarity": "uncommon", "level": 5, "vocations": [], "bonus": "Regenera 2 vida/s", "price": 450, "sell": 110, "desc": "Uma pequena esmeralda que acelera a cura."},
	"ring_power": {"name": "Anel do Poder", "type": "ring", "slot": "ring", "rarity": "legendary", "level": 35, "vocations": [], "bonus": "+8% dano", "price": 8000, "sell": 2000, "desc": "Dizem que pertenceu a um rei esquecido."},
	"backpack": {"name": "Mochila de Couro", "type": "backpack", "slot": "backpack", "rarity": "common", "level": 1, "vocations": [], "bonus": "20 espaços", "price": 20, "sell": 5, "desc": "Guarda tudo o que você encontra pelo caminho."},
	"potion_health": {"name": "Poção de Vida", "type": "consumable", "slot": "", "rarity": "common", "effect": "Recupera 150 de vida", "level": 1, "vocations": [], "price": 45, "sell": 10, "stack": 100, "desc": "Líquido vermelho de gosto amargo."},
	"potion_mana": {"name": "Poção de Mana", "type": "consumable", "slot": "", "rarity": "common", "effect": "Recupera 80 de mana", "level": 1, "vocations": [], "price": 50, "sell": 12, "stack": 100, "desc": "Brilha em azul mesmo no escuro."},
	"potion_antidote": {"name": "Antídoto", "type": "consumable", "slot": "", "rarity": "common", "effect": "Cura envenenamento", "level": 1, "vocations": [], "price": 30, "sell": 7, "stack": 100, "desc": "Feito com ervas do pântano."},
	"scroll_xp": {"name": "Pergaminho da Sabedoria", "type": "consumable", "slot": "", "rarity": "rare", "effect": "+25% de experiência na próxima caçada", "level": 1, "vocations": [], "price": 150, "sell": 35, "stack": 20, "desc": "Palavras antigas que aguçam a mente."},
	"rope": {"name": "Corda", "type": "tool", "slot": "", "rarity": "common", "effect": "Sobe por buracos", "level": 1, "vocations": [], "price": 50, "sell": 8, "stack": 1, "desc": "Útil para escapar de armadilhas."},
	"torch": {"name": "Tocha", "type": "tool", "slot": "", "rarity": "common", "effect": "Ilumina por 60s", "level": 1, "vocations": [], "price": 4, "sell": 1, "stack": 20, "desc": "Ilumina áreas escuras."},
}

const SHOP_STOCK := [
	"potion_health", "potion_mana", "potion_antidote", "scroll_xp", "rope", "torch",
	"sword_short", "sword_steel", "axe", "mace", "bow", "staff_wood", "staff_arcane",
	"shield_wood", "shield_iron", "helmet_leather", "hood_mage", "helmet_steel",
	"armor_leather", "robe_mage", "armor_plate", "legs_leather", "legs_plate",
	"boots_leather", "boots_steel", "amulet_ruby", "ring_life",
]


static func has(item_id: String) -> bool:
	return ITEMS.has(item_id)


static func get_item(item_id: String) -> Dictionary:
	return ITEMS.get(item_id, {})


static func icon(item_id: String) -> Texture2D:
	var path := ICON_DIR + item_id + ".png"
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


static func rarity_color(item_id: String) -> Color:
	var rarity := str(get_item(item_id).get("rarity", "common"))
	return RARITIES.get(rarity, RARITIES["common"])["color"]


static func rarity_name(item_id: String) -> String:
	var rarity := str(get_item(item_id).get("rarity", "common"))
	return RARITIES.get(rarity, RARITIES["common"])["name"]


static func type_name(item_id: String) -> String:
	return TYPE_NAMES.get(str(get_item(item_id).get("type", "")), "Item")


static func category(item_id: String) -> String:
	match str(get_item(item_id).get("type", "")):
		"weapon":
			return "weapon"
		"shield", "head", "body", "legs", "boots":
			return "armor"
		"amulet", "ring", "backpack":
			return "accessory"
	return "consumable"


static func is_equipment(item_id: String) -> bool:
	return not str(get_item(item_id).get("slot", "")).is_empty()


static func is_usable(item_id: String) -> bool:
	return str(get_item(item_id).get("type", "")) == "consumable"


static func max_stack(item_id: String) -> int:
	if is_equipment(item_id):
		return 1
	return int(get_item(item_id).get("stack", 1))


static func vocation_text(item_id: String) -> String:
	var vocations: Array = get_item(item_id).get("vocations", [])
	if vocations.is_empty():
		return "Todas"
	var names: PackedStringArray = []
	for v in vocations:
		names.append(VOCATION_NAMES.get(str(v), str(v).capitalize()))
	return ", ".join(names)


## Short line for listings: the stat that matters most for this item.
static func key_stat(item_id: String) -> String:
	var item := get_item(item_id)
	if item.has("attack"):
		return "Ataque %d" % int(item["attack"])
	if item.has("defense"):
		return "Defesa %d" % int(item["defense"])
	if item.has("armor"):
		return "Armadura %d" % int(item["armor"])
	if item.has("bonus"):
		return str(item["bonus"])
	return str(item.get("effect", ""))
