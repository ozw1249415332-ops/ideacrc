class_name TerrainDefinition
extends RefCounted

## 地形类型元数据模型，由 data/terrains/terrains.json 驱动加载。

var id: String = ""
var display_name: String = ""
var description: String = ""
var walkable: bool = true
var climbable_with_qinggong: bool = false
var destructible: bool = false
var max_hp: int = 0
var destroyed_terrain_type: String = "rubble"
var destroyed_height: int = 0
var blocks_los: bool = false
var blocks_knockback: bool = false
var fall_hazard: bool = false
var move_cost: int = 1
var visual_extra_height: float = 0.0
var top_color: Color = Color(0.6, 0.6, 0.6)
var side_color: Color = Color(0.4, 0.4, 0.4)
var height_colors: Dictionary = {}
var top_texture_path: String = ""
var side_texture_path: String = ""
var is_water: bool = false
var water_depth: float = 0.0
var uv_scale: float = 0.26


static func from_dict(terrain_id: String, raw: Dictionary) -> TerrainDefinition:
	var def: TerrainDefinition = TerrainDefinition.new()
	def.id = terrain_id
	def.display_name = String(raw.get("display_name", terrain_id))
	def.description = String(raw.get("description", ""))
	def.walkable = bool(raw.get("walkable", true))
	def.climbable_with_qinggong = bool(raw.get("climbable_with_qinggong", false))
	def.destructible = bool(raw.get("destructible", false))
	def.max_hp = maxi(0, int(raw.get("max_hp", 0)))
	def.destroyed_terrain_type = String(raw.get("destroyed_terrain_type", "rubble"))
	def.destroyed_height = int(raw.get("destroyed_height", 0))
	def.blocks_los = bool(raw.get("blocks_los", false))
	def.blocks_knockback = bool(raw.get("blocks_knockback", false))
	def.fall_hazard = bool(raw.get("fall_hazard", false))
	def.move_cost = int(raw.get("move_cost", 1))
	def.visual_extra_height = float(raw.get("visual_extra_height", 0.0))
	def.top_color = Color.html(String(raw.get("top_color", "#999999")))
	def.side_color = Color.html(String(raw.get("side_color", "#666666")))
	def.top_texture_path = String(raw.get("top_texture_path", ""))
	def.side_texture_path = String(raw.get("side_texture_path", ""))
	def.is_water = bool(raw.get("is_water", false))
	def.water_depth = float(raw.get("water_depth", 0.0))
	def.uv_scale = float(raw.get("uv_scale", 0.26))

	var raw_height_colors: Variant = raw.get("height_colors", {})
	if raw_height_colors is Dictionary:
		var hc_dict: Dictionary = raw_height_colors as Dictionary
		for key: Variant in hc_dict.keys():
			var h_key: int = int(String(key))
			def.height_colors[h_key] = Color.html(String(hc_dict[key]))

	return def


func get_top_color_for_height(height: int) -> Color:
	if height_colors.has(height):
		return height_colors[height] as Color
	return top_color


func get_side_color_for_height(height: int) -> Color:
	if height_colors.has(height):
		var c: Color = height_colors[height] as Color
		return c.darkened(0.28)
	return side_color
