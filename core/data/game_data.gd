class_name GameData
extends Resource
## Base dos dados de jogo (vocações, magias, monstros, chefões...). Cada dado
## vem do banco (via /content) ou do editor do mesmo jeito: id, nome, versão,
## apply_dict() e to_dict().

## Chave estável do dado. Vazio quer dizer "use o nome do arquivo".
@export var id: StringName = &""
@export var display_name: String = ""
@export var version: int = 0


## O id, ou o nome do arquivo sem extensão quando o id está vazio.
func get_id() -> StringName:
	if id != &"":
		return id
	return StringName(resource_path.get_file().get_basename())


## Preenche as propriedades exportadas que tenham o mesmo nome das chaves.
## Chaves desconhecidas são ignoradas. Uma propriedade que guarda um Resource
## aceita um caminho res://, que é carregado. Arrays tipados mantêm o tipo.
## Subclasses sobrescrevem _apply_dict() para campos que pedem conversão.
func apply_dict(data: Dictionary) -> GameData:
	for property in _data_properties():
		var key := str(property["name"])
		if not data.has(key):
			continue
		var value: Variant = data[key]
		var type := int(property["type"])
		if type == TYPE_OBJECT:
			if value is String and str(value).begins_with("res://"):
				set(key, load(str(value)))
			elif value == null or value is Object:
				set(key, value)
			continue
		if type == TYPE_ARRAY:
			var target: Array = get(key)
			target.clear()
			if value is Array:
				for item: Variant in value:
					target.append(load(str(item)) if item is String and str(item).begins_with("res://") and target.get_typed_builtin() == TYPE_OBJECT else item)
			continue
		set(key, type_convert(value, type))
	if data.has("name") and display_name.is_empty():
		display_name = str(data["name"])
	_apply_dict(data)
	return self


## As propriedades exportadas num Dictionary. Resources viram o caminho res://.
func to_dict() -> Dictionary:
	var result := {}
	for property in _data_properties():
		var key := str(property["name"])
		var value: Variant = get(key)
		if value is Resource:
			value = (value as Resource).resource_path
		elif value is Array:
			var items: Array = []
			for item: Variant in value:
				items.append((item as Resource).resource_path if item is Resource else item)
			value = items
		result[key] = value
	return result


func _apply_dict(_data: Dictionary) -> void:
	pass


func _data_properties() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for property in get_property_list():
		var usage := int(property["usage"])
		if usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_STORAGE:
			found.append(property)
	return found
