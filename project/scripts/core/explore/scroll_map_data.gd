class_name ScrollMapData
extends RefCounted

## 2.5D 国风手绘纵向长卷地图的纯数据模型（与场景节点彻底解耦）。
## 所有多边形、光源、传送门与遇敌点均使用归一化坐标 [0.0, 1.0]，
## 经由 design_size 映射到 2D 世界像素空间。

const WALK_BOUND_MIN: float = 0.04
const WALK_BOUND_MAX: float = 0.96

var id: String = ""
var display_name: String = ""
var texture_path: String = ""
var design_size: Vector2 = Vector2(1530.0, 2720.0)
var default_spawn: Vector2 = Vector2(0.5, 0.85)
var walk_polygons: Array[PackedVector2Array] = []
var water_polygons: Array[PackedVector2Array] = []
var occluders: Array[Dictionary] = []
var lanterns: Array[Dictionary] = []
var portals: Array[Dictionary] = []
var encounters: Array[Dictionary] = []


static func load_catalog(json_path: String) -> Dictionary:
	var result: Dictionary = {
		"default_map_id": "",
		"maps": {},
	}
	if not FileAccess.file_exists(json_path):
		push_error("ScrollMapData: 找不到长卷地图配置文件 -> %s" % json_path)
		return result

	var raw_text: String = FileAccess.get_file_as_string(json_path)
	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		push_error("ScrollMapData: 长卷地图 JSON 解析失败 -> %s" % json_path)
		return result

	var root: Dictionary = parsed as Dictionary
	var default_id: String = String(root.get("default_map_id", ""))
	var maps_dict: Dictionary = {}
	var raw_maps: Variant = root.get("maps", {})
	if raw_maps is Dictionary:
		var raw_maps_dict: Dictionary = raw_maps as Dictionary
		for key_var: Variant in raw_maps_dict.keys():
			var map_key: String = String(key_var)
			var entry_var: Variant = raw_maps_dict[key_var]
			if entry_var is Dictionary:
				var map_data: ScrollMapData = from_dict(entry_var as Dictionary)
				if map_data.id.is_empty():
					map_data.id = map_key
				maps_dict[map_data.id] = map_data

	if default_id.is_empty() and not maps_dict.is_empty():
		var first_key: Variant = maps_dict.keys()[0]
		default_id = String(first_key)

	result["default_map_id"] = default_id
	result["maps"] = maps_dict
	return result


static func from_dict(raw: Dictionary) -> ScrollMapData:
	var data: ScrollMapData = ScrollMapData.new()
	data.id = String(raw.get("id", ""))
	data.display_name = String(raw.get("display_name", data.id))
	data.texture_path = String(raw.get("texture_path", ""))
	data.design_size = _parse_vec2(raw.get("design_size", [1530.0, 2720.0]), Vector2(1530.0, 2720.0))
	data.default_spawn = _parse_vec2(raw.get("default_spawn", [0.5, 0.85]), Vector2(0.5, 0.85))

	data.walk_polygons = _parse_polygon_list(raw.get("walk_polygons", []))
	data.water_polygons = _parse_polygon_list(raw.get("water_polygons", []))

	var raw_occluders: Variant = raw.get("occluders", [])
	if raw_occluders is Array:
		for item_var: Variant in (raw_occluders as Array):
			if item_var is Dictionary:
				var item: Dictionary = item_var as Dictionary
				var occ: Dictionary = {
					"id": String(item.get("id", "")),
					"threshold_y": float(item.get("threshold_y", 0.5)),
					"polygon": _parse_polygon(item.get("polygon", [])),
				}
				data.occluders.append(occ)

	var raw_lanterns: Variant = raw.get("lanterns", [])
	if raw_lanterns is Array:
		for item_var: Variant in (raw_lanterns as Array):
			if item_var is Dictionary:
				var item: Dictionary = item_var as Dictionary
				var lan: Dictionary = {
					"pos": _parse_vec2(item.get("pos", [0.5, 0.5]), Vector2(0.5, 0.5)),
					"radius": float(item.get("radius", 100.0)),
				}
				data.lanterns.append(lan)

	var raw_portals: Variant = raw.get("portals", [])
	if raw_portals is Array:
		for item_var: Variant in (raw_portals as Array):
			if item_var is Dictionary:
				var item: Dictionary = item_var as Dictionary
				var portal: Dictionary = {
					"rect_min": _parse_vec2(item.get("rect_min", [0.0, 0.0]), Vector2.ZERO),
					"rect_max": _parse_vec2(item.get("rect_max", [0.0, 0.0]), Vector2.ZERO),
					"target_map": String(item.get("target_map", "")),
					"target_spawn": _parse_vec2(item.get("target_spawn", [0.5, 0.85]), Vector2(0.5, 0.85)),
					"banner_text": String(item.get("banner_text", "")),
				}
				data.portals.append(portal)

	var raw_encounters: Variant = raw.get("encounters", [])
	if raw_encounters is Array:
		for item_var: Variant in (raw_encounters as Array):
			if item_var is Dictionary:
				var item: Dictionary = item_var as Dictionary
				var enc: Dictionary = {
					"unit_id": String(item.get("unit_id", "")),
					"pos": _parse_vec2(item.get("pos", [0.5, 0.5]), Vector2(0.5, 0.5)),
					"trigger_radius": float(item.get("trigger_radius", 0.075)),
					"battle_scene": String(item.get("battle_scene", "res://scenes/battle/battle_map.tscn")),
				}
				data.encounters.append(enc)

	return data


