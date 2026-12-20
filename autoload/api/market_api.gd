class_name MarketApi
extends RefCounted
## Player market calls. The bag changes only after the server confirms.
## ApiClient keeps the public names and forwards to this file.

var _api: Node


func _init(api: Node) -> void:
	_api = api


## Offers on sale by everyone, newest first.
func market_offers(search: String = "") -> MarketOffersResponse:
	var path := "/market?pageSize=40"
	if not search.strip_edges().is_empty():
		path += "&search=%s" % search.strip_edges().uri_encode()
	var result: Dictionary = await _api.request("GET", path, null, false)
	if result.ok and result.data is Dictionary and result.data.get("rules") is Dictionary:
		_api.market_rules = (result.data["rules"] as Dictionary).duplicate()
		return MarketOffersResponse.from_dict(result.data)
	return MarketOffersResponse.new()


## The active character's own offers, including the ones that are no longer on sale.
func my_market() -> MarketOffersResponse:
	if not _api.has_active_player():
		_api._fail(0, "Offline")
		return MarketOffersResponse.new()
	var result: Dictionary = await _api.request("GET", "/players/%d/market" % int(_api.active_player.id))
	if result.ok and result.data is Dictionary and result.data.get("rules") is Dictionary:
		_api.market_rules = (result.data["rules"] as Dictionary).duplicate()
		return MarketOffersResponse.from_dict(result.data)
	return MarketOffersResponse.new()


## Puts an offer on the market, priced in "gold" or "gems" as the seller picks.
func market_sell(item_key: String, quantity: int, price: int, currency: String = "gold") -> Dictionary:
	if not _api.has_active_player():
		return _api._fail(0, "Offline")
	var body := {"item": item_key, "quantity": quantity, "price": price, "currency": currency if currency in ["gold", "gems"] else "gold"}
	await _api._items_idle()
	var result: Dictionary = await _api.request("POST", "/players/%d/market" % int(_api.active_player.id), body)
	if result.ok and result.data is Dictionary:
		_api.apply_items(result.data.get("items"))
	return result


func market_buy(listing_id: int) -> Dictionary:
	if not _api.has_active_player():
		return _api._fail(0, "Offline")
	await _api._items_idle()
	var result: Dictionary = await _api.request("POST", "/players/%d/market/%d/buy" % [int(_api.active_player.id), listing_id])
	if result.ok and result.data is Dictionary:
		_api.apply_items(result.data.get("items"))
		if result.data.has("gold"):
			_api._set_gold(int(result.data.gold))
		if result.data.has("gems"):
			_api._set_gems(int(result.data.gems))
	return result


func market_cancel(listing_id: int) -> Dictionary:
	if not _api.has_active_player():
		return _api._fail(0, "Offline")
	await _api._items_idle()
	var result: Dictionary = await _api.request("POST", "/players/%d/market/%d/cancel" % [int(_api.active_player.id), listing_id])
	if result.ok and result.data is Dictionary:
		_api.apply_items(result.data.get("items"))
	return result


## What the seller receives for an offer at this price.
func market_payout(price: int) -> int:
	var fee := maxi(1, int(ceil(float(price) * float(_api.market_rules.get("feePercent", 5)) / 100.0)))
	return maxi(price - fee, 0)
