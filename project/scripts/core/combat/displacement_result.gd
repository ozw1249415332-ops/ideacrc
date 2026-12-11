class_name DisplacementResult
extends RefCounted

## 击退 / 拉拽与地形互动（撞墙、撞击单位、高台坠落、跌落悬崖、眩晕）纯逻辑结算模型。

const KIND_NONE: String = "none"
const KIND_KNOCKBACK: String = "knockback"
const KIND_PULL: String = "pull"

var triggered: bool = false
var kind: String = KIND_NONE
var direction_index: int = 0
var start_coord: Vector2i = Vector2i.ZERO
var final_coord: Vector2i = Vector2i.ZERO
var path_coords: Array[Vector2i] = []

var hit_wall: bool = false
var hit_steep_ledge: bool = false
var wall_coord: Vector2i = Vector2i.ZERO
var wall_broken: bool = false

var hit_prop: MapPropData = null
var prop_broken: bool = false
var prop_impact_effects: Array[Dictionary] = []

var hit_unit: UnitData = null
var secondary_unit_damage: int = 0
var secondary_unit_lethal: bool = false

var collision_damage: int = 0
var collision_guard_damage: int = 0
var applied_stun_turns: int = 0

var fall_height_diff: int = 0
var fall_damage: int = 0

var hit_cliff: bool = false
var cliff_coord: Vector2i = Vector2i.ZERO

var summary_tags: PackedStringArray = PackedStringArray()


func get_extra_damage() -> int:
	return collision_damage + fall_damage


func has_moved() -> bool:
	return final_coord != start_coord or hit_cliff
