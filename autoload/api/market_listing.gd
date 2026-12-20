class_name MarketListing
extends RefCounted
## Uma oferta de venda no mercado do jogador.

var listing_id: int = 0
var seller_id: int = 0
var seller_name: String = ""
var item_key: String = ""
var quantity: int = 1
var price: int = 0
var currency: String = "gold"  # "gold" ou "gems"
var expired: bool = false
var raw: Dictionary = {}

static func from_dict(data: Dictionary) -> MarketListing:
	var listing := MarketListing.new()
	listing.raw = data
	listing.listing_id = int(data.get("id", 0))
	listing.seller_id = int(data.get("sellerId", 0))
	listing.seller_name = str(data.get("sellerName", ""))
	listing.item_key = str(data.get("itemKey", ""))
	listing.quantity = int(data.get("quantity", 1))
	listing.price = int(data.get("price", 0))
	listing.currency = str(data.get("currency", "gold"))
	listing.expired = bool(data.get("expired", false))
	return listing