func norm_to_world(norm_pos: Vector2) -> Vector2:
	return Vector2(norm_pos.x * design_size.x, norm_pos.y * design_size.y)


func world_to_norm(world_pos: Vector2) -> Vector2:
	var sx: float = maxf(design_size.x, 1.0)
	var sy: float = maxf(design_size.y, 1.0)
	return Vector2(world_pos.x / sx, world_pos.y / sy)


func polygon_norm_to_world(norm_poly: PackedVector2Array) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	out.resize(norm_poly.size())
	for i: int in range(norm_poly.size()):
		var pt: Vector2 = norm_poly[i]
		out[i] = Vector2(pt.x * design_size.x, pt.y * design_size.y)
	return out


func is_point_walkable(norm_pos: Vector2) -> bool:
	if norm_pos.x < WALK_BOUND_MIN or norm_pos.x > WALK_BOUND_MAX:
		return false
	if norm_pos.y < WALK_BOUND_MIN or norm_pos.y > WALK_BOUND_MAX:
		return false
	if walk_polygons.is_empty():
		return true
	for poly: PackedVector2Array in walk_polygons:
		if poly.size() >= 3 and Geometry2D.is_point_in_polygon(norm_pos, poly):
			return true
	return false


func slide_move(from_norm: Vector2, to_norm: Vector2) -> Vector2:
	if is_point_walkable(to_norm):
		return to_norm
	var only_x: Vector2 = Vector2(to_norm.x, from_norm.y)
	if absf(to_norm.x - from_norm.x) > 0.00001 and is_point_walkable(only_x):
		return only_x
	var only_y: Vector2 = Vector2(from_norm.x, to_norm.y)
	if absf(to_norm.y - from_norm.y) > 0.00001 and is_point_walkable(only_y):
		return only_y
	return from_norm


func find_triggered_portal(norm_pos: Vector2) -> Dictionary:
	for portal: Dictionary in portals:
		var rmin: Vector2 = portal.get("rect_min", Vector2.ZERO) as Vector2
		var rmax: Vector2 = portal.get("rect_max", Vector2.ZERO) as Vector2
		if norm_pos.x >= rmin.x and norm_pos.x <= rmax.x and norm_pos.y >= rmin.y and norm_pos.y <= rmax.y:
			return portal
	return {}


static func _parse_vec2(raw_var: Variant, fallback: Vector2) -> Vector2:
	if raw_var is Array:
		var arr: Array = raw_var as Array
		if arr.size() >= 2:
			return Vector2(float(arr[0]), float(arr[1]))
	return fallback


static func _parse_polygon(raw_var: Variant) -> PackedVector2Array:
	var poly: PackedVector2Array = PackedVector2Array()
	if raw_var is Array:
		for pt_var: Variant in (raw_var as Array):
			if pt_var is Array:
				var pt_arr: Array = pt_var as Array
				if pt_arr.size() >= 2:
					poly.append(Vector2(float(pt_arr[0]), float(pt_arr[1])))
	return poly


static func _parse_polygon_list(raw_var: Variant) -> Array[PackedVector2Array]:
	var list: Array[PackedVector2Array] = []
	if raw_var is Array:
		for poly_var: Variant in (raw_var as Array):
			var poly: PackedVector2Array = _parse_polygon(poly_var)
			if poly.size() >= 3:
				list.append(poly)
	return list
