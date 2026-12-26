class_name LocalDate
extends RefCounted
## The server's dates (ISO, in UTC) on this device's clock.


## "2026-12-31T23:59:00.000Z" -> "31/12/2026".
static func text(iso: String) -> String:
	var bias := int(Time.get_time_zone_from_system()["bias"]) * 60
	var day := Time.get_datetime_dict_from_unix_time(int(Time.get_unix_time_from_datetime_string(iso.get_slice(".", 0))) + bias)
	return "%02d/%02d/%d" % [day["day"], day["month"], day["year"]]
