class_name GemExchangeApi
extends ApiPart
## Players trade gems for gold: the offers on sale, the character's own and the
## rules, all from the server.

## [{id, sellerId, sellerName, gems, gold}], the cheapest gems first.
var offers: Array = []
var mine: Array = []
var rules: Dictionary = {}


func forget() -> void:
	offers = []
	mine = []
	rules = {}


func refresh() -> Dictionary:
	var result: Dictionary = await _api.player_request("GET", "/gem-offers")
	if answered(result):
		apply(result.data)
	return result


## Stores the server's answer; public so tests can feed it.
func apply(data: Dictionary) -> void:
	offers = data.get("offers", [])
	mine = data.get("mine", [])
	rules = data.get("rules", {})


func sell(gems: int, gold: int) -> Dictionary:
	return await _change("", {"gems": gems, "gold": gold})


func buy(offer_id: int) -> Dictionary:
	return await _change("/%d/buy" % offer_id)


func cancel(offer_id: int) -> Dictionary:
	return await _change("/%d/cancel" % offer_id)


## What the seller receives for an offer at this price.
func payout(gold: int) -> int:
	return maxi(gold - maxi(1, ceili(gold * float(rules.get("feePercent", 5)) / 100.0)), 0)


## Reads the offers again after a refusal too: somebody else may have been faster.
func _change(path: String, body: Variant = null) -> Dictionary:
	var result: Dictionary = await _api.player_request("POST", "/gem-offers" + path, body)
	if answered(result):
		_api.take_balance(result.data)
	await refresh()
	return result
