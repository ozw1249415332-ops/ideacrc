class_name HexMapData
extends RefCounted

## 六边形立体战棋地图数据容器与 JSON 加载器（纯逻辑层，含地形与场景可破坏物件）。

var map_id: String = ""
var display_name: String = ""
var description: String = ""
var width: int = 0
var height_rows: int = 0
var terrain_defs: Dictionary = {}
var prop_defs: Dictionary = {}
var tiles: Dictionary = {}
var props: Dictionary = {}
var scenery: Array[Dictionary] = []


static func load_from_json_file(map_path: String) -> HexMapData:
	var raw_map: Dictionary = _load_json_dict(map_path)
	if raw_map.is_empty():
		push_error("HexMapData: 无法加载地图文件: %s" % map_path)
		return null

	var map_data: HexMapData = HexMapData.new()
	map_data.map_id = String(raw_map.get("map_id", "unknown_map"))
	map_data.display_name = String(raw_map.get("display_name", map_data.map_id))
	map_data.description = String(raw_map.get("description", ""))
	map_data.width = int(raw_map.get("width", 0))
	map_data.height_rows = int(raw_map.get("height_rows", 0))

	var terrain_config_path: String = String(raw_map.get("terrain_config", "res://data/terrains/terrains.json"))
	map_data.terrain_defs = _load_terrain_definitions(terrain_config_path)

	var props_config_path: String = String(raw_map.get("props_config", "res://data/props/props.json"))
	if FileAccess.file_exists(props_config_path):
		map_data.prop_defs = _load_prop_definitions(props_config_path)

	var raw_tiles: Variant = raw_map.get("tiles", [])
	if raw_tiles is Array:
		var tiles_arr: Array = raw_tiles as Array
		for entry: Variant in tiles_arr:
			if not (entry is Dictionary):
				continue
			var tile_dict: Dictionary = entry as Dictionary
			var coord: Vector2i = Vector2i(int(tile_dict.get("q", 0)), int(tile_dict.get("r", 0)))
			var tile_height: int = int(tile_dict.get("height", 0))
			var t_type: String = String(tile_dict.get("terrain_type", "flat"))
			var t_def: TerrainDefinition = map_data.get_terrain_def(t_type)
			var tile_data: HexTileData = HexTileData.new(coord, tile_height, t_type, t_def)
			map_data.tiles[coord] = tile_data

	var raw_props: Variant = raw_map.get("props", [])
	if raw_props is Array:
		var props_arr: Array = raw_props as Array
		for entry: Variant in props_arr:
			if not (entry is Dictionary):
				continue
			var p_dict: Dictionary = entry as Dictionary
			var p_id: String = String(p_dict.get("id", "prop"))
			var p_type: String = String(p_dict.get("prop_type", "wooden_rack"))
			var p_coord: Vector2i = Vector2i(int(p_dict.get("q", 0)), int(p_dict.get("r", 0)))
			var p_def: PropDefinition = map_data.get_prop_def(p_type)
			if map_data.has_tile(p_coord) and p_def != null:
				map_data.props[p_coord] = MapPropData.new(p_id, p_type, p_coord, p_def)

	var raw_scenery: Variant = raw_map.get("scenery", [])
	if raw_scenery is Array:
		var sc_arr: Array = raw_scenery as Array
		for entry: Variant in sc_arr:
			if entry is Dictionary:
				map_data.scenery.append(entry as Dictionary)

	return map_data


static func _load_terrain_definitions(terrain_config_path: String) -> Dictionary:
	var defs: Dictionary = {}
	var raw_root: Dictionary = _load_json_dict(terrain_config_path)
	if raw_root.is_empty():
		push_error("HexMapData: 无法加载地形配置文件: %s" % terrain_config_path)
		return defs

	var raw_terrains: Variant = raw_root.get("terrains", {})
	if raw_terrains is Dictionary:
		var terrains_dict: Dictionary = raw_terrains as Dictionary
		for key: Variant in terrains_dict.keys():
			var t_id: String = String(key)
			var t_val: Variant = terrains_dict[key]
			if t_val is Dictionary:
				defs[t_id] = TerrainDefinition.from_dict(t_id, t_val as Dictionary)
	return defs


