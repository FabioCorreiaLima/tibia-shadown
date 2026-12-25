class_name MarketApi
extends ApiPart
## Player market calls. The bag changes only after the server confirms.

## Replaced by what the server sends.
var rules := {"maxListings": 10, "minPrice": 2, "maxPrice": 1000000, "maxQuantity": 100, "feePercent": 5, "days": 7}


## Offers on sale by everyone, newest first; `type` and `vocation` as in ItemFilter.
func offers(search: String = "", type: String = "", vocation: String = "") -> Dictionary:
	var path := "/market?pageSize=40"
	var wanted := {"search": search.strip_edges(), "type": type, "vocation": vocation}
	for key: String in wanted:
		if not str(wanted[key]).is_empty():
			path += "&%s=%s" % [key, str(wanted[key]).uri_encode()]
	var result: Dictionary = await _api.request("GET", path, null, false)
	if answered(result) and result.data.get("rules") is Dictionary:
		rules = (result.data["rules"] as Dictionary).duplicate()
	return result


## The active character's own offers, including the ones that are no longer on sale.
func mine() -> Dictionary:
	var result: Dictionary = await _api.player_request("GET", "/market")
	if answered(result) and result.data.get("rules") is Dictionary:
		rules = (result.data["rules"] as Dictionary).duplicate()
	return result


## Puts an offer on the market, priced in "gold" or "gems" as the seller picks.
func sell(item_key: String, quantity: int, price: int, currency: String = "gold", index: int = -1) -> Dictionary:
	var body := {"item": item_key, "quantity": quantity, "price": price, "currency": currency if currency in ["gold", "gems"] else "gold"}
	if index >= 0:
		body["index"] = index
	await _api.items.settled()
	var result: Dictionary = await _api.player_request("POST", "/market", body)
	if answered(result):
		_api.take_balance(result.data)
	return result


func buy(listing_id: int) -> Dictionary:
	await _api.items.settled()
	var result: Dictionary = await _api.player_request("POST", "/market/%d/buy" % listing_id)
	if answered(result):
		_api.take_balance(result.data)
	return result


func cancel(listing_id: int) -> Dictionary:
	await _api.items.settled()
	var result: Dictionary = await _api.player_request("POST", "/market/%d/cancel" % listing_id)
	if answered(result):
		_api.take_balance(result.data)
	return result


## What the seller receives for an offer at this price.
func payout(price: int) -> int:
	var fee := maxi(1, int(ceil(float(price) * float(rules.get("feePercent", 5)) / 100.0)))
	return maxi(price - fee, 0)
