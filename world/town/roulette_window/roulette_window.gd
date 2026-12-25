class_name RouletteWindow
extends ServiceWindow
## The banker's roulette: pay gold, turn the wheel and get the prize where it
## stops. The server draws; the wheel only turns to the answer.

const NAMES := {"gold": "Ouro", "gems": "Gemas", "dust": "Pó de forja", "experience": "Experiência"}
const PICTURES := {"gold": "gold", "gems": "gem", "dust": "dust", "experience": "experience"}

var _picked := "simple"
var _wheel: PrizeWheel
## Where each wheel stopped, so that it is still there when the list is built again.
var _stopped := {}


func open_roulette() -> void:
	_open_service("Roulette", "Roleta da sorte", "Banqueira Odete gira, a sorte decide",
		"Escolha uma roleta e pague em ouro. A chance de cada prêmio está na lista abaixo da roda.")
	_load(ApiClient.roulette.refresh, not ApiClient.roulette.status.is_empty())


func _fill_list() -> void:
	var wheels: Dictionary = ApiClient.roulette.status.get("wheels", {})
	if wheels.is_empty():
		return
	if not wheels.has(_picked):
		_picked = str(wheels.keys()[0])
	var wheel: Dictionary = wheels[_picked]
	var tabs := PixelUI.make_tabs(wheels.keys().map(func(key: String) -> Array: return [key, str(wheels[key]["title"])]),
		_picked, "RouletteWheel", _pick)
	tabs.name = "RouletteTabs"
	tabs.alignment = FlowContainer.ALIGNMENT_CENTER
	_list.add_child(tabs)

	var slices: Array[Dictionary] = []
	for prize: Dictionary in wheel["prizes"]:
		slices.append({"icon": _picture(prize), "text": _amount_text(prize)})
	_wheel = PrizeWheel.new(slices)
	_wheel.stop_at(int(_stopped.get(_picked, 0)))
	_list.add_child(_wheel)
	_add_spin_button(int(wheel["cost"]))
	_list.add_child(_odds_card(wheel["prizes"]))


func _add_spin_button(cost: int) -> void:
	var left := int(ApiClient.roulette.status.get("spinsLeft", 0))
	var button := PixelUI.make_button("Girar por %d de ouro" % cost, Vector2(0, 48), true)
	button.name = "RouletteSpin"
	ArtIcons.on_button(button, "gold")
	button.disabled = _busy or left <= 0 or PlayerInventory.gold() < cost
	button.pressed.connect(_spin)
	_list.add_child(button)
	var note := "Giros de hoje: %d de %d" % [left, int(ApiClient.roulette.status.get("spinsPerDay", 0))]
	_list.add_child(PixelUI.make_label(note if left > 0 else "Você já usou os giros de hoje. Volte depois da meia-noite de Brasília.", 14, PixelUI.MUTED_TEXT, true))


func _odds_card(prizes: Array) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "RouletteOdds"
	card.add_theme_stylebox_override("panel", FantasySkin.card_style())
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 6)
	card.add_child(lines)
	for prize: Dictionary in prizes:
		lines.add_child(_prize_line(prize))
	return card


func _prize_line(prize: Dictionary) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	line.add_child(PixelUI.make_icon(_picture(prize), 30.0))
	var text := PixelUI.make_label(prize_text(prize), 16, PixelUI.LIGHT_TEXT, false)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(text)
	var chance := PixelUI.make_label("%d%%" % int(prize["chance"]), 16, PixelUI.GOLD, false)
	chance.autowrap_mode = TextServer.AUTOWRAP_OFF
	line.add_child(chance)
	return line


func _pick(key: String) -> void:
	if _busy:
		# The wheel is turning: the tab goes back to it.
		PixelUI.mark_tab(_list.get_node("RouletteTabs"), _picked)
		return
	_picked = key
	_result.visible = false
	_refresh()


func _spin() -> void:
	if _busy:
		return
	_busy = true
	_result.visible = false
	(_list.get_node("RouletteSpin") as Button).disabled = true
	var picked := _picked
	var answer: Dictionary = await ApiClient.roulette.spin(picked)
	if answer.ok:
		var slice := int(answer.data.get("slice", 0))
		if is_instance_valid(_wheel):
			_wheel.spin_to(slice)
			# The town's timer: it also ends when the window closes in the middle.
			await _hub.get_tree().create_timer(PrizeWheel.SPIN_SECONDS + 0.2).timeout
		_stopped[picked] = slice
	_busy = false
	if not is_instance_valid(_result):
		return
	_say("Você ganhou: %s!" % prize_text(answer.data.get("prize", {})) if answer.ok else str(answer.error))
	_refresh()


## "Gemas: 3" or "2x Poção de vida".
static func prize_text(prize: Dictionary) -> String:
	var amount := int(prize.get("amount", 0))
	if prize.get("kind") != "item":
		return "%s: %d" % [NAMES.get(prize.get("kind"), "Prêmio"), amount]
	var item_id := str(prize.get("item", ""))
	var item_name := str(ItemDatabase.get_item(item_id).get("name", item_id))
	return item_name if amount == 1 else "%dx %s" % [amount, item_name]


static func _amount_text(prize: Dictionary) -> String:
	var amount := int(prize["amount"])
	return ("%dx" if prize["kind"] == "item" else "+%d") % amount


static func _picture(prize: Dictionary) -> Texture2D:
	if prize["kind"] == "item":
		return ItemDatabase.icon(str(prize["item"]))
	return ArtIcons.texture(PICTURES.get(prize["kind"], "gold"))
