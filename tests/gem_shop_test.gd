extends SceneTree
## Gems paid with Pix: the packs, the code to pay and what is said at the end.
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/gem_shop_test.gd

const PACKS := [{"key": "small", "title": "300 gemas", "gems": 300, "cents": 990}, {"key": "large", "title": "3.500 gemas", "gems": 3500, "cents": 8990}]

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures += 1
		print("FAIL: " + label)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _texts(node: Node) -> String:
	return "\n".join(node.find_children("*", "Label", true, false).map(func(l: Node) -> String: return str(l.get("text"))))


func _order(status: String) -> Dictionary:
	var png := Image.create(8, 8, false, Image.FORMAT_L8).save_png_to_buffer()
	return {"id": 5, "pack": "small", "gems": 300, "cents": 990, "status": status, "code": "pix-code",
		"qrCode": Marshalls.raw_to_base64(png), "expiresAt": Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system()) + 600) + ".000Z"}


func _run() -> void:
	await process_frame
	var api: Node = root.get_node("ApiClient")
	change_scene_to_file("res://world/town/hub_world.tscn")
	await _frames(6)
	var window: RefCounted = current_scene.windows.gem_shop
	api.gem_shop.apply({"open": false, "packs": PACKS, "waiting": null, "gems": 30})
	window.open_shop()
	await _frames(2)
	_check(_texts(window._list).contains("ainda não abriu"), "closed without a payment company")

	api.gem_shop.apply({"open": true, "packs": PACKS, "waiting": null, "gems": 30})
	window._refresh()
	await _frames(2)
	_check(_texts(window._list).contains("R$ 9,90") and _texts(window._list).contains("R$ 89,90"), "the prices")
	_check(window._list.find_child("GemBuy_small", true, false) != null, "a pack can be bought")

	api.gem_shop.apply({"open": true, "packs": PACKS, "waiting": _order("pending"), "gems": 30})
	window._refresh()
	await _frames(2)
	_check(window._list.find_child("PixQr", true, false) != null, "the QR code")
	_check(window._list.find_child("PixCopy", true, false) != null, "the code to copy")
	_check(_texts(window._list).contains("por mais 9:5") or _texts(window._list).contains("por mais 10:00"), "how long it lasts")
	_check(window._list.find_child("GemBuy_small", true, false) == null, "one order at a time")

	api.gem_shop.apply_order({"order": _order("paid"), "gems": 330})
	window.show_order(_order("paid"))
	await _frames(2)
	_check(api.wallet.gems == 330, "the gems arrive")
	_check(str(window._result.text).contains("+300 gemas"), "and it is said")
	_check(window._list.find_child("GemBuy_small", true, false) != null, "back to the packs")

	api.vip.apply({"active": false, "until": null, "plans": [], "benefits": {"stamina": {"max": 60, "secondsPerPoint": 300}, "experiencePercent": 10, "marketListings": 20}})
	current_scene.windows.vip.open_vip()
	await _frames(2)
	_check(current_scene.windows.vip._list.find_child("VipGemShop", true, false) != null, "the VIP leads to the shop")
	if _failures == 0:
		print("GEM_SHOP_TEST_PASSED")
	quit(mini(_failures, 1))
