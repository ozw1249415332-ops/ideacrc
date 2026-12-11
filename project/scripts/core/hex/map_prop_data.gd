class_name MapPropData
extends RefCounted

## 战场单个可破坏物件实例数据模型（纯逻辑层）。

var id: String = ""
var prop_type: String = ""
var coord: Vector2i = Vector2i.ZERO
var hp: int = 30
var max_hp: int = 30
var is_intact: bool = true
var prop_def: PropDefinition = null


func _init(
	p_id: String = "",
	p_type: String = "",
	p_coord: Vector2i = Vector2i.ZERO,
	p_def: PropDefinition = null
) -> void:
	id = p_id
	prop_type = p_type
	coord = p_coord
	prop_def = p_def
	max_hp = p_def.max_hp if p_def != null else 30
	hp = max_hp
	is_intact = true


func get_display_name() -> String:
	return prop_def.display_name if prop_def != null else prop_type


func get_description() -> String:
	return prop_def.description if prop_def != null else ""


func blocks_movement() -> bool:
	return is_intact and prop_def != null and prop_def.blocks_movement


func blocks_los() -> bool:
	return is_intact and prop_def != null and prop_def.blocks_los


func blocks_knockback() -> bool:
	return is_intact and prop_def != null and prop_def.blocks_knockback


func get_vault_height_bonus() -> int:
	return prop_def.vault_height_bonus if (is_intact and prop_def != null) else 0
