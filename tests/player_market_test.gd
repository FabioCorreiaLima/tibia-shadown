extends SceneTree
## The player market lists the bag for sale, shows what the seller receives and
## takes items out of the bag across stacks.

const TOWN := "res://world/town/hub_world.tscn"

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures.append(label)
		print("FAIL: " + label)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## Offers of the same item share a tile; touching it shows them, the cheapest first.
func _check_offers(town: Node) -> void:
	var market: RefCounted = town.windows.market
	market.show_view("buy")
	await _frames(40)
	market._list_offers([
		{"id": 1, "itemKey": "faca", "quantity": 1, "price": 90, "currency": "gold", "sellerId": 900, "sellerName": "Ana"},
		{"id": 2, "itemKey": "faca", "quantity": 1, "price": 40, "currency": "gold", "sellerId": 901, "sellerName": "Bia"},
		{"id": 3, "itemKey": "potion_health", "quantity": 5, "price": 3, "currency": "gems", "sellerId": 901, "sellerName": "Bia"},
	])
	_check(town.find_children("MarketItem_*", "", true, false).size() == 2, "two items on sale, not three")
	town.find_child("MarketItem_faca", true, false).tapped.emit()
	var buttons := town.find_children("MarketBuy_*", "", true, false).map(func(b: Node) -> String: return str(b.name))
	_check(buttons == ["MarketBuy_2", "MarketBuy_1"], "both offers, the cheapest first: %s" % [buttons])


func _run() -> void:
	await process_frame
	var inventory: Node = root.get_node("/root/PlayerInventory")
	var api: Node = root.get_node("/root/ApiClient")
	var saved_bag: Array = inventory.bag.duplicate(true)
	# The market opens with the level.
	root.get_node("SaveManager").set_class_stat(inventory.vocation_id(), "level", api.unlocks.level_for("market"))
	inventory.bag = [{"id": "potion_health", "qty": 3}, {"id": "potion_health", "qty": 2}]
	_check(inventory.count_of("potion_health") == 5, "counts an item over more than one stack")

	_check(api.market.payout(20) == 19, "the seller gets the price minus 5%")
	_check(api.market.payout(2) == 1, "the fee is at least one gem")

	var err := change_scene_to_file(TOWN)
	_check(err == OK, "town opens")
	await _frames(6)
	var town := current_scene
	inventory.bag = [{"id": "potion_health", "qty": 1}]
	town.windows.market.open_market("sell")
	await _frames(3)
	var sell: TapCard = town.find_child("MarketSellItem_potion_health", true, false)
	_check(sell != null, "each bag item can be put on sale")
	_check(town.find_child("MarketTab_buy", true, false) != null and town.find_child("MarketTab_mine", true, false) != null, "buy and my offers tabs")
	if sell != null:
		sell.tapped.emit()
		await _frames(3)
		var info: Button = town.find_child("Info_potion_health", true, false)
		info.pressed.emit()
		_check(town.find_child("ItemInfo", true, false) != null, "touching the picture opens the item")
		info.pressed.emit()
		_check(town.find_child("ItemInfo", true, false) == null, "touching it again closes it")
		_check(town.find_child("MarketPrice", true, false) != null, "the sale asks for a price")
		var payout: Label = town.find_child("MarketPayout", true, false)
		_check(payout != null and payout.text.contains("9 ouro"), "it shows what the seller receives")
	var texts: GDScript = load("res://world/town/market_window/market_text.gd")
	_check(texts.offer({"itemKey": "potion_health", "quantity": 2, "price": 15, "currency": "gems"}).ends_with("x2 por 15 gemas"), "an offer reads with its quantity and price")
	_check(ErrorText.of("LISTING_GONE") == "Essa oferta já saiu do mercado.", "error text in Portuguese")
	inventory.bag = [{"id": "espada_basica", "qty": 1}, {"id": "espada_basica", "qty": 1, "quality": {"rarity": "epic", "attack": 3, "defense": 1}}]
	var pieces: Array = town.windows.market._pieces_for_sale()
	_check(pieces.map(func(p: Dictionary) -> int: return p["index"]) == [0, 1], "two swords are two offers, each with its place in the bag")
	await _check_offers(town)
	inventory.bag = saved_bag
	if _failures.is_empty():
		print("PLAYER_MARKET_TEST_PASSED")
		quit(0)
	else:
		quit(1)
