class_name HexTileData
extends RefCounted

## 单个六边形格子逻辑数据模型（轴向坐标 + 高度 + 地形引用 + 可破坏耐久）。

var coord: Vector2i = Vector2i.ZERO
var height: int = 0
var terrain_type: String = "flat"
var terrain_def: TerrainDefinition = null
var hp: int = 0
var max_hp: int = 0


func _init(
	p_coord: Vector2i = Vector2i.ZERO,
	p_height: int = 0,
	p_terrain_type: String = "flat",
	p_terrain_def: TerrainDefinition = null
) -> void:
	coord = p_coord
	height = p_height
	terrain_type = p_terrain_type
	terrain_def = p_terrain_def
	max_hp = terrain_def.max_hp if (terrain_def != null and terrain_def.destructible) else 0
	hp = max_hp


func get_surface_y() -> float:
	var extra: float = terrain_def.visual_extra_height if terrain_def != null else 0.0
	return HexMath.height_to_world_y(height) + extra


func get_world_center() -> Vector3:
	var base: Vector3 = HexMath.axial_to_world(coord, height)
	base.y = get_surface_y()
	return base


func is_walkable() -> bool:
	return terrain_def.walkable if terrain_def != null else true


func can_climb_on() -> bool:
	if is_walkable():
		return true
	return terrain_def != null and terrain_def.climbable_with_qinggong


func is_destructible() -> bool:
	return terrain_def != null and terrain_def.destructible and hp > 0


func transform_to_destroyed(destroyed_def: TerrainDefinition) -> void:
	var new_height: int = terrain_def.destroyed_height if terrain_def != null else 0
	var new_type: String = terrain_def.destroyed_terrain_type if terrain_def != null else "rubble"
	terrain_type = new_type
	terrain_def = destroyed_def
	height = new_height
	max_hp = 0
	hp = 0


func blocks_los() -> bool:
	return terrain_def.blocks_los if terrain_def != null else false


func blocks_knockback() -> bool:
	return terrain_def.blocks_knockback if terrain_def != null else false


func is_fall_hazard() -> bool:
	return terrain_def.fall_hazard if terrain_def != null else false


func get_move_cost() -> int:
	return terrain_def.move_cost if terrain_def != null else 1


func get_display_name() -> String:
	return terrain_def.display_name if terrain_def != null else terrain_type


func get_description() -> String:
	return terrain_def.description if terrain_def != null else ""
