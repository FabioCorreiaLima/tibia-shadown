class_name VipWindow
extends ServiceWindow
## The VIP of the account: what it gives, until when, and its plans paid with gems.


func open_vip() -> void:
	_open_service("Vip", "VIP", "Vale para todos os personagens da conta",
		"O VIP dá mais tempo e conforto. Ele não deixa ninguém mais forte na luta.", "gem")
	_load(ApiClient.vip.refresh, not ApiClient.vip.status.is_empty())


func _fill_list() -> void:
	var status := ApiClient.vip.status
	if status.is_empty():
		return
	_list.add_child(_benefits_card(status["benefits"]))
	for plan: Dictionary in status["plans"]:
		_list.add_child(_plan_card(plan))
	var shop := PixelUI.make_button("Comprar gemas", Vector2(0, 46), true)
	shop.name = "VipGemShop"
	shop.pressed.connect(_hub.windows.gem_shop.open_shop)
	_list.add_child(shop)
	var exchange := PixelUI.make_button("Trocar ouro por gemas", Vector2(0, 46), true)
	exchange.name = "VipExchange"
	exchange.pressed.connect(_hub.windows.gem_exchange.open_exchange)
	_list.add_child(exchange)
	_list.add_child(PixelUI.make_label("Gemas também vêm das tarefas do dia, da invasão e da roleta.", 13, PixelUI.MUTED_TEXT, true))


func _benefits_card(benefits: Dictionary) -> IconCard:
	var active := ApiClient.vip.is_active()
	var card := IconCard.for_art("gem", "VIP até %s" % ApiClient.vip.until_text() if active else "O que o VIP dá",
		IconCard.GOOD if active else PixelUI.GOLD)
	card.name = "VipBenefits"
	var stamina: Dictionary = benefits["stamina"]
	for line: String in [
		"Até %d de stamina, e um ponto a cada %d minutos" % [int(stamina["max"]), int(stamina["secondsPerPoint"]) / 60],
		"+%d%% de experiência nas fases" % int(benefits["experiencePercent"]),
		"%d ofertas ao mesmo tempo no mercado" % int(benefits["marketListings"]),
	]:
		card.add_text(line, PixelUI.LIGHT_TEXT)
	return card


func _plan_card(plan: Dictionary) -> IconCard:
	var price := int(plan["gems"])
	var card := IconCard.for_art("gem", str(plan["title"]))
	card.name = "VipPlan_%s" % plan["key"]
	card.add_text("%d dias. Eles se somam aos que você já tem." % int(plan["days"]))
	card.add_price("gem", price, ApiClient.wallet.gems)
	var button := PixelUI.make_button("Renovar" if ApiClient.vip.is_active() else "Ativar", Vector2.ZERO, true)
	button.name = "VipBuy_%s" % plan["key"]
	button.disabled = ApiClient.wallet.gems < price
	button.pressed.connect(_ask.bind(plan, button))
	card.add_action(button)
	return card


## A month of gems is a lot to spend on a slip of the finger.
func _ask(plan: Dictionary, button: Button) -> void:
	ConfirmDialog.ask(_hub, str(plan["title"]), "Gastar %d gemas em %d dias de VIP?" % [int(plan["gems"]), int(plan["days"])], "Ativar",
		_request.bind(button, ApiClient.vip.buy.bind(str(plan["key"])), func(_data: Dictionary) -> String:
			return "Pronto: VIP até %s." % ApiClient.vip.until_text()))
