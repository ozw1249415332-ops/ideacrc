class_name PartyInventory
extends RefCounted

## 队伍共享行囊背包控制器（纯逻辑层），负责存放未装备物品及与角色槽位间的装备/卸下流转。

var backpack_item_ids: Array[String] = []


func initialize(initial_ids: Array[String]) -> void:
	backpack_item_ids.clear()
	for item_id: String in initial_ids:
		if not item_id.is_empty():
			backpack_item_ids.append(item_id)


func add_item(item_id: String) -> void:
	if not item_id.is_empty():
		backpack_item_ids.append(item_id)


func remove_item_at(index: int) -> String:
	if index < 0 or index >= backpack_item_ids.size():
		return ""
	var removed: String = backpack_item_ids[index]
	backpack_item_ids.remove_at(index)
	return removed


func get_filtered_entries(slot_filter: String, items_registry: Dictionary) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for i: int in range(backpack_item_ids.size()):
		var item_id: String = backpack_item_ids[i]
		var item: ItemData = items_registry.get(item_id, null) as ItemData
		if item == null:
			continue
		if slot_filter != "all" and item.slot_type != slot_filter:
			continue
		entries.append({
			"backpack_index": i,
			"item": item,
		})
	return entries


## 将背包中指定索引的物品装备到角色对应槽位，原槽位旧装备自动退回背包并重算角色属性。
func equip_from_backpack(
	unit: UnitData,
	backpack_index: int,
	items_registry: Dictionary,
	inner_arts_registry: Dictionary
) -> bool:
	if unit == null or backpack_index < 0 or backpack_index >= backpack_item_ids.size():
		return false

	var item_id: String = backpack_item_ids[backpack_index]
	var item: ItemData = items_registry.get(item_id, null) as ItemData
	if item == null:
		return false

	var prev_equipped_id: String = unit.get_equipped_item_id(item.slot_type)
	backpack_item_ids.remove_at(backpack_index)
	if not prev_equipped_id.is_empty():
		backpack_item_ids.append(prev_equipped_id)

	unit.set_equipped_item_id(item.slot_type, item_id)
	unit.recalculate_stats(inner_arts_registry, items_registry, false)
	return true


## 卸下角色指定槽位的装备并放回背包。
func unequip_from_unit(
	unit: UnitData,
	slot_type: String,
	items_registry: Dictionary,
	inner_arts_registry: Dictionary
) -> bool:
	if unit == null:
		return false
	var prev_id: String = unit.get_equipped_item_id(slot_type)
	if prev_id.is_empty():
		return false

	unit.set_equipped_item_id(slot_type, "")
	backpack_item_ids.append(prev_id)
	unit.recalculate_stats(inner_arts_registry, items_registry, false)
	return true
