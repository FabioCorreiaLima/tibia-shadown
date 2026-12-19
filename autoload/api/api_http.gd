class_name ApiHttp
extends RefCounted
## One JSON call to the API. Every answer has the same shape:
## {ok, status, data, error} and, when the server names it, code.
## status 0 means the server could not be reached.

const METHODS := {
	"GET": HTTPClient.METHOD_GET, "POST": HTTPClient.METHOD_POST, "PUT": HTTPClient.METHOD_PUT,
	"PATCH": HTTPClient.METHOD_PATCH, "DELETE": HTTPClient.METHOD_DELETE,
}


## host keeps the HTTPRequest node alive while the call runs.
## An empty token sends the call without the Authorization header.
static func send(host: Node, url: String, method: String, body: Variant, token: String, timeout: float) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = timeout
	host.add_child(http)
	var headers := PackedStringArray(["Accept: application/json"])
	var payload := ""
	if body != null:
		headers.append("Content-Type: application/json")
		payload = JSON.stringify(body)
	if not token.is_empty():
		headers.append("Authorization: Bearer %s" % token)
	var err := http.request(url, headers, METHODS.get(method, HTTPClient.METHOD_GET), payload)
	if err != OK:
		http.queue_free()
		return fail(0, "Não foi possível conectar ao servidor.")
	var response: Array = await http.request_completed
	http.queue_free()
	var result_code: int = response[0]
	var status: int = response[1]
	var raw: PackedByteArray = response[3]
	if result_code != HTTPRequest.RESULT_SUCCESS:
		return fail(0, "Servidor fora do ar.")
	var data: Variant = null
	if raw.size() > 0:
		data = JSON.parse_string(raw.get_string_from_utf8())
	if status >= 200 and status < 300:
		return {"ok": true, "status": status, "data": data, "error": ""}
	var message := "Erro %d" % status
	if data is Dictionary and data.has("message"):
		message = str(data.message)
	var failed := fail(status, message)
	if data is Dictionary and data.has("error"):
		failed["code"] = str(data.error)
	return failed


static func fail(status: int, message: String) -> Dictionary:
	return {"ok": false, "status": status, "data": null, "error": message}
