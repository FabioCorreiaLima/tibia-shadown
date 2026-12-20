class_name MarketListing
extends RefCounted
## Uma oferta de venda no mercado do jogador.

var listing_id: int
var seller_name: String
var item_key: String
var quantity: int
var price: int
var currency: String  # "gold" ou "gems"
var listed_at: int    # unix timestamp

func _init() -> void:
	pass

static func from_dict(data: Dictionary) -> MarketListing:
	var listing := MarketListing.new()
	listing.listing_id = int(data.get("listingId", data.get("id", 0)))
	listing.seller_name = str(data.get("sellerName", data.get("seller", "")))
	listing.item_key = str(data.get("itemKey", data.get("item", "")))
	listing.quantity = int(data.get("quantity", 1))
	listing.price = int(data.get("price", 0))
	listing.currency = str(data.get("currency", "gold"))
	listing.listed_at = int(data.get("listedAt", data.get("timestamp", 0)))
	return listing