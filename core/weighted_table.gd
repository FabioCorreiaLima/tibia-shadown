class_name WeightedTable
## A bag of things where some come out more often than others.

var _items: Array[Dictionary] = []   # {item, weight}


func add_item(item: Variant, weight: int) -> void:
	_items.append({"item": item, "weight": weight})


## One of them at random, leaving out the excluded ones; null when none is left.
func pick_item(exclude: Array = []) -> Variant:
	var candidates := _items.filter(func(entry: Dictionary) -> bool: return not entry["item"] in exclude)
	var total := 0
	for entry: Dictionary in candidates:
		total += int(entry["weight"])
	if total <= 0:
		return null
	var chosen := randi_range(1, total)
	for entry: Dictionary in candidates:
		chosen -= int(entry["weight"])
		if chosen <= 0:
			return entry["item"]
	return null
