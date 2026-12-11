class_name HexGridRenderer
extends Node3D

## 立体战棋地形渲染器（表现层）。
## - 地表与河面为两张连续 3D 网格（TerrainFieldBuilder），格子之间自然衔接成草坡、河岸与跌水；
## - 六边形网格线与移动 / 攻击高亮由地形着色器按像素绘制，紧贴起伏地表；
## - 古树、山石、战旗、草叶均为程序化真 3D 几何体，镜头任意环绕不穿帮；
## - 每格保留一个不可见的六棱柱碰撞体用于鼠标拾取，逻辑层零改动。

const META_HEX_COORD: StringName = &"hex_coord"

const TERRAIN_SHADER_PATH: String = "res://assets/shaders/terrain_splat.gdshader"
const WATER_SHADER_PATH: String = "res://assets/shaders/creek_water.gdshader"
const FOLIAGE_SHADER_PATH: String = "res://assets/shaders/foliage.gdshader"
const ROCK_SHADER_PATH: String = "res://assets/shaders/rock_triplanar.gdshader"
const GRASS_SHADER_PATH: String = "res://assets/shaders/grass_blades.gdshader"
const CLOTH_SHADER_PATH: String = "res://assets/shaders/banner_cloth.gdshader"

const TEX_GRASS_PATH: String = "res://assets/textures/terrain/terrain_grass.jpg"
const TEX_DIRT_PATH: String = "res://assets/textures/terrain/terrain_dirt.jpg"
const TEX_ROCK_PATH: String = "res://assets/textures/terrain/terrain_rock.jpg"
const TEX_LEAF_PATH: String = "res://assets/textures/props/prop_canopy.png"
const TEX_CLOTH_PATH: String = "res://assets/textures/props/banner_cloth.png"

const COLLIDER_BOTTOM_Y: float = -2.0

## 探索模式：同一套地形与景物，但不显示任何六边形网格。
@export var exploration_mode: bool = false

const COL_MOVE: Color = Color(0.36, 0.70, 0.98, 0.42)
const COL_QINGGONG: Color = Color(0.30, 0.90, 0.78, 0.48)
const COL_ATTACK_RANGE: Color = Color(0.96, 0.38, 0.30, 0.30)
const COL_ATTACK_TARGET: Color = Color(1.0, 0.26, 0.20, 0.92)
const COL_DESTRUCTIBLE: Color = Color(1.0, 0.72, 0.24, 0.82)
const COL_EFFECT: Color = Color(1.0, 0.58, 0.14, 0.80)

var _map_data: HexMapData = null
var _field: TerrainFieldBuilder = null

var _terrain_root: Node3D = null
var _colliders_root: Node3D = null
var _decor_root: Node3D = null
var _props_root: Node3D = null
var _path_preview_root: Node3D = null
var _displacement_preview_root: Node3D = null
var _facing_compass_root: Node3D = null
var _fx_debris_root: Node3D = null

var _terrain_mi: MeshInstance3D = null
var _water_mi: MeshInstance3D = null

var _terrain_mat: ShaderMaterial = null
var _water_mat: ShaderMaterial = null
var _rock_mat: ShaderMaterial = null
var _bark_mat: ShaderMaterial = null
var _leaf_mat: ShaderMaterial = null
var _leaf_dark_mat: ShaderMaterial = null
var _cloth_mat: ShaderMaterial = null
var _grass_mat: ShaderMaterial = null
var _wood_mat: StandardMaterial3D = null

var _ov_img: Image = null
var _ov_tex: ImageTexture = null
var _mask_img: Image = null
var _mask_tex: ImageTexture = null
var _ov_origin: Vector2i = Vector2i.ZERO
var _ov_size: Vector2i = Vector2i.ONE

var _ov_move: Dictionary = {}
var _ov_attack: Dictionary = {}
var _ov_effect: Dictionary = {}

var _tile_bodies: Dictionary = {}
var _prop_nodes: Dictionary = {}
var _texture_cache: Dictionary = {}

var _path_dot_mesh: SphereMesh = null
var _path_normal_mat: StandardMaterial3D = null
var _path_qinggong_mat: StandardMaterial3D = null
var _disp_dot_mat: StandardMaterial3D = null
var _facing_arrow_mesh: PrismMesh = null
var _facing_idle_mat: StandardMaterial3D = null
var _facing_active_mat: StandardMaterial3D = null
var _facing_arrows: Array[MeshInstance3D] = []
var _occluders: Array[Node3D] = []
var _occluder_fade: Dictionary = {}


