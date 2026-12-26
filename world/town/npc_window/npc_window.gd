class_name NpcWindow
extends TownWindow
## The talk with a townsperson: portrait, greeting and what they offer.

## The day's gold, until the server says how much it is (GOLD_RULES.daily).
const DAILY_GOLD := 100
const PORTRAIT := "res://entities/npcs/portraits/npc_%s.png"

## The picture of each option, by the name of its button.
const PICTURES := {
	"TradeButton": "trade",
	"PlayerMarketButton": "player_market",
	"GemExchangeButton": "gem",
	"CatalogButton": "catalog",
	"ForgeButton": "forge",
	"RepairButton": "repair",
	"EnchantButton": "enchant",
	"BankButton": "gold",
	"ChestsButton": "chest_gold",
	"RouletteButton": "roulette",
	"QuestsButton": "talk",
	"MissionsButton": "tasks",
	"RankingButton": "ranking",
	"DuelsButton": "duel",
	"LoyaltyButton": "loyalty",
	"BestiaryButton": "bosses",
	"LoreButton": "talk",
	"OutfitsButton": "outfits",
	"PortalButton": "portal",
	"DailyButton": "gold",
}

var _lore_line: Dictionary = {}   # npc id -> last story line told


## `data` is the townsperson's entry of hub_layout.json.
func open_npc(data: Dictionary) -> void:
	var shell: Dictionary = _hub.desk.open_modal(str(data["name"]), "", Vector2(520, 600))
	var body: VBoxContainer = shell["body"]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	body.add_child(row)
	var face := PixelUI.make_icon(load(PORTRAIT % str(data["id"])), 64.0)
	face.custom_minimum_size = Vector2(64, 96)
	row.add_child(face)
	var speech := _speech(str(data["greeting"]))
	speech.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(speech)
	var list := _add_list(body, "NpcOptions")
	for option in _options(data, shell, speech):
		var btn := PixelUI.make_button(option[0], Vector2(0, 46), true)
		btn.name = option[1]
		btn.pressed.connect(option[2])
		ArtIcons.on_button(btn, PICTURES[option[1]])
		if option[1] == "DailyButton":
			_show_daily(btn)
			_reload_daily(btn)
		list.add_child(btn)


func _speech(text: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", FantasySkin.card_style(false))
	card.add_child(PixelUI.make_label(text, 16, PixelUI.LIGHT_TEXT, false))
	return card


## What this townsperson offers, as [text, button name, action].
func _options(data: Dictionary, shell: Dictionary, speech: Control) -> Array:
	match str(data.get("role", "")):
		"shop":
			return _shop_options(str(data.get("merchant", "general")), shell)
		"bank":
			return [
				["Abrir o banco", "BankButton", _close_then(shell, _hub.windows.bank.open_bank)],
				["Baús com chave", "ChestsButton", _close_then(shell, _hub.windows.chests.open_chests)],
				["Roleta da sorte", "RouletteButton", _close_then(shell, _hub.windows.roulette.open_roulette)],
			]
		"quests":
			return [
				["", "DailyButton", _claim_daily.bind(shell)],
				["Missões", "QuestsButton", _close_then(shell, _hub.windows.quests.open_quests)],
				["Tarefas do dia", "MissionsButton", _close_then(shell, _hub.desk.open_missions)],
				["Ver a classificação", "RankingButton", _close_then(shell, _hub.windows.ranking.open_ranking)],
				["Duelos ranqueados", "DuelsButton", _close_then(shell, _hub.windows.duels.open_duels)],
				["Fidelidade", "LoyaltyButton", _close_then(shell, _hub.windows.ranking.open_loyalty)],
			]
		"bestiary":
			return [
				["Bestiário", "BestiaryButton", _close_then(shell, _hub.windows.bestiary.open_bestiary)],
				["Catálogo de itens", "CatalogButton", _close_then(shell, _hub.windows.items.open_catalog)],
			]
		"lore":
			var options := [["Contar mais", "LoreButton", _tell_next_line.bind(data, speech)]]
			if str(data["id"]) == "traveler":
				options.append(["Ver trajes", "OutfitsButton", _close_then(shell, _hub.windows.outfits.open_outfits)])
			return options
		"talk":
			return [["Escolher a fase", "PortalButton", _close_then(shell, _hub.windows.portal.open_portal)]]
	return []


func _shop_options(merchant: String, shell: Dictionary) -> Array:
	var options := [["Ver mercadorias", "TradeButton", _close_then(shell, _hub.desk.open_shop.bind(merchant))]]
	match merchant:
		"general":
			options.append(["Mercado dos jogadores", "PlayerMarketButton", _close_then(shell, _hub.windows.market.open_market)])
			options.append(["Trocar gemas por ouro", "GemExchangeButton", _close_then(shell, _hub.windows.gem_exchange.open_exchange)])
			options.append(["Catálogo de itens", "CatalogButton", _close_then(shell, _hub.windows.items.open_catalog)])
		"smith":
			options.append(["Forjar equipamento", "ForgeButton", _close_then(shell, _hub.windows.forge.open_forge)])
			options.append(["Consertar equipamento", "RepairButton", _close_then(shell, _hub.windows.repair.open_repair)])
		"magic":
			options.append(["Encantamentos", "EnchantButton", _close_then(shell, _hub.windows.enchantments.open_enchantments)])
	return options


## Closes this talk and opens what was picked.
func _close_then(shell: Dictionary, action: Callable) -> Callable:
	return func() -> void:
		shell["close"].call()
		action.call()


## Townspeople with stories say one line at a time, in order, then start over.
func _tell_next_line(data: Dictionary, speech: Control) -> void:
	var lines: Array = data.get("lines", [])
	if lines.is_empty():
		return
	var npc_id := str(data["id"])
	var index := (int(_lore_line.get(npc_id, -1)) + 1) % lines.size()
	_lore_line[npc_id] = index
	var labels := speech.find_children("*", "Label", true, false)
	if not labels.is_empty():
		(labels[0] as Label).text = str(lines[index])


## The day's gold on its button, or that it was already taken.
func _show_daily(button: Button) -> void:
	button.disabled = ApiClient.wallet.daily_gold_taken()
	button.text = "Recompensa de hoje recebida" if button.disabled else "Pegar recompensa do dia (%d ouro)" % DAILY_GOLD


## The day may have turned since the town was opened.
func _reload_daily(button: Button) -> void:
	await ApiClient.wallet.refresh_gold()
	if is_instance_valid(button):
		_show_daily(button)


func _claim_daily(shell: Dictionary) -> void:
	var button: Button = shell["body"].find_child("DailyButton", true, false)
	button.disabled = true
	var answer: Dictionary = await ApiClient.wallet.claim_daily_gold()
	if answer.ok:
		Toasts.say(_hub, "Você recebeu %d de ouro. Volte amanhã!" % int(answer.data.get("gained", 0)), PixelUI.GREEN)
	else:
		Toasts.say(_hub, str(answer.error), PixelUI.ERROR_TEXT)
	if is_instance_valid(button):
		_show_daily(button)
