class_name BankWindow
extends ServiceWindow
## Bank window: the banker keeps gold, which earns interest every day.

var _amount: LineEdit
## What is in the field, which the list builds again after each answer.
var _typed := ""


func open_bank() -> void:
	ApiClient.bank.apply({})
	_typed = ""
	_open_service("Bank", "Banco", "Banqueira Odete guarda o seu ouro",
		"O ouro guardado rende todo dia, à meia-noite de Brasília. Você pode sacar quando quiser.")
	var list := _list
	var answer: Dictionary = await ApiClient.bank.refresh()
	if list != _list or not is_instance_valid(list):
		return
	if not answer.ok:
		_say(str(answer.error))
		_show_only(_list, "Não deu para ver o seu ouro guardado. Feche e abra de novo.")
		return
	var earned := int(answer.data.get("interest", 0))
	if earned > 0:
		_say("Seu ouro guardado rendeu %d desde a última visita." % earned)
	_refresh()


func _fill_list() -> void:
	var bank: Dictionary = ApiClient.bank.account
	if bank.is_empty():
		_show_only(_list, LOADING_TEXT)
		return
	var kept := IconCard.for_art("gold", "Guardado: %d" % int(bank.get("bank", 0)))
	kept.name = "BankInfo"
	kept.add_text(interest_text(bank), IconCard.GOOD, 16)
	kept.add_text(_rules_text(bank.get("rules", {})))
	_list.add_child(kept)

	_amount = LineEdit.new()
	_amount.name = "BankAmount"
	_amount.placeholder_text = "Quanto ouro?"
	_amount.max_length = 12
	_amount.text = _typed
	_amount.text_changed.connect(func(text: String) -> void: _typed = text)
	_amount.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	PixelUI.style_line_edit(_amount)
	_list.add_child(_amount)
	_add_buttons("Depositar", "Deposit", ApiClient.bank.deposit, PlayerInventory.gold(), "Você depositou %d de ouro.")
	_add_buttons("Sacar", "Withdraw", ApiClient.bank.withdraw, int(bank.get("bank", 0)), "Você sacou %d de ouro.")


## One button for the amount typed and one for everything there is.
func _add_buttons(text: String, button_name: String, action: Callable, most: int, done: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_list.add_child(row)
	for everything: bool in [false, true]:
		var button := PixelUI.make_button(text + (" tudo" if everything else ""), Vector2(0, 46), not everything)
		button.name = button_name + ("All" if everything else "")
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.disabled = most <= 0
		button.pressed.connect(func() -> void: _move(button, action, most if everything else typed_amount(_amount.text), done))
		row.add_child(button)


func _move(button: Button, action: Callable, amount: int, done: String) -> void:
	if amount <= 0:
		_say("Escreva quanto ouro, só com números.")
		return
	_request(button, action.bind(amount), func(_data: Dictionary) -> String:
		_typed = ""
		return done % amount)


## The number typed; 0 when it isn't one. "1.500" counts as 1500.
static func typed_amount(text: String) -> int:
	var digits := text.replace(".", "").replace(" ", "")
	return digits.to_int() if digits.is_valid_int() and not digits.begins_with("-") else 0


static func interest_text(bank: Dictionary) -> String:
	var next: Dictionary = bank.get("next", {})
	var amount := int(next.get("amount", 0))
	if amount > 0:
		return "À meia-noite rende +%d de ouro" % amount
	var percent := maxf(float((bank.get("rules", {}) as Dictionary).get("dailyPercent", 1)), 0.01)
	return "Guarde %d de ouro ou mais para render" % ceili(100.0 / percent)


static func _rules_text(rules: Dictionary) -> String:
	return "Rende %d%% por dia, até %d de ouro por dia. Sem visitar o banco, conta até %d dias." % [
		int(rules.get("dailyPercent", 0)), int(rules.get("dailyMax", 0)), int(rules.get("maxDays", 0))]
