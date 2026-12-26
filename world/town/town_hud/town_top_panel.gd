class_name TownTopPanel
extends PanelContainer
## The town's top panel: the character with gold, gems and stamina and, below,
## the notices of the day.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
## Connection, creature and boss of the day, and two for the event going on.
const NOTICE_LINES := 5

var _player: Label
var _status: Label
var _gold: Label
var _gems: Label
var _creature: Label
var _boss: Label
var _event: Label
var _portrait: PanelContainer
var _vocation: Label
var _experience: ExperienceBar
var _gems_pill: Control


func _init() -> void:
	name = "TopPanel"
	add_theme_stylebox_override("panel", FantasySkin.card_style(false))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	add_child(column)
	column.add_child(_build_character_row())

	# The room is kept from the start: the notices arrive later, and the buttons
	# below must not move away from a finger that is coming down.
	var notices := VBoxContainer.new()
	notices.name = "Notices"
	notices.add_theme_constant_override("separation", 2)
	column.add_child(notices)
	_status = _info_label("NetStatusLabel", PixelUI.MUTED_TEXT)
	notices.add_child(_status)
	_creature = _info_label("DailyCreatureLabel", Color("#F4C95D"))
	notices.add_child(_creature)
	_boss = _info_label("DailyBossLabel", Color("#FF9F7A"))
	_boss.visible = false
	notices.add_child(_boss)
	_event = _info_label("EventBanner", Color("#C9A2FF"))
	_event.visible = false
	notices.add_child(_event)
	notices.custom_minimum_size.y = NOTICE_LINES * (_status.get_line_height() + 2)


## Retrato, nome, vocação, nível e experiência, com ouro e gemas à direita.
func _build_character_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_portrait = PixelUI.make_portrait(null, 64.0)
	row.add_child(_portrait)

	var who := VBoxContainer.new()
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	who.add_theme_constant_override("separation", 1)
	row.add_child(who)
	_player = PixelUI.make_label("", 18, PixelUI.LIGHT_TEXT, false)
	_player.name = "PlayerLabel"
	_player.autowrap_mode = TextServer.AUTOWRAP_OFF
	_player.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_player.clip_text = true
	who.add_child(_player)
	_vocation = _info_label("VocationLabel", PixelUI.MUTED_TEXT)
	who.add_child(_vocation)
	_experience = ExperienceBar.new(12.0)
	_experience.show_percentage = false
	who.add_child(_experience)

	var purse := VBoxContainer.new()
	purse.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	purse.add_theme_constant_override("separation", 4)
	row.add_child(purse)
	_gold = PixelUI.make_label("", 16, PixelUI.GOLD, false)
	_gold.name = "GoldLabel"
	purse.add_child(PixelUI.make_pill("gold", _gold))
	_gems = PixelUI.make_label("", 16, Color("#9FE3FF"), false)
	_gems.name = "GemsLabel"
	_gems_pill = PixelUI.make_pill("gem", _gems)
	purse.add_child(_gems_pill)
	purse.add_child(StaminaPill.new())
	on_gems_changed(-1)
	return row


func _info_label(label_name: String, color: Color) -> Label:
	var label := PixelUI.make_label("", 13, color, false)
	label.name = label_name
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func set_player_info(player_name: String, vocation_id: String, level: int) -> void:
	var vocation := str(ItemDatabase.VOCATION_NAMES.get(vocation_id, vocation_id))
	_player.text = player_name
	_vocation.text = "%s  •  Nível %d" % [vocation, level]
	_experience.show_level(vocation_id, level)
	show_portrait(vocation_id)


## The character in the outfit it wears.
func show_portrait(vocation_id: String) -> void:
	Outfits.paint_portrait(_portrait, vocation_id, ApiClient.outfits.catalog, ApiClient.outfits.worn)


func set_gold(gold: int) -> void:
	_gold.text = str(gold)


func show_net_status(text: String) -> void:
	if NetworkManager.is_online():
		_status.text = "Online  ·  %d na cidade" % NetworkManager.room.count()
	else:
		_status.text = text


func on_gems_changed(gems: int) -> void:
	_gems.text = str(maxi(gems, 0))
	# Below zero the server hasn't told the balance yet.
	_gems_pill.visible = gems >= 0


func on_daily_creature(creature: Dictionary) -> void:
	_creature.visible = not creature.is_empty()
	_creature.text = "Criatura do dia: %s, experiência x%s" % [
		str(creature.get("name", "")), _multiplier_text(float(creature.get("experienceMultiplier", 1.0)))
	] if not creature.is_empty() else ""


func on_timed_events(events: Dictionary) -> void:
	var text := DailyContentApi.event_text(events)
	_event.text = text
	_event.visible = not text.is_empty()


func on_daily_boss(boss: Dictionary) -> void:
	var stage: Variant = boss.get("stage")
	_boss.visible = stage is Dictionary
	if not stage is Dictionary:
		_boss.text = ""
		return
	var title := str((stage as Dictionary).get("title", ""))
	if bool(boss.get("claimed", false)):
		_boss.text = "Chefe do dia: %s (bônus recebido)" % title
	else:
		_boss.text = "Chefe do dia: %s, +%d de ouro" % [title, int(boss.get("bonusGold", 0))]


func _multiplier_text(value: float) -> String:
	return str(int(value)) if is_equal_approx(value, roundf(value)) else "%.1f" % value