func _ready() -> void:
	_terrain_root = _make_root("TerrainRoot")
	_colliders_root = _make_root("CollidersRoot")
	_decor_root = _make_root("DecorRoot")
	_props_root = _make_root("PropsRoot")
	_path_preview_root = _make_root("PathPreviewRoot")
	_displacement_preview_root = _make_root("DisplacementPreviewRoot")
	_fx_debris_root = _make_root("DebrisFXRoot")
	_create_materials()
	_create_preview_resources()
	_create_facing_compass()


## 树木挡在镜头与焦点（角色 / 战场中心）之间时，以抖动透明方式淡出，保证视线。
func _process(delta: float) -> void:
	if _occluders.is_empty():
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var rig: Node = cam.get_parent()
	if rig != null:
		rig = rig.get_parent()
	var focus: Vector3 = (rig as Node3D).global_position if rig is Node3D else Vector3.ZERO
	var cam_pos: Vector3 = cam.global_position
	var seg: Vector3 = focus - cam_pos
	var seg_len_sq: float = maxf(0.001, seg.length_squared())
	for i: int in range(_occluders.size() - 1, -1, -1):
		var tree: Node3D = _occluders[i]
		if not is_instance_valid(tree):
			_occluders.remove_at(i)
			continue
		var c: Vector3 = tree.global_position + Vector3(0.0, 1.3, 0.0)
		var t: float = clampf((c - cam_pos).dot(seg) / seg_len_sq, 0.0, 1.0)
		var dist: float = (cam_pos + seg * t).distance_to(c)
		var target: float = 0.78 if (t > 0.05 and t < 0.97 and dist < 2.0) else 0.0
		var cur: float = float(_occluder_fade.get(tree.get_instance_id(), 0.0))
		var nxt: float = move_toward(cur, target, delta * 3.0)
		if absf(nxt - cur) > 0.0001:
			_occluder_fade[tree.get_instance_id()] = nxt
			for child: Node in tree.get_children():
				if child is GeometryInstance3D:
					(child as GeometryInstance3D).set_instance_shader_parameter("occlusion_fade", nxt)


func _make_root(n: String) -> Node3D:
	var r: Node3D = Node3D.new()
	r.name = n
	add_child(r)
	return r


func _load_tex(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _texture_cache.has(path):
		return _texture_cache[path] as Texture2D
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path) as Texture2D
	if tex != null:
		_texture_cache[path] = tex
	return tex


func _make_shader_mat(path: String) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	if ResourceLoader.exists(path):
		mat.shader = load(path) as Shader
	return mat


func _create_materials() -> void:
	var tex_grass: Texture2D = _load_tex(TEX_GRASS_PATH)
	var tex_dirt: Texture2D = _load_tex(TEX_DIRT_PATH)
	var tex_rock: Texture2D = _load_tex(TEX_ROCK_PATH)

	_terrain_mat = _make_shader_mat(TERRAIN_SHADER_PATH)
	_terrain_mat.set_shader_parameter("tex_grass", tex_grass)
	_terrain_mat.set_shader_parameter("tex_dirt", tex_dirt)
	_terrain_mat.set_shader_parameter("tex_rock", tex_rock)

	_water_mat = _make_shader_mat(WATER_SHADER_PATH)
	_water_mat.set_shader_parameter("grid_alpha", 0.0)

	_rock_mat = _make_shader_mat(ROCK_SHADER_PATH)
	_rock_mat.set_shader_parameter("tex_rock", tex_rock)
	_rock_mat.set_shader_parameter("tex_moss", tex_grass)
	_rock_mat.set_shader_parameter("tex_scale", 0.9)

	_bark_mat = _make_shader_mat(ROCK_SHADER_PATH)
	_bark_mat.set_shader_parameter("tex_rock", tex_rock)
	_bark_mat.set_shader_parameter("tex_moss", tex_grass)
	_bark_mat.set_shader_parameter("tint", Color(0.62, 0.46, 0.34, 1.0))
	_bark_mat.set_shader_parameter("tex_scale", 2.2)
	_bark_mat.set_shader_parameter("moss_amount", 0.35)

	var tex_leaf: Texture2D = _load_tex(TEX_LEAF_PATH)
	_leaf_mat = _make_shader_mat(FOLIAGE_SHADER_PATH)
	_leaf_mat.set_shader_parameter("leaf_tex", tex_leaf)
	_leaf_mat.set_shader_parameter("tint", Color(1.0, 1.0, 0.95, 1.0))
	_leaf_dark_mat = _make_shader_mat(FOLIAGE_SHADER_PATH)
	_leaf_dark_mat.set_shader_parameter("leaf_tex", tex_leaf)
	_leaf_dark_mat.set_shader_parameter("tint", Color(0.80, 0.90, 0.78, 1.0))

	_cloth_mat = _make_shader_mat(CLOTH_SHADER_PATH)
	_cloth_mat.set_shader_parameter("cloth_tex", _load_tex(TEX_CLOTH_PATH))

	_grass_mat = _make_shader_mat(GRASS_SHADER_PATH)

	_wood_mat = StandardMaterial3D.new()
	_wood_mat.albedo_color = Color(0.40, 0.28, 0.18, 1.0)
	_wood_mat.roughness = 0.85


