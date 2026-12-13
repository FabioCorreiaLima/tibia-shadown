extends Node
## Estado global do jogo (autoload "GameState"): contas, inventário, energia,
## caça, mercado e guildas. Tudo é salvo em user://save.json.
## Como é local, mercado e guildas são compartilhados só entre contas
## criadas neste mesmo aparelho.

const SAVE_PATH := "user://save.json"

const ENERGY_MAX := 55
const ENERGY_REGEN_SEC := 300.0  # 1 de energia a cada 5 minutos
const HUNT_COST := 5
const HUNT_HOURS := 6
const HUNT_REWARD_GOLD := 2000

const ITEMS := {
	"pot_hp": {"name": "Poção de Vida", "price": 500},
	"pot_mp": {"name": "Poção de Mana", "price": 600},
	"gem": {"name": "Gema Pequena", "price": 100},
	"helmet": {"name": "Elmo de Ferro", "price": 2500},
	"sword": {"name": "Espada Longa", "price": 4000},
	"ring": {"name": "Anel de Poder", "price": 9000},
}

## user -> {"salt": String, "hash": String, "data": {...}}
var accounts: Dictionary = {}
## nome -> {"leader": String, "members": Array}
var guilds: Dictionary = {}
## [{"seller": String, "item": String, "price": int}]
var listings: Array = []
var current_user := ""
var _save_blocked := false


func _ready() -> void:
	_load()


func current() -> Dictionary:
	if current_user == "":
		return {}
	return accounts[current_user]["data"]


func _now() -> float:
	return Time.get_unix_time_from_system()


# ---------------------------------------------------------------- conta
func register(user: String, pw: String) -> String:
	user = user.strip_edges()
	if user.length() < 3:
		return "Usuário precisa ter 3 ou mais caracteres."
	if pw.length() < 4:
		return "Senha precisa ter 4 ou mais caracteres."
	if accounts.has(user):
		return "Esse usuário já existe."
	var salt := "%d%d" % [randi(), Time.get_ticks_usec()]
	accounts[user] = {"salt": salt, "hash": _hash(pw, salt), "data": _new_data()}
	_save()
	return ""


func login(user: String, pw: String) -> String:
	user = user.strip_edges()
	if not accounts.has(user):
		return "Usuário não encontrado."
	var acc: Dictionary = accounts[user]
	if acc["hash"] != _hash(pw, acc.get("salt", "")):
		return "Senha incorreta."
	current_user = user
	return ""


func logout() -> void:
	current_user = ""


func _hash(pw: String, salt: String) -> String:
	return (salt + pw).sha256_text()


func _new_data() -> Dictionary:
	return {
		"gold": 1000, "gems": 10, "energy": ENERGY_MAX,
		"energy_ts": _now(), "hunt_end": 0.0,
		"inventory": {}, "guild": "",
	}


# ---------------------------------------------------------------- energia e caça
## Aplica a regeneração pelo tempo passado e devolve a energia atual.
func energy_now() -> int:
	var d := current()
	if d.is_empty():
		return 0
	var now := _now()
	if not d.has("energy_ts"):
		d["energy_ts"] = now
	var e := int(d["energy"])
	if e >= ENERGY_MAX:
		d["energy_ts"] = now
		return e
	var ts := float(d["energy_ts"])
	var gained := int(floor((now - ts) / ENERGY_REGEN_SEC))
	if gained > 0:
		e = mini(ENERGY_MAX, e + gained)
		d["energy"] = e
		d["energy_ts"] = now if e >= ENERGY_MAX else ts + gained * ENERGY_REGEN_SEC
		_save()
	return e


## Segundos até a próxima unidade de energia (0 se estiver cheia).
func energy_next_in() -> int:
	var d := current()
	if d.is_empty() or int(d["energy"]) >= ENERGY_MAX:
		return 0
	var elapsed := _now() - float(d.get("energy_ts", _now()))
	return int(ENERGY_REGEN_SEC - fmod(elapsed, ENERGY_REGEN_SEC))


func spend_energy(n: int) -> String:
	var e := energy_now()
	if e < n:
		return "Energia insuficiente."
	var d := current()
	if e >= ENERGY_MAX:
		d["energy_ts"] = _now()
	d["energy"] = e - n
	_save()
	return ""


func hunt_remaining() -> int:
	var d := current()
	if d.is_empty():
		return 0
	return maxi(0, int(float(d.get("hunt_end", 0.0)) - _now()))


func start_hunt() -> String:
	if current().is_empty():
		return "Faça login primeiro."
	if hunt_remaining() > 0:
		return "Você já está caçando."
	var err := spend_energy(HUNT_COST)
	if err != "":
		return err
	current()["hunt_end"] = _now() + HUNT_HOURS * 3600.0
	_save()
	return ""


