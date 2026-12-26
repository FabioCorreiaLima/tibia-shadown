class_name VipApi
extends ApiPart
## The VIP of the account: until when it lasts, what it gives and its plans,
## paid with gems.

## From the server: {active, until, plans, benefits}; empty until known.
var status: Dictionary = {}


func forget() -> void:
	status = {}


func refresh() -> Dictionary:
	var result: Dictionary = await _api.player_request("GET", "/vip")
	if answered(result):
		apply(result.data)
	return result


## Stores the server's answer; public so tests can feed it.
func apply(data: Dictionary) -> void:
	status = data


## Buys the days of a plan; they add to the ones left.
func buy(plan: String) -> Dictionary:
	var result: Dictionary = await _api.player_request("POST", "/vip", {"plan": plan})
	if answered(result):
		apply(result.data["vip"])
		_api.take_balance(result.data)
		# More stamina fits now, and it comes back faster.
		await _api.stamina.refresh()
	return result


func is_active() -> bool:
	return status.get("active") == true


## The last day of the VIP, as "31/12/2026"; empty without one.
func until_text() -> String:
	if not is_active():
		return ""
	return LocalDate.text(str(status["until"]))