func build_map(map_data: HexMapData) -> void:
	_map_data = map_data
	_ov_move.clear()
	_ov_attack.clear()
	_ov_effect.clear()
	_clear_children(_terrain_root)
	_clear_children(_colliders_root)
	_clear_children(_decor_root)
	_clear_children(_props_root)
	_tile_bodies.clear()
	_prop_nodes.clear()
	_occluders.clear()
	_occluder_fade.clear()
	clear_path_preview()
	clear_displacement_preview()
	clear_facing_compass()
	clear_hover()
	clear_selected()

	if _map_data == null:
		return

	_field = TerrainFieldBuilder.new()
	_field.build(_map_data)
	_terrain_mat.set_shader_parameter("grid_alpha", 0.0 if exploration_mode else 0.16)
	_rebuild_surface_meshes()
	_setup_overlay_textures()

	for tile: HexTileData in _map_data.get_all_tiles():
		_spawn_tile_collider(tile)

	_spawn_grass()
	_spawn_decor()

	for prop: MapPropData in _map_data.get_all_intact_props():
		_spawn_prop_node(prop)


func _clear_children(n: Node) -> void:
	if n == null:
		return
	for child: Node in n.get_children():
		child.queue_free()


func _rebuild_surface_meshes() -> void:
	if _terrain_mi != null and is_instance_valid(_terrain_mi):
		_terrain_mi.queue_free()
	if _water_mi != null and is_instance_valid(_water_mi):
		_water_mi.queue_free()

	_terrain_mi = MeshInstance3D.new()
	_terrain_mi.name = "TerrainSurface"
	_terrain_mi.mesh = _field.build_terrain_mesh()
	_terrain_mi.material_override = _terrain_mat
	_terrain_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_terrain_root.add_child(_terrain_mi)

	var water_mesh: ArrayMesh = _field.build_water_mesh()
	_water_mi = null
	if water_mesh != null:
		_water_mi = MeshInstance3D.new()
		_water_mi.name = "RiverSurface"
		_water_mi.mesh = water_mesh
		_water_mi.material_override = _water_mat
		_water_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_terrain_root.add_child(_water_mi)


func _setup_overlay_textures() -> void:
	var first: bool = true
	var q_min: int = 0
	var q_max: int = 0
	var r_min: int = 0
	var r_max: int = 0
	for tile: HexTileData in _map_data.get_all_tiles():
		var c: Vector2i = tile.coord
		if first:
			q_min = c.x
			q_max = c.x
			r_min = c.y
			r_max = c.y
			first = false
		else:
			q_min = mini(q_min, c.x)
			q_max = maxi(q_max, c.x)
			r_min = mini(r_min, c.y)
			r_max = maxi(r_max, c.y)

	_ov_origin = Vector2i(q_min, r_min)
	_ov_size = Vector2i(q_max - q_min + 1, r_max - r_min + 1)
	_ov_img = Image.create(_ov_size.x, _ov_size.y, false, Image.FORMAT_RGBA8)
	_ov_img.fill(Color(0.0, 0.0, 0.0, 0.0))
	_ov_tex = ImageTexture.create_from_image(_ov_img)

	_mask_img = Image.create(_ov_size.x, _ov_size.y, false, Image.FORMAT_RGBA8)
	_refresh_mask_image()
	_mask_tex = ImageTexture.create_from_image(_mask_img)

	for mat: ShaderMaterial in [_terrain_mat, _water_mat]:
		mat.set_shader_parameter("overlay_tex", _ov_tex)
		mat.set_shader_parameter("mask_tex", _mask_tex)
		mat.set_shader_parameter("overlay_origin", Vector2(_ov_origin))
		mat.set_shader_parameter("overlay_size", Vector2(_ov_size))