static func _load_prop_definitions(props_config_path: String) -> Dictionary:
	var defs: Dictionary = {}
	var raw_root: Dictionary = _load_json_dict(props_config_path)
	if raw_root.is_empty():
		return defs

	var raw_props: Variant = raw_root.get("props", {})
	if raw_props is Dictionary:
		var props_dict: Dictionary = raw_props as Dictionary
		for key: Variant in props_dict.keys():
			var p_id: String = String(key)
			var p_val: Variant = props_dict[key]
			if p_val is Dictionary:
				defs[p_id] = PropDefinition.from_dict(p_id, p_val as Dictionary)
	return defs


static func _load_json_dict(file_path: String) -> Dictionary:
	if not FileAccess.file_exists(file_path):
		push_error("HexMapData: JSON 文件不存在: %s" % file_path)
		return {}

	var file: FileAccess = FileAccess.open(file_path, FileAccess.READ)
	if file == null:
		push_error("HexMapData: 打开文件失败: %s" % file_path)
		return {}

	var content: String = file.get_as_text()
	file.close()

	var json: JSON = JSON.new()
	var err: Error = json.parse(content)
	if err != OK:
		push_error("HexMapData: JSON 解析失败 (%s) 行 %d: %s" % [file_path, json.get_error_line(), json.get_error_message()])
		return {}

	if json.data is Dictionary:
		return json.data as Dictionary

	push_error("HexMapData: JSON 根节点必须是 Dictionary: %s" % file_path)
	return {}


func get_terrain_def(terrain_type: String) -> TerrainDefinition:
	if terrain_defs.has(terrain_type):
		return terrain_defs[terrain_type] as TerrainDefinition
	return null


func get_prop_def(prop_type: String) -> PropDefinition:
	if prop_defs.has(prop_type):
		return prop_defs[prop_type] as PropDefinition
	return null


func has_tile(coord: Vector2i) -> bool:
	return tiles.has(coord)


func get_tile(coord: Vector2i) -> HexTileData:
	if tiles.has(coord):
		return tiles[coord] as HexTileData
	return null


func get_all_tiles() -> Array[HexTileData]:
	var list: Array[HexTileData] = []
	for value: Variant in tiles.values():
		list.append(value as HexTileData)
	return list


func get_prop_at(coord: Vector2i) -> MapPropData:
	if props.has(coord):
		var prop: MapPropData = props[coord] as MapPropData
		if prop != null and prop.is_intact:
			return prop
	return null


func has_blocking_prop(coord: Vector2i) -> bool:
	var prop: MapPropData = get_prop_at(coord)
	return prop != null and prop.blocks_movement()


func get_all_intact_props() -> Array[MapPropData]:
	var list: Array[MapPropData] = []
	for value: Variant in props.values():
		var p: MapPropData = value as MapPropData
		if p != null and p.is_intact:
			list.append(p)
	return list


func blocks_los_at(coord: Vector2i) -> bool:
	var tile: HexTileData = get_tile(coord)
	if tile != null and tile.blocks_los():
		return true
	var prop: MapPropData = get_prop_at(coord)
	return prop != null and prop.blocks_los()


func is_tile_destructible_at(coord: Vector2i) -> bool:
	if get_prop_at(coord) != null:
		return true
	var tile: HexTileData = get_tile(coord)
	return tile != null and tile.is_destructible()


func get_neighbors(coord: Vector2i) -> Array[HexTileData]:
	var result: Array[HexTileData] = []
	for n_coord: Vector2i in HexMath.get_neighbors(coord):
		if tiles.has(n_coord):
			result.append(tiles[n_coord] as HexTileData)
	return result


func get_world_bounds() -> AABB:
	if tiles.is_empty():
		return AABB(Vector3.ZERO, Vector3.ONE)

	var first: bool = true
	var min_pt: Vector3 = Vector3.ZERO
	var max_pt: Vector3 = Vector3.ZERO

	for value: Variant in tiles.values():
		var tile: HexTileData = value as HexTileData
		var p: Vector3 = tile.get_world_center()
		if first:
			min_pt = p
			max_pt = p
			first = false
		else:
			min_pt = min_pt.min(p)
			max_pt = max_pt.max(p)

	var pad: Vector3 = Vector3(HexMath.HEX_RADIUS, 0.5, HexMath.HEX_RADIUS)
	return AABB(min_pt - pad, (max_pt + pad) - (min_pt - pad))
