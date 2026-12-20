class_name WalletResponse
extends RefCounted
## Resposta de GET /players/:id/gems e GET /players/:id/gold.
## Valida e expõe gemas, ouro, custo de revive e carteira diária.

var gems: int = -1
var gold: int = -1
var revive_cost: int = 15
var gold_wallet: Dictionary = {}

func _init() -> void:
	pass

static func from_gems_dict(data: Dictionary) -> WalletResponse:
	var resp := WalletResponse.new()
	resp.gems = int(data.get("gems", -1))
	resp.revive_cost = int(data.get("reviveCost", 15))
	return resp

static func from_gold_dict(data: Dictionary) -> WalletResponse:
	var resp := WalletResponse.new()
	resp.gold = int(data.get("gold", -1))
	resp.gold_wallet = data
	return resp

func daily_gold_available() -> bool:
	var daily := gold_wallet.get("daily")
	return daily is Dictionary and bool(daily.get("available", false))