func _refresh_mask_image() -> void:
	_mask_img.fill(Color(0.0, 0.0, 0.0, 0.0))
	for tile: HexTileData in _map_data.get_all_tiles():
		if tile.is_walkable():
			var p: Vector2i = tile.coord - _ov_origin
			_mask_img.set_pixel(p.x, p.y, Color(1.0, 1.0, 1.0, 1.0))


func _refresh_overlay_image() -> void:
	if _ov_img == null:
		return
	_ov_img.fill(Color(0.0, 0.0, 0.0, 0.0))
	for layer: Dictionary in [_ov_move, _ov_attack, _ov_effect]:
		for key: Variant in layer.keys():
			var c: Vector2i = key as Vector2i
			var p: Vector2i = c - _ov_origin
			if p.x < 0 or p.y < 0 or p.x >= _ov_size.x or p.y >= _ov_size.y:
				continue
			_ov_img.set_pixel(p.x, p.y, layer[key] as Color)
	_ov_tex.update(_ov_img)


func _spawn_tile_collider(tile: HexTileData) -> void:
	var world_xz: Vector3 = HexMath.axial_to_world(tile.coord, 0)
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "TileBody_%d_%d" % [tile.coord.x, tile.coord.y]
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector3(world_xz.x, 0.0, world_xz.z)
	body.set_meta(META_HEX_COORD, tile.coord)
	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = HexTileMeshBuilder.build_hex_collider_shape(HexMath.HEX_RADIUS, tile.get_surface_y(), COLLIDER_BOTTOM_Y)
	body.add_child(col)
	_colliders_root.add_child(body)
	_tile_bodies[tile.coord] = body


func _spawn_grass() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261211
	var transforms: Array[Transform3D] = _field.get_grass_transforms(rng, 0.40)
	if transforms.is_empty():
		return
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = ProceduralProps.build_grass_clump_mesh(rng)
	mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "GrassBlades"
	mmi.multimesh = mm
	mmi.material_override = _grass_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_decor_root.add_child(mmi)


func _spawn_decor() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 778899
	for p: Vector3 in _field.get_decor_points(rng, 18, 2):
		var tree: Node3D = ProceduralProps.build_tree(
			rng,
			rng.randf_range(1.7, 2.8),
			rng.randf_range(1.0, 1.5),
			_bark_mat,
			_leaf_dark_mat if rng.randf() < 0.5 else _leaf_mat,
			6,
			40
		)
		tree.position = p - Vector3(0.0, 0.05, 0.0)
		tree.rotation.y = rng.randf() * TAU
		_decor_root.add_child(tree)
		_occluders.append(tree)

	for p: Vector3 in _field.get_decor_points(rng, 14, 1):
		var rocks: Node3D = ProceduralProps.build_rock_cluster(rng, rng.randf_range(0.35, 0.8), _rock_mat)
		rocks.position = p
		_decor_root.add_child(rocks)


