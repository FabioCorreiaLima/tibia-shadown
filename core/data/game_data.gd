class_name GameData
extends Resource
## Base dos dados de jogo. Cada dado vem do banco (via /content) ou do editor
## do mesmo jeito: id, nome, versão e apply_dict().

@export var id: StringName = &""
@export var display_name: String = ""
@export var version: int = 0


## Preenche as propriedades exportadas que tenham o mesmo nome das chaves.
## Subclasses sobrescrevem _apply_dict() para campos que pedem conversão.
func apply_dict(data: Dictionary) -> GameData:
	for property in get_property_list():
		if (property.usage & PROPERTY_USAGE_STORAGE) == 0:
			continue
		var key: String = property.name
		if data.has(key):
			set(key, _convert(data[key], property.type))
	if data.has("name") and display_name.is_empty():
		display_name = str(data["name"])
	_apply_dict(data)
	return self


func to_dict() -> Dictionary:
	var result := {}
	for property in get_property_list():
		if (property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0:
			continue
		result[property.name] = get(property.name)
	return result


func _apply_dict(_data: Dictionary) -> void:
	pass


static func _convert(value: Variant, type: int) -> Variant:
	match type:
		TYPE_STRING_NAME:
			return StringName(str(value))
		TYPE_STRING:
			return str(value)
		TYPE_INT:
			return int(value)
		TYPE_FLOAT:
			return float(value)
		TYPE_BOOL:
			return bool(value)
	return value