## Entrega a recompensa quando a caça termina. Devolve o aviso ou "".
func collect_hunt() -> String:
	var d := current()
	if d.is_empty() or float(d.get("hunt_end", 0.0)) <= 0.0:
		return ""
	if hunt_remaining() > 0:
		return ""
	d["hunt_end"] = 0.0
	d["gold"] = int(d["gold"]) + HUNT_REWARD_GOLD
	_save()
	return "Caça concluída! +%s de ouro." % UI.fmt_num(HUNT_REWARD_GOLD)


# ---------------------------------------------------------------- inventário
func add_item(id: String, n := 1) -> void:
	var inv: Dictionary = current()["inventory"]
	inv[id] = inv.get(id, 0) + n
	_save()


func remove_item(id: String, n := 1) -> bool:
	var inv: Dictionary = current()["inventory"]
	if inv.get(id, 0) < n:
		return false
	inv[id] -= n
	if inv[id] <= 0:
		inv.erase(id)
	_save()
	return true


# ---------------------------------------------------------------- mercado
func buy_item(id: String) -> String:
	var price: int = ITEMS[id]["price"]
	var d := current()
	if int(d["gold"]) < price:
		return "Ouro insuficiente."
	d["gold"] = int(d["gold"]) - price
	add_item(id)
	return ""


func sell_item(id: String) -> String:
	if not remove_item(id):
		return "Você não tem esse item."
	current()["gold"] = int(current()["gold"]) + int(ITEMS[id]["price"]) / 2
	_save()
	return ""


func list_item(id: String, price: int) -> String:
	if price <= 0:
		return "Preço inválido."
	if not remove_item(id):
		return "Você não tem esse item."
	listings.append({"seller": current_user, "item": id, "price": price})
	_save()
	return ""


func cancel_listing(index: int) -> String:
	var l: Dictionary = listings[index]
	if l["seller"] != current_user:
		return "Esse anúncio não é seu."
	listings.remove_at(index)
	add_item(l["item"])
	return ""


func buy_listing(index: int) -> String:
	var l: Dictionary = listings[index]
	if l["seller"] == current_user:
		return "Você não pode comprar o próprio anúncio."
	var d := current()
	if int(d["gold"]) < int(l["price"]):
		return "Ouro insuficiente."
	d["gold"] = int(d["gold"]) - int(l["price"])
	if accounts.has(l["seller"]):
		var sd: Dictionary = accounts[l["seller"]]["data"]
		sd["gold"] = int(sd["gold"]) + int(l["price"])
	listings.remove_at(index)
	add_item(l["item"])
	return ""


# ---------------------------------------------------------------- guilda
func create_guild(gname: String) -> String:
	gname = gname.strip_edges()
	if gname.length() < 3:
		return "Nome da guilda precisa ter 3 ou mais caracteres."
	if current()["guild"] != "":
		return "Você já está em uma guilda."
	if guilds.has(gname):
		return "Já existe uma guilda com esse nome."
	guilds[gname] = {"leader": current_user, "members": [current_user]}
	current()["guild"] = gname
	_save()
	return ""


func join_guild(gname: String) -> String:
	if current()["guild"] != "":
		return "Você já está em uma guilda."
	if not guilds.has(gname):
		return "Guilda não encontrada."
	guilds[gname]["members"].append(current_user)
	current()["guild"] = gname
	_save()
	return ""


func leave_guild() -> String:
	var gname: String = current()["guild"]
	if gname == "":
		return "Você não está em uma guilda."
	var g: Dictionary = guilds[gname]
	g["members"].erase(current_user)
	if g["members"].is_empty():
		guilds.erase(gname)
	elif g["leader"] == current_user:
		g["leader"] = g["members"][0]
	current()["guild"] = ""
	_save()
	return ""


# ---------------------------------------------------------------- persistência
## Escrita atômica: grava num arquivo temporário e troca pelo oficial,
## para não corromper o save se o app fechar no meio da gravação.
func _save() -> void:
	if _save_blocked:
		push_error("Salvamento bloqueado: o save.json estava corrompido e foi preservado.")
		return
	var tmp := SAVE_PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("Não foi possível gravar o save.")
		return
	f.store_string(JSON.stringify({"accounts": accounts, "guilds": guilds, "listings": listings}))
	f.close()
	DirAccess.rename_absolute(tmp, SAVE_PATH)


## Se o save estiver ilegível, NÃO sobrescreve: copia o arquivo para um backup
## e bloqueia as gravações desta sessão. Assim nenhum progresso é apagado silenciosamente.
func _load() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not (parsed is Dictionary):
		DirAccess.copy_absolute(SAVE_PATH, SAVE_PATH + ".corrompido.bak")
		_save_blocked = true
		push_error("save.json ilegível. Backup salvo em save.json.corrompido.bak.")
		return
	accounts = parsed.get("accounts", {})
	guilds = parsed.get("guilds", {})
	listings = parsed.get("listings", [])