func _spawn_prop_node(prop: MapPropData) -> void:
	var tile: HexTileData = _map_data.get_tile(prop.coord)
	if tile == null or prop.prop_def == null:
		return

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(prop.id)

	var prop_root: Node3D = Node3D.new()
	prop_root.name = "Prop_%s" % prop.id
	prop_root.position = tile.get_world_center()

	var style: String = prop.prop_def.visual_style
	var label_h: float = 1.4

	if style == "ancient_banyan" or prop.prop_type == "ancient_tree":
		var big_tree: Node3D = ProceduralProps.build_tree(rng, 1.55, 1.25, _bark_mat, _leaf_mat, 10, 60)
		prop_root.add_child(big_tree)
		_occluders.append(big_tree)
		label_h = 3.2
	elif style == "waterside_tree":
		var small_tree: Node3D = ProceduralProps.build_tree(rng, 1.15, 0.85, _bark_mat, _leaf_mat, 6, 46)
		prop_root.add_child(small_tree)
		_occluders.append(small_tree)
		label_h = 2.4
	elif style == "battle_banner":
		var banner: Node3D = ProceduralProps.build_banner(_cloth_mat, _wood_mat)
		banner.rotation.y = deg_to_rad(-25.0)
		prop_root.add_child(banner)
		label_h = 2.3
	elif style == "moss_boulder":
		prop_root.add_child(ProceduralProps.build_rock_cluster(rng, 0.42, _rock_mat))
		label_h = 1.1
	else:
		var p_mat: StandardMaterial3D = StandardMaterial3D.new()
		p_mat.albedo_color = prop.prop_def.primary_color
		p_mat.roughness = 0.65
		var body_mesh: SphereMesh = SphereMesh.new()
		body_mesh.radius = 0.34
		body_mesh.height = 0.72
		var body_n: MeshInstance3D = MeshInstance3D.new()
		body_n.mesh = body_mesh
		body_n.material_override = p_mat
		body_n.position = Vector3(0.0, 0.34, 0.0)
		prop_root.add_child(body_n)
		label_h = 1.0

	var hp_lbl: Label3D = Label3D.new()
	hp_lbl.name = "PropHPLabel"
	hp_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hp_lbl.font_size = 22
	hp_lbl.outline_size = 7
	hp_lbl.outline_modulate = Color(0.05, 0.06, 0.08, 0.92)
	hp_lbl.pixel_size = 0.007
	hp_lbl.position = Vector3(0.0, label_h, 0.0)
	hp_lbl.text = prop.get_display_name()
	hp_lbl.modulate = Color(1.0, 0.82, 0.48)
	hp_lbl.visible = false
	prop_root.add_child(hp_lbl)

	_props_root.add_child(prop_root)
	_prop_nodes[prop.coord] = prop_root


## 巨岩被击碎后：重建该格碰撞体与整张连续地表。
func rebuild_single_tile(coord: Vector2i) -> void:
	if _map_data == null or not _map_data.has_tile(coord):
		return
	if _tile_bodies.has(coord):
		var old_body: Node3D = _tile_bodies[coord] as Node3D
		if is_instance_valid(old_body):
			old_body.queue_free()
		_tile_bodies.erase(coord)
	var tile: HexTileData = _map_data.get_tile(coord)
	if tile != null:
		_spawn_tile_collider(tile)
	_field.build(_map_data)
	_rebuild_surface_meshes()
	_refresh_mask_image()
	_mask_tex.update(_mask_img)


func get_field() -> TerrainFieldBuilder:
	return _field


func refresh_prop_visual(coord: Vector2i) -> void:
	if _map_data == null:
		return
	var prop: MapPropData = _map_data.get_prop_at(coord)
	if prop == null:
		if _prop_nodes.has(coord):
			var old_n: Node3D = _prop_nodes[coord] as Node3D
			if is_instance_valid(old_n):
				old_n.queue_free()
			_prop_nodes.erase(coord)
		return
	if _prop_nodes.has(coord):
		var prop_node: Node3D = _prop_nodes[coord] as Node3D
		var lbl: Label3D = prop_node.get_node_or_null("PropHPLabel") as Label3D
		if lbl != null:
			lbl.text = "%s %d/%d" % [prop.get_display_name(), prop.hp, prop.max_hp]
			lbl.visible = prop.hp < prop.max_hp


