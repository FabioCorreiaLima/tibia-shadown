class_name NpcWindow
extends TownWindow
## The talk with a townsperson: portrait, greeting and what they offer.

const PORTRAIT := "res://entities/npcs/portraits/npc_%s.png"

var _lore_line: Dictionary = {}   # npc id -> last story line told


## `data` is the townsperson's entry of hub_layout.json.
func open_npc(data: Dictionary) -> void:
	var shell: Dictionary = _hub.open_modal(str(data["name"]), "", Vector2(520, 420))
	var body: VBoxContainer = shell["body"]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	body.add_child(row)
	var face := TextureRect.new()
	face.texture = load(PORTRAIT % str(data["id"]))
	face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.custom_minimum_size = Vector2(64, 96)
	row.add_child(face)
	var speech := WorldUI.card(str(data["greeting"]), PixelUI.LIGHT_TEXT, 16)
	speech.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(speech)
	for option in _options(data, shell, speech):
		var btn := PixelUI.make_button(option[0], Vector2(0, 46), true)
		btn.name = option[1]
		btn.pressed.connect(option[2])
		if option[1] == "DailyButton":
			PixelUI.add_price_icon(btn, "gold")
		body.add_child(btn)


## What this townsperson offers, as [text, button name, action].
func _options(data: Dictionary, shell: Dictionary, speech: Control) -> Array:
	match str(data.get("role", "")):
		"shop":
			return _shop_options(str(data.get("merchant", "general")), shell)
		"bank":
			return [["Abrir o banco", "BankButton", _close_then(shell, _hub.windows.bank.open_bank)]]
		"quests":
			return [
				["Pegar recompensa do dia (%d ouro)" % PlayerInventory.DAILY_REWARD, "DailyButton", _claim_daily.bind(shell)],
				["Tarefas do dia", "MissionsButton", _close_then(shell, _hub.open_missions)],
				["Ver a classificação", "RankingButton", _close_then(shell, _hub.windows.ranking.open_ranking)],
				["Duelos ranqueados", "DuelsButton", _close_then(shell, _hub.windows.duels.open_duels)],
				["Fidelidade", "LoyaltyButton", _close_then(shell, _hub.windows.ranking.open_loyalty)],
			]
		"bestiary":
			return [["Ver os chefões", "BestiaryButton", _close_then(shell, _hub.windows.bestiary.open_bestiary)]]
		"lore":
			var options := [["Contar mais", "LoreButton", _tell_next_line.bind(data, speech)]]
			if str(data["id"]) == "traveler":
				options.append(["Ver trajes", "OutfitsButton", _close_then(shell, _hub.windows.outfits.open_outfits)])
			return options
		"talk":
			return [["Abrir o portal", "PortalButton", _close_then(shell, _hub.windows.portal.open_portal)]]
	return []


func _shop_options(merchant: String, shell: Dictionary) -> Array:
	var options := [["Ver mercadorias", "TradeButton", _close_then(shell, _hub.open_shop.bind(merchant))]]
	match merchant:
		"general":
			options.append(["Mercado dos jogadores", "PlayerMarketButton", _close_then(shell, _hub.windows.market.open_market)])
		"smith":
			options.append(["Forjar equipamento", "ForgeButton", _close_then(shell, _hub.windows.forge.open_forge)])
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


func _claim_daily(shell: Dictionary) -> void:
	var gained: int = await PlayerInventory.claim_daily()
	if not is_instance_valid(shell["layer"]):
		return
	if gained > 0:
		PixelUI.show_toast(shell["layer"], "Você recebeu %d de ouro. Volte amanhã!" % gained, PixelUI.GREEN)
	else:
		PixelUI.show_toast(shell["layer"], "Você já pegou a recompensa de hoje.", PixelUI.MUTED_TEXT)
