class_name WeightedTable
## A bag of things where some come out more often than others.

var _items: Array[Dictionary] = []   # {item, weight}


func add_item(item: Variant, weight: int) -> void:
	_items.append({"item": item, "weight": weight})


## One of them at random; null when the bag is empty.
func pick_item() -> Variant:
	var total := 0
	for entry in _items:
		total += int(entry["weight"])
	var chosen := randi_range(1, total)
	for entry in _items:
		chosen -= int(entry["weight"])
		if chosen <= 0:
			return entry["item"]
	return null