func animate_destruction(coord: Vector2i, effect_kind: String, strike_dir: int) -> void:
	var tile: HexTileData = _map_data.get_tile(coord) if _map_data != null else null
	var world_pos: Vector3 = tile.get_world_center() if tile != null else HexMath.axial_to_world(coord, 0)

	if effect_kind == PropDefinition.EFFECT_TOPPLE_CRUSH and _prop_nodes.has(coord):
		var tree_node: Node3D = _prop_nodes[coord] as Node3D
		if is_instance_valid(tree_node):
			tree_node.rotation.y = HexMath.direction_to_yaw(strike_dir)
			var dur: float = 0.42
			var elapsed: float = 0.0
			while elapsed < dur:
				await get_tree().process_frame
				elapsed += get_process_delta_time()
				var t: float = clampf(elapsed / dur, 0.0, 1.0)
				tree_node.rotation_degrees.x = lerpf(0.0, 84.0, t * t)
			await _play_shatter_debris_fx(world_pos + HexMath.axial_to_world(HexMath.DIRECTIONS[posmod(strike_dir, 6)], 0) * 0.8 + Vector3(0.0, 0.3, 0.0), Color(0.38, 0.52, 0.24))
			tree_node.queue_free()
		_prop_nodes.erase(coord)
		return

	if effect_kind == PropDefinition.EFFECT_EXPLODE_AOE:
		if _prop_nodes.has(coord):
			var jar_node: Node3D = _prop_nodes[coord] as Node3D
			if is_instance_valid(jar_node):
				jar_node.queue_free()
			_prop_nodes.erase(coord)
		await _play_explosion_fx(world_pos + Vector3(0.0, 0.45, 0.0))
		return

	if effect_kind == "wall_collapse":
		rebuild_single_tile(coord)
		await _play_shatter_debris_fx(world_pos + Vector3(0.0, 0.4, 0.0), Color(0.50, 0.49, 0.44))
		return

	if _prop_nodes.has(coord):
		var p_node: Node3D = _prop_nodes[coord] as Node3D
		if is_instance_valid(p_node):
			p_node.queue_free()
		_prop_nodes.erase(coord)
	await _play_shatter_debris_fx(world_pos + Vector3(0.0, 0.4, 0.0), Color(0.52, 0.48, 0.42))


# ==================== 战术高亮（由地形着色器绘制） ====================

func show_move_range(reachable_entries: Dictionary) -> void:
	_ov_move.clear()
	for key: Variant in reachable_entries.keys():
		var coord: Vector2i = key as Vector2i
		var entry: ReachableTileEntry = reachable_entries[coord] as ReachableTileEntry
		if entry == null or not entry.can_stop:
			continue
		_ov_move[coord] = COL_QINGGONG if entry.used_qinggong else COL_MOVE
	_refresh_overlay_image()


func clear_move_range() -> void:
	if _ov_move.is_empty():
		return
	_ov_move.clear()
	_refresh_overlay_image()


func show_attack_targets(
	attackable_coords: Array[Vector2i],
	enemy_coords: Array[Vector2i],
	destructible_coords: Array[Vector2i] = []
) -> void:
	_ov_attack.clear()
	for c: Vector2i in attackable_coords:
		_ov_attack[c] = COL_ATTACK_RANGE
	for c: Vector2i in destructible_coords:
		_ov_attack[c] = COL_DESTRUCTIBLE
	for c: Vector2i in enemy_coords:
		_ov_attack[c] = COL_ATTACK_TARGET
	_refresh_overlay_image()


func clear_attack_targets() -> void:
	if _ov_attack.is_empty():
		return
	_ov_attack.clear()
	_refresh_overlay_image()


func set_hovered_coord(coord: Vector2i) -> void:
	for mat: ShaderMaterial in [_terrain_mat, _water_mat]:
		mat.set_shader_parameter("hover_axial", Vector2(coord))
		mat.set_shader_parameter("hover_on", 1.0)


func clear_hover() -> void:
	for mat: ShaderMaterial in [_terrain_mat, _water_mat]:
		if mat != null:
			mat.set_shader_parameter("hover_on", 0.0)


func set_selected_coord(coord: Vector2i) -> void:
	for mat: ShaderMaterial in [_terrain_mat, _water_mat]:
		mat.set_shader_parameter("selected_axial", Vector2(coord))
		mat.set_shader_parameter("selected_on", 1.0)


func clear_selected() -> void:
	for mat: ShaderMaterial in [_terrain_mat, _water_mat]:
		if mat != null:
			mat.set_shader_parameter("selected_on", 0.0)


# ==================== 路径 / 位移 / 朝向 3D 预览 ====================

