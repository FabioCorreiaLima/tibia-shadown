class_name GameData
extends Resource
## Base of every game data resource (vocations, spells, monsters, bosses...).
## Gives each one an id and a name, and reads and writes its exported values
## as a Dictionary, so the same data can come from a .tres file today and from
## the API tomorrow.

## Stable key of this data. Empty means "use the file name".
@export var id: String = ""
@export var display_name: String = ""


## The id, or the file name without extension when id is empty.
func get_id() -> String:
	if not id.is_empty():
		return id
	return resource_path.get_file().get_basename()


## Fills the exported values from a Dictionary. Unknown keys are ignored.
## A value for a resource property may be a res:// path, which is loaded.
func from_dict(data: Dictionary) -> GameData:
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
			# Typed arrays keep their element type: fill the existing array.
			var target: Array = get(key)
			target.clear()
			if value is Array:
				for item: Variant in value:
					target.append(item)
			continue
		set(key, type_convert(value, type))
	return self


## The exported values as a Dictionary. Resources become their res:// path.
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


func _data_properties() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for property in get_property_list():
		var usage := int(property["usage"])
		if usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_STORAGE:
			found.append(property)
	return found
