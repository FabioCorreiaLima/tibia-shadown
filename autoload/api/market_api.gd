class_name MarketApi
extends RefCounted
## Player market calls. The bag changes only after the server confirms.
## ApiClient keeps the public names and forwards to this file.

var _api: Node


func _init(api: Node) -> void:
	_api = api


## Offers on sale by everyone, newest first; `type` and `vocation` as in ItemFilter.
func market_offers(search: String = "", type: String = "", vocation: String = "") -> Dictionary:
	var path := "/market?pageSize=40"
	var wanted := {"search": search.strip_edges(), "type": type, "vocation": vocation}
	for key: String in wanted:
		if not str(wanted[key]).is_empty():
			path += "&%s=%s" % [key, str(wanted[key]).uri_encode()]
	var result: Dictionary = await _api.request("GET", path, null, false)
	if result.ok and result.data is Dictionary and result.data.get("rules") is Dictionary:
		_api.market_rules = (result.data["rules"] as Dictionary).duplicate()
	return result


## The active character's own offers, including the ones that are no longer on sale.
func my_market() -> Dictionary:
	var result: Dictionary = await _api.player_request("GET", "/market")
	if result.ok and result.data is Dictionary and result.data.get("rules") is Dictionary:
		_api.market_rules = (result.data["rules"] as Dictionary).duplicate()
	return result


## Puts an offer on the market, priced in "gold" or "gems" as the seller picks.
func market_sell(item_key: String, quantity: int, price: int, currency: String = "gold", index: int = -1) -> Dictionary:
	var body := {"item": item_key, "quantity": quantity, "price": price, "currency": currency if currency in ["gold", "gems"] else "gold"}
	if index >= 0:
		body["index"] = index
	await _api.items_idle()
	var result: Dictionary = await _api.player_request("POST", "/market", body)
	if result.ok and result.data is Dictionary:
		_api.apply_items(result.data.get("items"))
	return result


func market_buy(listing_id: int) -> Dictionary:
	await _api.items_idle()
	var result: Dictionary = await _api.player_request("POST", "/market/%d/buy" % listing_id)
	if result.ok and result.data is Dictionary:
		_api.apply_items(result.data.get("items"))
		if result.data.has("gold"):
			_api.set_gold(int(result.data.gold))
		if result.data.has("gems"):
			_api.set_gems(int(result.data.gems))
	return result


func market_cancel(listing_id: int) -> Dictionary:
	await _api.items_idle()
	var result: Dictionary = await _api.player_request("POST", "/market/%d/cancel" % listing_id)
	if result.ok and result.data is Dictionary:
		_api.apply_items(result.data.get("items"))
	return result


## What the seller receives for an offer at this price.
func market_payout(price: int) -> int:
	var fee := maxi(1, int(ceil(float(price) * float(_api.market_rules.get("feePercent", 5)) / 100.0)))
	return maxi(price - fee, 0)
