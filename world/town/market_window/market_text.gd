class_name MarketText
extends RefCounted
## How the player market says things: offers, prices and the server's refusals.

const ERRORS := {
	"NOT_ENOUGH_GEMS": "Você não tem gemas suficientes para essa oferta.",
	"NOT_ENOUGH_GOLD": "Você não tem ouro suficiente para essa oferta.",
	"LISTING_GONE": "Essa oferta já saiu do mercado.",
	"OWN_LISTING": "Essa oferta é sua.",
	"TOO_MANY_LISTINGS": "Você já tem o máximo de ofertas. Retire uma antes de vender outra.",
	"INVALID_QUANTITY": "Essa quantidade não cabe numa oferta.",
	"ITEM_NOT_FOUND": "Esse item não pode ser vendido no mercado.",
}


## What to say about a failed answer of the server.
static func error(answer: Dictionary) -> String:
	return ERRORS.get(str(answer.get("code", "")), "Não deu agora. Tente de novo em instantes.")


## "Poção de Vida" or "Poção de Vida x3".
static func item(item_name: String, quantity: int) -> String:
	return "%s x%d" % [item_name, quantity] if quantity > 1 else item_name


## "120 ouro" or "15 gemas".
static func price(amount: int, currency: String) -> String:
	return ("%d ouro" if currency == "gold" else "%d gemas") % amount


## "Poção de Vida x2 por 15 gemas".
static func offer(listing: Dictionary) -> String:
	var key := str(listing.get("itemKey", ""))
	var server_item: Dictionary = listing.get("item", {})
	var item_name := str(ItemDatabase.get_item(key).get("name", server_item.get("name", key)))
	return "%s por %s" % [
		item(item_name, int(listing.get("quantity", 1))),
		price(int(listing.get("price", 0)), str(listing.get("currency", "gold"))),
	]
