class_name MarketOffersResponse
extends RefCounted
## Resposta de GET /market e GET /players/:id/market.
## Contém as regras do mercado e a lista de ofertas.

var listings: Array[MarketListing]
var rules: Dictionary
var raw: Dictionary

func _init() -> void:
	listings = []
	rules = {}
	raw = {}

static func from_dict(data: Dictionary) -> MarketOffersResponse:
	var resp := MarketOffersResponse.new()
	resp.raw = data
	resp.rules = data.get("rules", {}).duplicate() if data.get("rules") is Dictionary else {}
	var offers := data.get("offers", data.get("listings", []))
	if offers is Array:
		resp.listings = offers.map(func(o: Dictionary): MarketListing:
			return MarketListing.from_dict(o)
		)
	return resp

func find_by_item(item_key: String) -> Array[MarketListing]:
	var found: Array[MarketListing] = []
	for l in listings:
		if l.item_key == item_key:
			found.append(l)
	return found.sort(func(a: MarketListing, b: MarketListing): int:
		return a.price - b.price
	)