func show_path_preview(steps: Array[MoveStep], map_data: HexMapData) -> void:
	clear_path_preview()
	if map_data == null or steps.is_empty():
		return
	for step: MoveStep in steps:
		var from_tile: HexTileData = map_data.get_tile(step.from_coord)
		var to_tile: HexTileData = map_data.get_tile(step.to_coord)
		if from_tile == null or to_tile == null:
			continue
		var start_pos: Vector3 = from_tile.get_world_center() + Vector3(0.0, 0.14, 0.0)
		var end_pos: Vector3 = to_tile.get_world_center() + Vector3(0.0, 0.14, 0.0)
		var peak_y: float = step.peak_height_y + 0.14
		var ctrl_y: float = 2.0 * peak_y - 0.5 * (start_pos.y + end_pos.y)
		var ctrl_pos: Vector3 = Vector3((start_pos.x + end_pos.x) * 0.5, ctrl_y, (start_pos.z + end_pos.z) * 0.5)
		var samples: int = 12 if step.is_qinggong_leap else 6
		var dot_mat: StandardMaterial3D = _path_qinggong_mat if step.is_qinggong_leap else _path_normal_mat
		for s: int in range(1, samples + 1):
			var t: float = float(s) / float(samples)
			var inv: float = 1.0 - t
			var dot: MeshInstance3D = MeshInstance3D.new()
			dot.mesh = _path_dot_mesh
			dot.material_override = dot_mat
			dot.position = (inv * inv) * start_pos + (2.0 * inv * t) * ctrl_pos + (t * t) * end_pos
			dot.scale = Vector3.ONE * (1.25 if s == samples else (0.95 if step.is_qinggong_leap else 0.72))
			dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_path_preview_root.add_child(dot)


func clear_path_preview() -> void:
	_clear_children(_path_preview_root)


func show_displacement_preview(disp: DisplacementResult, map_data: HexMapData) -> void:
	clear_displacement_preview()
	if disp == null or not disp.triggered or map_data == null:
		return
	var chain: Array[Vector2i] = [disp.start_coord]
	for c: Vector2i in disp.path_coords:
		chain.append(c)
	if disp.hit_wall or disp.hit_prop != null:
		chain.append(disp.wall_coord)
	elif disp.hit_unit != null:
		chain.append(disp.hit_unit.coord)

	for i: int in range(chain.size() - 1):
		var a_tile: HexTileData = map_data.get_tile(chain[i])
		var b_tile: HexTileData = map_data.get_tile(chain[i + 1])
		if a_tile == null or b_tile == null:
			continue
		var a_pos: Vector3 = a_tile.get_world_center() + Vector3(0.0, 0.42, 0.0)
		var b_pos: Vector3 = b_tile.get_world_center() + Vector3(0.0, 0.42, 0.0)
		for s: int in range(1, 7):
			var t: float = float(s) / 6.0
			var dot: MeshInstance3D = MeshInstance3D.new()
			dot.mesh = _path_dot_mesh
			dot.material_override = _disp_dot_mat
			dot.position = a_pos.lerp(b_pos, t) + Vector3(0.0, sin(t * PI) * 0.28, 0.0)
			dot.scale = Vector3.ONE * (1.2 if s == 6 else 0.85)
			dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_displacement_preview_root.add_child(dot)

	var impact_coord: Vector2i = disp.final_coord
	if disp.hit_cliff:
		impact_coord = disp.cliff_coord
	elif disp.hit_wall or disp.hit_prop != null:
		impact_coord = disp.wall_coord
	elif disp.hit_unit != null:
		impact_coord = disp.hit_unit.coord
	_ov_effect.clear()
	_ov_effect[impact_coord] = COL_EFFECT
	_refresh_overlay_image()


func show_effect_area_preview(coords: Array[Vector2i], _map_data_in: HexMapData) -> void:
	clear_displacement_preview()
	for c: Vector2i in coords:
		_ov_effect[c] = COL_EFFECT
	_refresh_overlay_image()


func clear_displacement_preview() -> void:
	_clear_children(_displacement_preview_root)
	if not _ov_effect.is_empty():
		_ov_effect.clear()
		_refresh_overlay_image()


func show_facing_compass(center_world_pos: Vector3, highlighted_dir: int) -> void:
	if _facing_compass_root == null:
		return
	_facing_compass_root.position = center_world_pos + Vector3(0.0, 0.10, 0.0)
	_facing_compass_root.visible = true
	var wrapped: int = posmod(highlighted_dir, 6)
	for i: int in range(_facing_arrows.size()):
		var arrow: MeshInstance3D = _facing_arrows[i]
		var is_hl: bool = (i == wrapped)
		arrow.material_override = _facing_active_mat if is_hl else _facing_idle_mat
		arrow.scale = Vector3.ONE * (1.35 if is_hl else 0.92)


