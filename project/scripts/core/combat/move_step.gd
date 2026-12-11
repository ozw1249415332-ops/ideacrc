class_name MoveStep
extends RefCounted

## 单步移动/轻功跳跃数据，用于逻辑路径重建与 3D 抛物线表现动画。

var from_coord: Vector2i = Vector2i.ZERO
var to_coord: Vector2i = Vector2i.ZERO
var cost: int = 1
var is_qinggong_leap: bool = false
var is_vault: bool = false
var over_coord: Vector2i = Vector2i.ZERO
var peak_height_y: float = 0.0
var description: String = ""


func _init(
	p_from: Vector2i = Vector2i.ZERO,
	p_to: Vector2i = Vector2i.ZERO,
	p_cost: int = 1,
	p_is_qinggong: bool = false,
	p_is_vault: bool = false,
	p_over: Vector2i = Vector2i.ZERO,
	p_peak_y: float = 0.0,
	p_desc: String = ""
) -> void:
	from_coord = p_from
	to_coord = p_to
	cost = p_cost
	is_qinggong_leap = p_is_qinggong
	is_vault = p_is_vault
	over_coord = p_over
	peak_height_y = p_peak_y
	description = p_desc
