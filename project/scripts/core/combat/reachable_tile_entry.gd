class_name ReachableTileEntry
extends RefCounted

## 单个可达格子的寻路结果节点（包含总移动消耗、是否依赖轻功、能否停留与前驱步骤）。

var coord: Vector2i = Vector2i.ZERO
var cost: int = 0
var used_qinggong: bool = false
var used_vault: bool = false
var can_stop: bool = false
var parent_coord: Vector2i = Vector2i.ZERO
var incoming_step: MoveStep = null


func _init(
	p_coord: Vector2i = Vector2i.ZERO,
	p_cost: int = 0,
	p_used_qinggong: bool = false,
	p_used_vault: bool = false,
	p_can_stop: bool = false,
	p_parent_coord: Vector2i = Vector2i.ZERO,
	p_incoming_step: MoveStep = null
) -> void:
	coord = p_coord
	cost = p_cost
	used_qinggong = p_used_qinggong
	used_vault = p_used_vault
	can_stop = p_can_stop
	parent_coord = p_parent_coord
	incoming_step = p_incoming_step