func clear_facing_compass() -> void:
	if _facing_compass_root != null:
		_facing_compass_root.visible = false


func _create_preview_resources() -> void:
	_path_dot_mesh = SphereMesh.new()
	_path_dot_mesh.radius = 0.07
	_path_dot_mesh.height = 0.14
	_path_dot_mesh.radial_segments = 10
	_path_dot_mesh.rings = 6

	_path_normal_mat = _make_glow_mat(Color(1.0, 0.94, 0.70, 0.95), 1.4)
	_path_qinggong_mat = _make_glow_mat(Color(0.55, 0.98, 0.88, 0.98), 1.8)
	_disp_dot_mat = _make_glow_mat(Color(1.0, 0.62, 0.18, 0.98), 2.0)


func _make_glow_mat(c: Color, energy: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = Color(c.r, c.g, c.b)
	m.emission_energy_multiplier = energy
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _create_facing_compass() -> void:
	_facing_compass_root = Node3D.new()
	_facing_compass_root.name = "FacingCompass"
	_facing_compass_root.visible = false
	add_child(_facing_compass_root)

	_facing_arrow_mesh = PrismMesh.new()
	_facing_arrow_mesh.size = Vector3(0.34, 0.40, 0.06)
	_facing_idle_mat = _make_glow_mat(Color(0.95, 0.92, 0.84, 0.55), 0.4)
	_facing_active_mat = _make_glow_mat(Color(1.0, 0.84, 0.30, 0.98), 1.9)

	_facing_arrows.clear()
	for i: int in range(6):
		var dir_offset: Vector3 = HexMath.axial_to_world(HexMath.DIRECTIONS[i], 0).normalized()
		var holder: Node3D = Node3D.new()
		holder.position = dir_offset * 1.0
		holder.rotation.y = HexMath.direction_to_yaw(i)
		var arrow: MeshInstance3D = MeshInstance3D.new()
		arrow.mesh = _facing_arrow_mesh
		arrow.material_override = _facing_idle_mat
		arrow.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(arrow)
		_facing_compass_root.add_child(holder)
		_facing_arrows.append(arrow)


func _play_explosion_fx(center: Vector3) -> void:
	var sphere: MeshInstance3D = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	var mat: StandardMaterial3D = _make_glow_mat(Color(1.0, 0.45, 0.12, 0.78), 2.5)
	sphere.mesh = sm
	sphere.material_override = mat
	sphere.position = center
	sphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fx_debris_root.add_child(sphere)
	var dur: float = 0.32
	var elapsed: float = 0.0
	while elapsed < dur:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		var t: float = clampf(elapsed / dur, 0.0, 1.0)
		sphere.scale = Vector3.ONE * lerpf(0.35, 2.45, 1.0 - pow(1.0 - t, 2.0))
		mat.albedo_color.a = lerpf(0.80, 0.0, t)
	sphere.queue_free()


func _play_shatter_debris_fx(center: Vector3, color: Color) -> void:
	var pieces: Array[MeshInstance3D] = []
	var vels: Array[Vector3] = []
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	var cube: BoxMesh = BoxMesh.new()
	cube.size = Vector3(0.16, 0.16, 0.16)
	for i: int in range(8):
		var angle: float = float(i) * (TAU / 8.0)
		var p: MeshInstance3D = MeshInstance3D.new()
		p.mesh = cube
		p.material_override = mat
		p.position = center
		_fx_debris_root.add_child(p)
		pieces.append(p)
		vels.append(Vector3(cos(angle) * 2.2, 3.0 + float(i % 3) * 0.7, sin(angle) * 2.2))
	var dur: float = 0.40
	var elapsed: float = 0.0
	while elapsed < dur:
		await get_tree().process_frame
		var dt: float = get_process_delta_time()
		elapsed += dt
		var t: float = clampf(elapsed / dur, 0.0, 1.0)
		for i: int in range(pieces.size()):
			vels[i].y -= 13.0 * dt
			pieces[i].position += vels[i] * dt
			pieces[i].rotation += Vector3(5.0, 6.0, 4.0) * dt
			pieces[i].scale = Vector3.ONE * lerpf(1.0, 0.15, t)
	for p: MeshInstance3D in pieces:
		p.queue_free()
