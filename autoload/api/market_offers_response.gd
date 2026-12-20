class_name MarketOffersResponse
extends RefCounted
## Dados de GET /market ("items") e GET /players/:id/market ("listings").
## Use com result.data; o envelope (ok, code, error) continua no Dictionary.

var listings: Array[MarketListing] = []
var rules: Dictionary = {}
var raw: Dictionary = {}

static func from_dict(data: Dictionary) -> MarketOffersResponse:
	var resp := MarketOffersResponse.new()
	resp.raw = data
	var rules_value: Variant = data.get("rules")
	if rules_value is Dictionary:
		resp.rules = (rules_value as Dictionary).duplicate()
	var offers: Variant = data.get("items", data.get("listings", []))
	if offers is Array:
		for offer in offers:
			if offer is Dictionary:
				resp.listings.append(MarketListing.from_dict(offer))
	return resp

func find_by_item(item_key: String) -> Array[MarketListing]:
	var found: Array[MarketListing] = []
	for listing in listings:
		if listing.item_key == item_key:
			found.append(listing)
	found.sort_custom(func(a: MarketListing, b: MarketListing) -> bool: return a.price < b.price)
	return found
