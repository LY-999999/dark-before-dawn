class_name WeightedTable

var items: Array[Dictionary]= []
var weight_sum = 0

func add_item(item, weight: int):
	items.append({ 'item': item, 'weight': weight })
	weight_sum += weight

func pick_item(exclude: Array = []):
	var adjusted_items: Array[Dictionary] = items
	var adjusted_weight_sum = weight_sum
	
	if exclude.size() > 0:
		adjusted_items = []
		adjusted_weight_sum = 0
		for item in items:
			if item['item'] in exclude:
				continue
			adjusted_items.append(item)
			adjusted_weight_sum += item['weight']
		
	var chosen_weight = randi_range(1, adjusted_weight_sum)
	var iteration_sum = 0
	
	for item in adjusted_items:
		iteration_sum += item['weight']
		if chosen_weight <= iteration_sum:
			return item['item']

func remove_item(item_to_remove) -> void:
	items = items.filter(func (item): return item['item'] != item_to_remove)
	weight_sum = 0
	for item in items:
		weight_sum += item['weight']

## 改某一项的权重（管理员模式、稀有技能保底等场景用）
func set_item_weight(item_to_change, weight: int) -> void:
	weight_sum = 0
	for item in items:
		if item['item'] == item_to_change:
			item['weight'] = weight
		weight_sum += item['weight']

## 取某一项的当前权重，没有则返回 0
func get_item_weight(target_item) -> int:
	for item in items:
		if item['item'] == target_item:
			return item['weight']
	return 0
