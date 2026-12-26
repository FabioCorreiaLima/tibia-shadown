class_name GemShopApi
extends ApiPart
## Gems paid with Pix. The server makes the charge and gives the gems when the
## payment company says it was paid; the game only shows the code and asks.

## From the server: [{key, title, gems, cents}]; empty until known.
var packs: Array = []
## False while the server has no payment company set up.
var is_open := false
## The order waiting to be paid: {id, gems, cents, status, code, qrCode, expiresAt}; empty without one.
var order: Dictionary = {}


func forget() -> void:
	packs = []
	is_open = false
	order = {}


func refresh() -> Dictionary:
	var result: Dictionary = await _api.player_request("GET", "/gem-shop")
	if answered(result):
		apply(result.data)
	return result


## Stores the server's answer; public so tests can feed it.
func apply(data: Dictionary) -> void:
	packs = data.get("packs", [])
	is_open = data.get("open") == true
	order = data["waiting"] if data.get("waiting") is Dictionary else {}
	_api.take_balance(data)


func buy(pack: String) -> Dictionary:
	var result: Dictionary = await _api.player_request("POST", "/gem-shop", {"pack": pack})
	if answered(result):
		order = result.data["order"]
	return result


## Asks how the order is. The status goes in the answer; an order that no
## longer waits is forgotten.
func check() -> Dictionary:
	var result: Dictionary = await _api.player_request("GET", "/gem-shop/%d" % int(order.get("id", 0)))
	if answered(result):
		apply_order(result.data)
	return result


func apply_order(data: Dictionary) -> void:
	order = data["order"] if str(data["order"]["status"]) == "pending" else {}
	_api.take_balance(data)


## How many seconds the order can still be paid.
func seconds_left() -> int:
	var until := str(order.get("expiresAt", "")).get_slice(".", 0)
	return 0 if until.is_empty() else maxi(int(Time.get_unix_time_from_datetime_string(until) - Time.get_unix_time_from_system()), 0)


## 2990 -> "R$ 29,90".
static func price_text(cents: int) -> String:
	return "R$ %d,%02d" % [cents / 100, cents % 100]
