class_name ScrollExploreScene
extends Node2D

## 2.5D 国风手绘厚涂纵向长卷自由探索主场景：
## - 底层长卷手绘贴图 + 动态水波多边形 + 原生 Y-Sort 前景遮挡切片（屋檐/木桥栏杆/古松）
## - 八向移动 / Shift 疾行 / 鼠标左键点击地面前往 / 同伴足迹队列平滑跟随
## - 山门传送门 0.35s 水墨淡入淡出无缝切图 + Tab 切换领队 + C/I 全屏 MenuHub + F 遇敌切入战棋

const SCROLL_MAPS_JSON: String = "res://data/maps/scroll_maps.json"
const UNITS_JSON_PATH: String = "res://data/units/units_mvp1.json"
const SKILLS_JSON_PATH: String = "res://data/skills/skills_mvp1.json"
const INNER_ARTS_JSON_PATH: String = "res://data/inner_arts/inner_arts_mvp1.json"
const EQUIPMENT_JSON_PATH: String = "res://data/items/equipment_mvp1.json"
const MENU_HUB_SCENE_PATH: String = "res://scenes/ui/menu_hub.tscn"
const WATER_SHADER_PATH: String = "res://assets/shaders/scroll_water_2d.gdshader"
const DOF_SHADER_PATH: String = "res://assets/shaders/tilt_shift_dof_2d.gdshader"
const FONT_REGULAR_PATH: String = "res://assets/fonts/LXGWWenKai-Regular.ttf"
const FONT_BOLD_PATH: String = "res://assets/fonts/LXGWWenKai-Bold.ttf"

const WALK_SPEED: float = 250.0
const RUN_SPEED: float = 420.0
const TRAIL_SPACING: float = 16.0
const FOLLOW_GAP: int = 5
const CLICK_ARRIVE_EPS: float = 10.0
const PORTAL_COOLDOWN_SEC: float = 0.85
const FADE_DURATION_SEC: float = 0.35

# 宋韵宣纸色板（遵守 wuxia-ui-design）
const COL_PAPER: Color = Color(0.957, 0.937, 0.894, 0.94)
const COL_PAPER_HOVER: Color = Color(0.985, 0.968, 0.930, 0.98)
const COL_PAPER_ACTIVE: Color = Color(0.929, 0.902, 0.839, 0.98)
const COL_INK: Color = Color(0.137, 0.122, 0.106, 1.0)
const COL_INK_SUB: Color = Color(0.431, 0.396, 0.353, 1.0)
const COL_INK_LINE: Color = Color(0.137, 0.122, 0.106, 0.20)
const COL_CINNABAR: Color = Color(0.659, 0.196, 0.157, 1.0)
const COL_GOLD_RIPPLE: Color = Color(0.93, 0.78, 0.42, 1.0)

@onready var _map_sprite: Sprite2D = $MapSprite as Sprite2D
@onready var _water_root: Node2D = $WaterRoot as Node2D
@onready var _click_fx_root: Node2D = $ClickFxRoot as Node2D
@onready var _y_sort_root: Node2D = $YSortRoot as Node2D
@onready var _atmosphere_root: Node2D = $AtmosphereRoot as Node2D
@onready var _camera: Camera2D = $Camera2D as Camera2D
@onready var _dof_rect: ColorRect = $TiltShiftLayer/DofRect as ColorRect
@onready var _hud_root: Control = $HUDLayer/HudRoot as Control
@onready var _fade_rect: ColorRect = $TransitionLayer/FadeRect as ColorRect
@onready var _banner_label: Label = $TransitionLayer/BannerLabel as Label
@onready var _menu_layer: CanvasLayer = $MenuLayer as CanvasLayer

var _maps_catalog: Dictionary = {}
var _current_map: ScrollMapData = null
var _units_all: Array[UnitData] = []
var _units_by_id: Dictionary = {}
var _party_units: Array[UnitData] = []
var _party_actors: Array[ScrollActor2D] = []
var _leader_index: int = 0
var _encounter_entries: Array[Dictionary] = []
var _near_encounter: Dictionary = {}

var _trail: Array[Vector2] = []
var _move_target: Vector2 = Vector2.ZERO
var _has_move_target: bool = false
var _click_ripples: Array[Dictionary] = []

var _lantern_nodes: Array[Dictionary] = []
var _lantern_glow_tex: Texture2D = null
var _leaf_tex: Texture2D = null
var _water_material: ShaderMaterial = null
var _dof_material: ShaderMaterial = null
var _dof_enabled: bool = true

var _zoom_level: float = 1.32
var _min_zoom: float = 1.0
var _max_zoom: float = 2.0
var _is_transitioning: bool = false
var _portal_cooldown: float = 0.0
var _elapsed: float = 0.0

var _font_regular: Font = null
var _font_bold: Font = null
var _hud_portrait: TextureRect = null
var _hud_area_label: Label = null
var _hud_leader_label: Label = null
var _hud_dof_btn: Button = null
var _hud_prompt_panel: PanelContainer = null
var _hud_prompt_label: Label = null
var _nav_buttons: Array[Dictionary] = []
var _menu_hub: MenuHub = null


func _ready() -> void:
	_load_fonts()
	_prepare_shaders()
	_load_game_data()
	_build_hud()
	_setup_menu_hub()

	get_viewport().size_changed.connect(_update_camera_zoom_bounds)

	var catalog: Dictionary = ScrollMapData.load_catalog(SCROLL_MAPS_JSON)
	_maps_catalog = catalog.get("maps", {}) as Dictionary
	var default_id: String = String(catalog.get("default_map_id", "forest"))
	if _maps_catalog.has(default_id):
		var start_map: ScrollMapData = _maps_catalog[default_id] as ScrollMapData
		_load_scroll_map(start_map, start_map.default_spawn)
	else:
		push_error("ScrollExploreScene: 未在 scroll_maps.json 中找到默认地图 -> %s" % default_id)


func _load_fonts() -> void:
	if ResourceLoader.exists(FONT_REGULAR_PATH):
		_font_regular = load(FONT_REGULAR_PATH) as Font
	if ResourceLoader.exists(FONT_BOLD_PATH):
		_font_bold = load(FONT_BOLD_PATH) as Font
	if _font_bold == null:
		_font_bold = _font_regular


func _prepare_shaders() -> void:
	if ResourceLoader.exists(WATER_SHADER_PATH):
		var ws: Shader = load(WATER_SHADER_PATH) as Shader
		if ws != null:
			_water_material = ShaderMaterial.new()
			_water_material.shader = ws

	if ResourceLoader.exists(DOF_SHADER_PATH):
		var ds: Shader = load(DOF_SHADER_PATH) as Shader
		if ds != null:
			_dof_material = ShaderMaterial.new()
			_dof_material.shader = ds
			_dof_material.set_shader_parameter("enabled", 1.0)
			_dof_rect.material = _dof_material


func _load_game_data() -> void:
	_units_all = UnitData.load_units_from_json(UNITS_JSON_PATH)
	_units_by_id.clear()
	_party_units.clear()

	# 保证默认领队为 player_zhaolingxi，其余玩家角色按顺序作为同伴
	var preferred_order: Array[String] = ["player_zhaolingxi", "player_linfeng", "player_tieshan"]
	for u: UnitData in _units_all:
		_units_by_id[u.id] = u
	for pid: String in preferred_order:
		if _units_by_id.has(pid):
			_party_units.append(_units_by_id[pid] as UnitData)
	for u: UnitData in _units_all:
		if u.is_player() and not _party_units.has(u):
			_party_units.append(u)


func _setup_menu_hub() -> void:
	if not ResourceLoader.exists(MENU_HUB_SCENE_PATH):
		return
	var packed: PackedScene = load(MENU_HUB_SCENE_PATH) as PackedScene
	if packed == null:
		return
	var inst: Node = packed.instantiate()
	if not (inst is MenuHub):
		inst.queue_free()
		return
	_menu_hub = inst as MenuHub
	_menu_hub.visible = false
	_menu_layer.add_child(_menu_hub)

	var skills: Dictionary = SkillData.load_skills_from_json(SKILLS_JSON_PATH)
	var inner_arts: Dictionary = InnerArtData.load_from_json(INNER_ARTS_JSON_PATH)
	var eq_bundle: Dictionary = ItemData.load_equipment_file(EQUIPMENT_JSON_PATH)
	var items_registry: Dictionary = eq_bundle.get("items", {}) as Dictionary
	var inventory: PartyInventory = PartyInventory.new()
	var raw_bp: Variant = eq_bundle.get("initial_backpack", [])
	if raw_bp is Array:
		var initial_ids: Array[String] = []
		for item_var: Variant in (raw_bp as Array):
			initial_ids.append(String(item_var))
		inventory.initialize(initial_ids)

	for u: UnitData in _units_all:
		u.recalculate_stats(inner_arts, items_registry, true)

	_menu_hub.setup_context(_units_all, inner_arts, skills, items_registry, inventory)


# ==================== 长卷地图加载与图层构建 ====================

func _load_scroll_map(map_data: ScrollMapData, spawn_norm: Vector2) -> void:
	_current_map = map_data
	_has_move_target = false
	_near_encounter = {}
	_click_ripples.clear()
	_click_fx_root.queue_redraw()
	_portal_cooldown = PORTAL_COOLDOWN_SEC

	_clear_children(_water_root)
	_clear_children(_y_sort_root)
	_clear_children(_atmosphere_root)
	_party_actors.clear()
	_encounter_entries.clear()
	_lantern_nodes.clear()

	# 1. 底层手绘长卷贴图
	var map_tex: Texture2D = null
	if ResourceLoader.exists(map_data.texture_path):
		map_tex = load(map_data.texture_path) as Texture2D
	_map_sprite.texture = map_tex
	_map_sprite.centered = false
	_map_sprite.position = Vector2.ZERO
	var tex_scale_for_poly: Vector2 = Vector2.ONE
	if map_tex != null:
		var tex_sz: Vector2 = map_tex.get_size()
		if tex_sz.x > 0.0 and tex_sz.y > 0.0:
			_map_sprite.scale = Vector2(map_data.design_size.x / tex_sz.x, map_data.design_size.y / tex_sz.y)
			tex_scale_for_poly = Vector2(tex_sz.x / map_data.design_size.x, tex_sz.y / map_data.design_size.y)

	# 2. 水波层（复用原画纹理 + 2D 动态水波着色器）
	if map_tex != null:
		for water_norm: PackedVector2Array in map_data.water_polygons:
			var world_poly: PackedVector2Array = map_data.polygon_norm_to_world(water_norm)
			if world_poly.size() < 3:
				continue
			var wp: Polygon2D = Polygon2D.new()
			wp.polygon = world_poly
			wp.texture = map_tex
			wp.texture_scale = tex_scale_for_poly
			if _water_material != null:
				wp.material = _water_material
			_water_root.add_child(wp)

	# 3. Y-Sort 前景遮挡切片（屋檐 / 木桥栏杆 / 古松）
	_y_sort_root.y_sort_enabled = true
	if map_tex != null:
		for occ: Dictionary in map_data.occluders:
			var occ_norm_poly: PackedVector2Array = occ.get("polygon", PackedVector2Array()) as PackedVector2Array
			if occ_norm_poly.size() < 3:
				continue
			var thresh_y: float = float(occ.get("threshold_y", 0.5)) * map_data.design_size.y
			var local_poly: PackedVector2Array = PackedVector2Array()
			local_poly.resize(occ_norm_poly.size())
			for i: int in range(occ_norm_poly.size()):
				var wp_pt: Vector2 = map_data.norm_to_world(occ_norm_poly[i])
				local_poly[i] = Vector2(wp_pt.x, wp_pt.y - thresh_y)

			var occ_node: Polygon2D = Polygon2D.new()
			occ_node.name = "Occ_%s" % String(occ.get("id", "slice"))
			occ_node.position = Vector2(0.0, thresh_y)
			occ_node.polygon = local_poly
			occ_node.texture = map_tex
			occ_node.texture_scale = tex_scale_for_poly
			occ_node.texture_offset = Vector2(0.0, thresh_y)
			_y_sort_root.add_child(occ_node)

	# 4. 生成玩家队伍角色与遇敌 NPC
	_spawn_party(spawn_norm)
	_spawn_encounters(map_data)

	# 5. 氛围层：灯笼暖橙呼吸光晕 + 林间落叶粒子
	_build_atmosphere(map_data)

	# 6. 配置 Camera2D 严格地图边界与自适应缩放
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = int(map_data.design_size.x)
	_camera.limit_bottom = int(map_data.design_size.y)
	_update_camera_zoom_bounds()

	var leader: ScrollActor2D = _get_leader()
	if leader != null:
		_camera.global_position = leader.global_position
		_camera.reset_smoothing()

	_refresh_hud_header()
	_refresh_nav_highlight()


func _spawn_party(spawn_norm: Vector2) -> void:
	var spawn_world: Vector2 = _current_map.norm_to_world(spawn_norm)
	for i: int in range(_party_units.size()):
		var u: UnitData = _party_units[i]
		var actor: ScrollActor2D = ScrollActor2D.new()
		actor.name = "Party_%s" % u.id
		actor.setup(u, false, "back")
		var offset: Vector2 = Vector2(0.0, 0.0)
		if i > 0:
			var side: float = -1.0 if (i % 2 == 1) else 1.0
			offset = Vector2(side * 34.0 * float(i), 38.0 * float(i))
		var cand_world: Vector2 = spawn_world + offset
		var cand_norm: Vector2 = _current_map.world_to_norm(cand_world)
		if not _current_map.is_point_walkable(cand_norm):
			cand_world = spawn_world
		actor.position = cand_world
		_y_sort_root.add_child(actor)
		_party_actors.append(actor)

	_leader_index = clampi(_leader_index, 0, maxi(_party_actors.size() - 1, 0))
	_reset_trail_to_leader()


func _spawn_encounters(map_data: ScrollMapData) -> void:
	for enc: Dictionary in map_data.encounters:
		var uid: String = String(enc.get("unit_id", ""))
		if not _units_by_id.has(uid):
			continue
		var u: UnitData = _units_by_id[uid] as UnitData
		var actor: ScrollActor2D = ScrollActor2D.new()
		actor.name = "Encounter_%s" % uid
		actor.setup(u, true, "front")
		var pos_norm: Vector2 = enc.get("pos", Vector2(0.5, 0.5)) as Vector2
		actor.position = map_data.norm_to_world(pos_norm)
		_y_sort_root.add_child(actor)

		var entry: Dictionary = {
			"actor": actor,
			"unit_data": u,
			"pos_norm": pos_norm,
			"trigger_radius": float(enc.get("trigger_radius", 0.075)),
			"battle_scene": String(enc.get("battle_scene", "res://scenes/battle/battle_map.tscn")),
		}
		_encounter_entries.append(entry)


func _build_atmosphere(map_data: ScrollMapData) -> void:
	var glow_tex: Texture2D = _get_lantern_glow_texture()
	var add_mat: CanvasItemMaterial = CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	for i: int in range(map_data.lanterns.size()):
		var lan: Dictionary = map_data.lanterns[i]
		var pos_norm: Vector2 = lan.get("pos", Vector2(0.5, 0.5)) as Vector2
		var radius: float = float(lan.get("radius", 110.0))
		var glow: Sprite2D = Sprite2D.new()
		glow.name = "LanternGlow_%d" % i
		glow.texture = glow_tex
		glow.material = add_mat
		glow.position = map_data.norm_to_world(pos_norm)
		var base_scale: float = (radius * 2.5) / maxf(float(glow_tex.get_width()), 1.0)
		glow.scale = Vector2(base_scale, base_scale)
		glow.modulate = Color(1.0, 0.64, 0.28, 0.68)
		_atmosphere_root.add_child(glow)
		_lantern_nodes.append({
			"node": glow,
			"base_scale": base_scale,
			"phase": float(i) * 1.73,
		})

	# 轻量暖色林间落叶粒子
	var leaves: CPUParticles2D = CPUParticles2D.new()
	leaves.name = "DriftingLeaves"
	leaves.texture = _get_leaf_texture()
	leaves.position = Vector2(map_data.design_size.x * 0.5, map_data.design_size.y * 0.45)
	leaves.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	leaves.emission_rect_extents = Vector2(map_data.design_size.x * 0.52, map_data.design_size.y * 0.52)
	leaves.amount = 26
	leaves.lifetime = 9.5
	leaves.preprocess = 4.0
	leaves.direction = Vector2(0.45, 1.0).normalized()
	leaves.spread = 28.0
	leaves.gravity = Vector2(10.0, 16.0)
	leaves.initial_velocity_min = 16.0
	leaves.initial_velocity_max = 36.0
	leaves.angular_velocity_min = -42.0
	leaves.angular_velocity_max = 42.0
	leaves.scale_amount_min = 0.55
	leaves.scale_amount_max = 1.05

	var grad: Gradient = Gradient.new()
	grad.set_offset(0, 0.0)
	grad.set_color(0, Color(0.95, 0.78, 0.44, 0.0))
	grad.add_point(0.18, Color(0.93, 0.72, 0.36, 0.72))
	grad.add_point(0.80, Color(0.82, 0.50, 0.24, 0.66))
	grad.set_offset(grad.get_point_count() - 1, 1.0)
	grad.set_color(grad.get_point_count() - 1, Color(0.75, 0.42, 0.20, 0.0))
	leaves.color_ramp = grad
	_atmosphere_root.add_child(leaves)


# ==================== 输入、移动、足迹跟随与切图 ====================

func _unhandled_input(event: InputEvent) -> void:
	if _is_transitioning:
		return

	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo:
			if _menu_hub != null and _menu_hub.visible:
				if k.keycode == KEY_ESCAPE or k.keycode == KEY_C or k.keycode == KEY_I:
					_menu_hub.close_menu()
				return
			if k.keycode == KEY_C:
				_open_menu_hub(MenuHub.TabIndex.CHARACTER)
				return
			elif k.keycode == KEY_I:
				_open_menu_hub(MenuHub.TabIndex.INNER_ARTS)
				return
			elif k.keycode == KEY_TAB:
				_cycle_leader()
				return
			elif k.keycode == KEY_F and not _near_encounter.is_empty():
				var battle_path: String = String(_near_encounter.get("battle_scene", "res://scenes/battle/battle_map.tscn"))
				if ResourceLoader.exists(battle_path):
					get_tree().change_scene_to_file(battle_path)
				return

	if _menu_hub != null and _menu_hub.visible:
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if not mb.pressed:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_handle_ground_click(get_global_mouse_position())
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_adjust_zoom(0.10)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_adjust_zoom(-0.10)


func _handle_ground_click(world_pos: Vector2) -> void:
	if _current_map == null:
		return
	var norm_pos: Vector2 = _current_map.world_to_norm(world_pos)
	if not _current_map.is_point_walkable(norm_pos):
		return
	_move_target = world_pos
	_has_move_target = true
	_click_ripples.append({
		"pos": world_pos,
		"age": 0.0,
		"duration": 0.55,
	})


func _process(delta: float) -> void:
	_elapsed += delta
	_update_lanterns()
	_update_click_ripples(delta)

	if _portal_cooldown > 0.0:
		_portal_cooldown = maxf(0.0, _portal_cooldown - delta)

	if _current_map == null or _is_transitioning:
		return
	if _menu_hub != null and _menu_hub.visible:
		return

	var leader: ScrollActor2D = _get_leader()
	if leader == null:
		return

	# 1. 读取键盘八向输入或左键点击目标
	var move_dir: Vector2 = Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		move_dir.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		move_dir.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		move_dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		move_dir.x += 1.0

	if move_dir != Vector2.ZERO:
		move_dir = move_dir.normalized()
		_has_move_target = false
	elif _has_move_target:
		var to_target: Vector2 = _move_target - leader.position
		if to_target.length() <= CLICK_ARRIVE_EPS:
			_has_move_target = false
		else:
			move_dir = to_target.normalized()

	var is_running: bool = Input.is_key_pressed(KEY_SHIFT)
	var is_moving: bool = false
	if move_dir != Vector2.ZERO:
		var spd: float = RUN_SPEED if is_running else WALK_SPEED
		var cur_world: Vector2 = leader.position
		var next_world: Vector2 = cur_world + move_dir * spd * delta
		if _has_move_target and cur_world.distance_to(_move_target) < spd * delta:
			next_world = _move_target

		var cur_norm: Vector2 = _current_map.world_to_norm(cur_world)
		var next_norm: Vector2 = _current_map.world_to_norm(next_world)
		var slid_norm: Vector2 = _current_map.slide_move(cur_norm, next_norm)
		var resolved_world: Vector2 = _current_map.norm_to_world(slid_norm)

		var actual_delta: Vector2 = resolved_world - cur_world
		if actual_delta.length_squared() > 0.25:
			leader.position = resolved_world
			leader.face_vector(actual_delta)
			is_moving = true
			_record_trail(resolved_world)
		else:
			leader.face_vector(move_dir)
			_has_move_target = false

	leader.play_walk(is_moving, delta, is_running)

	# 2. 同伴沿足迹队列平滑跟随
	_update_followers(delta, is_running)

	# 3. 镜头平滑跟随领队
	_camera.global_position = leader.global_position

	# 4. 检测遇敌与山门传送门
	_update_encounters(leader)
	_check_portals(leader)


func _reset_trail_to_leader() -> void:
	_trail.clear()
	var leader: ScrollActor2D = _get_leader()
	if leader == null:
		return
	var total: int = FOLLOW_GAP * maxi(_party_actors.size() + 1, 2)
	for _i: int in range(total):
		_trail.append(leader.position)


func _record_trail(leader_pos: Vector2) -> void:
	if _trail.is_empty() or _trail[0].distance_to(leader_pos) >= TRAIL_SPACING:
		_trail.push_front(leader_pos)
		var max_len: int = FOLLOW_GAP * (_party_actors.size() + 2)
		while _trail.size() > max_len:
			_trail.pop_back()


func _update_followers(delta: float, is_running: bool) -> void:
	var follow_rank: int = 0
	for i: int in range(_party_actors.size()):
		if i == _leader_index:
			continue
		follow_rank += 1
		var actor: ScrollActor2D = _party_actors[i]
		if _trail.is_empty():
			actor.play_walk(false, delta, false)
			continue
		var target_idx: int = mini(FOLLOW_GAP * follow_rank, _trail.size() - 1)
		var target_pos: Vector2 = _trail[target_idx]
		var to_t: Vector2 = target_pos - actor.position
		var dist: float = to_t.length()
		var walking: bool = dist > 6.0
		if walking:
			var max_spd: float = (RUN_SPEED if is_running else WALK_SPEED) * 1.08
			var step_spd: float = clampf(dist * 6.5, 90.0, max_spd)
			var step: Vector2 = to_t.normalized() * minf(dist, step_spd * delta)
			actor.position += step
			actor.face_vector(step)
		actor.play_walk(walking, delta, is_running)


func _update_encounters(leader: ScrollActor2D) -> void:
	var leader_norm: Vector2 = _current_map.world_to_norm(leader.position)
	var nearest: Dictionary = {}
	var best_dist: float = 999.0

	for entry: Dictionary in _encounter_entries:
		var e_pos_norm: Vector2 = entry.get("pos_norm", Vector2.ZERO) as Vector2
		var trig_r: float = float(entry.get("trigger_radius", 0.075))
		var d: float = leader_norm.distance_to(e_pos_norm)
		if d <= trig_r and d < best_dist:
			best_dist = d
			nearest = entry

	_near_encounter = nearest
	if not nearest.is_empty():
		var enemy_actor: ScrollActor2D = nearest.get("actor", null) as ScrollActor2D
		var enemy_data: UnitData = nearest.get("unit_data", null) as UnitData
		if enemy_actor != null:
			enemy_actor.face_vector(leader.position - enemy_actor.position)
		if _hud_prompt_panel != null and _hud_prompt_label != null and enemy_data != null:
			_hud_prompt_label.text = "【F】迎战 / 切磋 · %s" % enemy_data.display_name
			_hud_prompt_panel.visible = true
	else:
		if _hud_prompt_panel != null:
			_hud_prompt_panel.visible = false


func _check_portals(leader: ScrollActor2D) -> void:
	if _portal_cooldown > 0.0 or _is_transitioning:
		return
	var norm_pos: Vector2 = _current_map.world_to_norm(leader.position)
	var portal: Dictionary = _current_map.find_triggered_portal(norm_pos)
	if portal.is_empty():
		return
	var target_id: String = String(portal.get("target_map", ""))
	if not _maps_catalog.has(target_id):
		return
	var target_spawn: Vector2 = portal.get("target_spawn", Vector2(0.5, 0.85)) as Vector2
	var banner: String = String(portal.get("banner_text", ""))
	_transition_to_map(target_id, target_spawn, banner)


func _transition_to_map(target_map_id: String, target_spawn: Vector2, banner_text: String = "") -> void:
	if _is_transitioning or not _maps_catalog.has(target_map_id):
		return
	_is_transitioning = true
	_has_move_target = false

	var next_map: ScrollMapData = _maps_catalog[target_map_id] as ScrollMapData
	var banner: String = banner_text if not banner_text.is_empty() else next_map.display_name
	_banner_label.text = banner
	_banner_label.modulate.a = 0.0
	_banner_label.visible = true

	var tw_out: Tween = create_tween()
	tw_out.set_parallel(true)
	tw_out.tween_property(_fade_rect, "color:a", 1.0, FADE_DURATION_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw_out.tween_property(_banner_label, "modulate:a", 1.0, FADE_DURATION_SEC * 0.85)
	await tw_out.finished

	_load_scroll_map(next_map, target_spawn)

	var tw_in: Tween = create_tween()
	tw_in.tween_interval(0.22)
	tw_in.tween_property(_fade_rect, "color:a", 0.0, FADE_DURATION_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw_in.parallel().tween_property(_banner_label, "modulate:a", 0.0, FADE_DURATION_SEC * 1.15)
	await tw_in.finished

	_banner_label.visible = false
	_is_transitioning = false


func _jump_to_scenic_spot(map_id: String, norm_pos: Vector2) -> void:
	if _is_transitioning or not _maps_catalog.has(map_id):
		return
	if _current_map != null and _current_map.id == map_id:
		var leader: ScrollActor2D = _get_leader()
		if leader != null:
			var target_world: Vector2 = _current_map.norm_to_world(norm_pos)
			leader.position = target_world
			for i: int in range(_party_actors.size()):
				if i != _leader_index:
					_party_actors[i].position = target_world + Vector2(0.0, 26.0 * float(i))
			_has_move_target = false
			_reset_trail_to_leader()
			_camera.global_position = target_world
			_portal_cooldown = PORTAL_COOLDOWN_SEC
		_refresh_nav_highlight()
	else:
		var next_map: ScrollMapData = _maps_catalog[map_id] as ScrollMapData
		_transition_to_map(map_id, norm_pos, next_map.display_name)


func _cycle_leader() -> void:
	if _party_actors.size() <= 1:
		return
	var prev_leader: ScrollActor2D = _get_leader()
	var prev_pos: Vector2 = prev_leader.position if prev_leader != null else Vector2.ZERO
	var prev_facing: String = prev_leader.current_facing if prev_leader != null else "front"

	_leader_index = (_leader_index + 1) % _party_actors.size()
	var new_leader: ScrollActor2D = _get_leader()
	if prev_leader != null and new_leader != null:
		var old_new_pos: Vector2 = new_leader.position
		new_leader.position = prev_pos
		new_leader.set_facing(prev_facing)
		prev_leader.position = old_new_pos
	_has_move_target = false
	_reset_trail_to_leader()
	_refresh_hud_header()


func _open_menu_hub(tab_idx: int) -> void:
	if _menu_hub == null:
		return
	_has_move_target = false
	var leader: ScrollActor2D = _get_leader()
	var focus_u: UnitData = leader.unit_data if leader != null else null
	_menu_hub.open_tab(tab_idx, focus_u)


func _get_leader() -> ScrollActor2D:
	if _party_actors.is_empty():
		return null
	return _party_actors[clampi(_leader_index, 0, _party_actors.size() - 1)]


# ==================== 镜头缩放与动态氛围 ====================

func _update_camera_zoom_bounds() -> void:
	if _current_map == null or _camera == null:
		return
	var vp_size: Vector2 = get_viewport_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		return
	var min_z_x: float = vp_size.x / maxf(_current_map.design_size.x, 1.0)
	var min_z_y: float = vp_size.y / maxf(_current_map.design_size.y, 1.0)
	_min_zoom = maxf(min_z_x, min_z_y)
	_max_zoom = _min_zoom * 1.55
	_zoom_level = clampf(_zoom_level, _min_zoom, _max_zoom)
	_camera.zoom = Vector2(_zoom_level, _zoom_level)


func _adjust_zoom(delta_z: float) -> void:
	_zoom_level = clampf(_zoom_level + delta_z, _min_zoom, _max_zoom)
	_camera.zoom = Vector2(_zoom_level, _zoom_level)


func _update_lanterns() -> void:
	for entry: Dictionary in _lantern_nodes:
		var glow: Sprite2D = entry.get("node", null) as Sprite2D
		if glow == null:
			continue
		var base_s: float = float(entry.get("base_scale", 1.0))
		var phase: float = float(entry.get("phase", 0.0))
		var pulse: float = 0.5 + 0.5 * sin(_elapsed * 2.4 + phase) + 0.18 * sin(_elapsed * 5.7 + phase * 1.9)
		var s: float = base_s * (0.94 + pulse * 0.12)
		glow.scale = Vector2(s, s)
		glow.modulate.a = 0.54 + pulse * 0.18


func _update_click_ripples(delta: float) -> void:
	if _click_ripples.is_empty() and not _has_move_target:
		return
	for i: int in range(_click_ripples.size() - 1, -1, -1):
		var r: Dictionary = _click_ripples[i]
		var age: float = float(r.get("age", 0.0)) + delta
		var dur: float = float(r.get("duration", 0.55))
		if age >= dur:
			_click_ripples.remove_at(i)
		else:
			r["age"] = age
	_click_fx_root.queue_redraw()


func _on_click_fx_draw() -> void:
	for r: Dictionary in _click_ripples:
		var pos: Vector2 = r.get("pos", Vector2.ZERO) as Vector2
		var age: float = float(r.get("age", 0.0))
		var dur: float = maxf(float(r.get("duration", 0.55)), 0.01)
		var t: float = clampf(age / dur, 0.0, 1.0)
		var radius: float = lerpf(8.0, 34.0, 1.0 - pow(1.0 - t, 2.0))
		var col: Color = COL_GOLD_RIPPLE
		col.a = (1.0 - t) * 0.85
		_click_fx_root.draw_arc(pos, radius, 0.0, TAU, 36, col, 2.2, true)
		var inner_col: Color = COL_GOLD_RIPPLE
		inner_col.a = (1.0 - t) * 0.45
		_click_fx_root.draw_arc(pos, radius * 0.58, 0.0, TAU, 28, inner_col, 1.4, true)

	if _has_move_target:
		var pulse_r: float = 9.0 + sin(_elapsed * 6.0) * 2.0
		var ring_col: Color = COL_GOLD_RIPPLE
		ring_col.a = 0.62
		_click_fx_root.draw_arc(_move_target, pulse_r, 0.0, TAU, 28, ring_col, 1.8, true)


# ==================== 宋韵宣纸探索 HUD ====================

func _build_hud() -> void:
	_click_fx_root.draw.connect(_on_click_fx_draw)

	# 1. 转场大标题字体配置
	if _font_bold != null:
		_banner_label.add_theme_font_override("font", _font_bold)
	_banner_label.add_theme_font_size_override("font_size", 36)
	_banner_label.add_theme_color_override("font_color", Color(0.96, 0.93, 0.86, 1.0))
	_banner_label.add_theme_constant_override("outline_size", 6)
	_banner_label.add_theme_color_override("font_outline_color", Color(0.08, 0.07, 0.06, 0.92))

	# 2. 左上角极简雅致名牌（立绘裁切框 + 当前长卷区域名 + 领队名）
	var top_left: PanelContainer = PanelContainer.new()
	top_left.name = "LeaderNameplate"
	top_left.position = Vector2(28.0, 24.0)
	top_left.add_theme_stylebox_override("panel", _make_paper_box(COL_PAPER, true))
	_hud_root.add_child(top_left)

	var tl_margin: MarginContainer = MarginContainer.new()
	tl_margin.add_theme_constant_override("margin_left", 14)
	tl_margin.add_theme_constant_override("margin_right", 18)
	tl_margin.add_theme_constant_override("margin_top", 10)
	tl_margin.add_theme_constant_override("margin_bottom", 10)
	top_left.add_child(tl_margin)

	var tl_hbox: HBoxContainer = HBoxContainer.new()
	tl_hbox.add_theme_constant_override("separation", 14)
	tl_margin.add_child(tl_hbox)

	var portrait_frame: PanelContainer = PanelContainer.new()
	portrait_frame.custom_minimum_size = Vector2(56.0, 56.0)
	var pf_style: StyleBoxFlat = StyleBoxFlat.new()
	pf_style.bg_color = Color(0.90, 0.86, 0.79, 1.0)
	pf_style.border_color = COL_CINNABAR
	pf_style.set_border_width_all(1)
	pf_style.set_corner_radius_all(3)
	portrait_frame.add_theme_stylebox_override("panel", pf_style)
	tl_hbox.add_child(portrait_frame)

	_hud_portrait = TextureRect.new()
	_hud_portrait.custom_minimum_size = Vector2(54.0, 54.0)
	_hud_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hud_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_hud_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_frame.add_child(_hud_portrait)

	var tl_text_vbox: VBoxContainer = VBoxContainer.new()
	tl_text_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	tl_text_vbox.add_theme_constant_override("separation", 2)
	tl_hbox.add_child(tl_text_vbox)

	_hud_area_label = _make_hud_label("南境 · 翠林碧涧古道", 19, COL_INK, true)
	tl_text_vbox.add_child(_hud_area_label)
	_hud_leader_label = _make_hud_label("领队：赵灵犀 · 灵犀红缨枪侠", 14, COL_INK_SUB, false)
	tl_text_vbox.add_child(_hud_leader_label)

	# 3. 右上角精简功能栏（切换领队 / 移轴景深开关 / 角色行囊）
	var top_right: HBoxContainer = HBoxContainer.new()
	top_right.name = "TopRightBar"
	top_right.anchor_left = 1.0
	top_right.anchor_right = 1.0
	top_right.anchor_top = 0.0
	top_right.anchor_bottom = 0.0
	top_right.offset_left = -430.0
	top_right.offset_right = -28.0
	top_right.offset_top = 24.0
	top_right.offset_bottom = 66.0
	top_right.alignment = BoxContainer.ALIGNMENT_END
	top_right.add_theme_constant_override("separation", 10)
	_hud_root.add_child(top_right)

	var btn_leader: Button = _make_paper_button("切换领队 [Tab]")
	btn_leader.pressed.connect(_cycle_leader)
	top_right.add_child(btn_leader)

	_hud_dof_btn = _make_paper_button("移轴景深：开")
	_hud_dof_btn.pressed.connect(_toggle_dof)
	top_right.add_child(_hud_dof_btn)

	var btn_menu: Button = _make_paper_button("角色行囊 [C]")
	btn_menu.pressed.connect(func() -> void: _open_menu_hub(MenuHub.TabIndex.CHARACTER))
	top_right.add_child(btn_menu)

	# 4. 右侧纵向景致快速导览条
	var nav_panel: PanelContainer = PanelContainer.new()
	nav_panel.name = "ScenicNavPanel"
	nav_panel.anchor_left = 1.0
	nav_panel.anchor_right = 1.0
	nav_panel.anchor_top = 0.5
	nav_panel.anchor_bottom = 0.5
	nav_panel.offset_left = -152.0
	nav_panel.offset_right = -28.0
	nav_panel.offset_top = -132.0
	nav_panel.offset_bottom = 132.0
	nav_panel.add_theme_stylebox_override("panel", _make_paper_box(COL_PAPER, false))
	_hud_root.add_child(nav_panel)

	var nav_margin: MarginContainer = MarginContainer.new()
	nav_margin.add_theme_constant_override("margin_left", 10)
	nav_margin.add_theme_constant_override("margin_right", 10)
	nav_margin.add_theme_constant_override("margin_top", 10)
	nav_margin.add_theme_constant_override("margin_bottom", 10)
	nav_panel.add_child(nav_margin)

	var nav_vbox: VBoxContainer = VBoxContainer.new()
	nav_vbox.add_theme_constant_override("separation", 6)
	nav_margin.add_child(nav_vbox)

	var nav_title: Label = _make_hud_label("长卷导览", 14, COL_CINNABAR, true)
	nav_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nav_vbox.add_child(nav_title)

	var spots: Array[Dictionary] = [
		{"label": "翠林古道", "map": "forest", "pos": Vector2(0.50, 0.83)},
		{"label": "碧涧木桥", "map": "forest", "pos": Vector2(0.48, 0.52)},
		{"label": "山门石阶", "map": "forest", "pos": Vector2(0.53, 0.22)},
		{"label": "武馆竹阶", "map": "wuguan", "pos": Vector2(0.50, 0.84)},
		{"label": "青云武馆", "map": "wuguan", "pos": Vector2(0.50, 0.48)},
	]
	_nav_buttons.clear()
	for sp: Dictionary in spots:
		var lbl: String = String(sp["label"])
		var mid: String = String(sp["map"])
		var pos: Vector2 = sp["pos"] as Vector2
		var b: Button = _make_paper_button(lbl, true)
		b.pressed.connect(func() -> void: _jump_to_scenic_spot(mid, pos))
		nav_vbox.add_child(b)
		_nav_buttons.append({"btn": b, "map": mid})

	# 5. 遇敌交互提示（底部居中，靠近敌方时显示）
	_hud_prompt_panel = PanelContainer.new()
	_hud_prompt_panel.name = "EncounterPrompt"
	_hud_prompt_panel.anchor_left = 0.5
	_hud_prompt_panel.anchor_right = 0.5
	_hud_prompt_panel.anchor_top = 1.0
	_hud_prompt_panel.anchor_bottom = 1.0
	_hud_prompt_panel.offset_left = -185.0
	_hud_prompt_panel.offset_right = 185.0
	_hud_prompt_panel.offset_top = -114.0
	_hud_prompt_panel.offset_bottom = -68.0
	_hud_prompt_panel.visible = false
	_hud_prompt_panel.add_theme_stylebox_override("panel", _make_paper_box(COL_PAPER_HOVER, true))
	_hud_root.add_child(_hud_prompt_panel)

	var pr_margin: MarginContainer = MarginContainer.new()
	pr_margin.add_theme_constant_override("margin_left", 18)
	pr_margin.add_theme_constant_override("margin_right", 18)
	pr_margin.add_theme_constant_override("margin_top", 8)
	pr_margin.add_theme_constant_override("margin_bottom", 8)
	_hud_prompt_panel.add_child(pr_margin)

	_hud_prompt_label = _make_hud_label("", 17, COL_CINNABAR, true)
	_hud_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pr_margin.add_child(_hud_prompt_label)

	# 6. 底部克制操作提示条
	var hint_panel: PanelContainer = PanelContainer.new()
	hint_panel.name = "HintBar"
	hint_panel.anchor_left = 0.5
	hint_panel.anchor_right = 0.5
	hint_panel.anchor_top = 1.0
	hint_panel.anchor_bottom = 1.0
	hint_panel.offset_left = -355.0
	hint_panel.offset_right = 355.0
	hint_panel.offset_top = -50.0
	hint_panel.offset_bottom = -18.0
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_panel.add_theme_stylebox_override("panel", _make_paper_box(Color(0.957, 0.937, 0.894, 0.84), false))
	_hud_root.add_child(hint_panel)

	var hint_lbl: Label = _make_hud_label("WASD / 左键点击移动   ·   Shift 轻功疾行   ·   Tab 切换领队   ·   C / I 角色内功   ·   滚轮缩放", 14, COL_INK, false)
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint_panel.add_child(hint_lbl)


func _refresh_hud_header() -> void:
	if _current_map != null and _hud_area_label != null:
		_hud_area_label.text = _current_map.display_name
	var leader: ScrollActor2D = _get_leader()
	if leader != null and leader.unit_data != null:
		var u: UnitData = leader.unit_data
		if _hud_leader_label != null:
			_hud_leader_label.text = "领队：%s · %s" % [u.display_name, u.title]
		if _hud_portrait != null and not u.portrait_path.is_empty() and ResourceLoader.exists(u.portrait_path):
			_hud_portrait.texture = load(u.portrait_path) as Texture2D


func _refresh_nav_highlight() -> void:
	if _current_map == null:
		return
	for item: Dictionary in _nav_buttons:
		var b: Button = item.get("btn", null) as Button
		var mid: String = String(item.get("map", ""))
		if b == null:
			continue
		var is_cur_map: bool = (mid == _current_map.id)
		b.add_theme_color_override("font_color", COL_CINNABAR if is_cur_map else COL_INK)


func _toggle_dof() -> void:
	_dof_enabled = not _dof_enabled
	if _dof_material != null:
		_dof_material.set_shader_parameter("enabled", 1.0 if _dof_enabled else 0.0)
	if _hud_dof_btn != null:
		_hud_dof_btn.text = "移轴景深：开" if _dof_enabled else "移轴景深：关"


func _make_hud_label(text: String, size: int, color: Color, bold: bool) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f: Font = _font_bold if bold else _font_regular
	if f != null:
		l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _make_paper_box(bg: Color, with_cinnabar_accent: bool) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = COL_INK_LINE
	sb.set_border_width_all(1)
	if with_cinnabar_accent:
		sb.border_width_left = 3
		sb.border_color = COL_CINNABAR
	sb.set_corner_radius_all(3)
	return sb


func _make_paper_button(text: String, compact: bool = false) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	if _font_regular != null:
		b.add_theme_font_override("font", _font_regular)
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_color_override("font_color", COL_INK)
	b.add_theme_color_override("font_hover_color", COL_CINNABAR)
	b.add_theme_color_override("font_pressed_color", COL_CINNABAR)

	var normal_sb: StyleBoxFlat = _make_paper_box(COL_PAPER, false)
	var hover_sb: StyleBoxFlat = _make_paper_box(COL_PAPER_HOVER, false)
	hover_sb.border_color = COL_CINNABAR
	var pressed_sb: StyleBoxFlat = _make_paper_box(COL_PAPER_ACTIVE, false)
	pressed_sb.border_color = COL_CINNABAR
	var pad_x: float = 8.0 if compact else 14.0
	var pad_y: float = 5.0 if compact else 7.0
	for sb: StyleBoxFlat in [normal_sb, hover_sb, pressed_sb]:
		sb.content_margin_left = pad_x
		sb.content_margin_right = pad_x
		sb.content_margin_top = pad_y
		sb.content_margin_bottom = pad_y

	b.add_theme_stylebox_override("normal", normal_sb)
	b.add_theme_stylebox_override("hover", hover_sb)
	b.add_theme_stylebox_override("pressed", pressed_sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return b


# ==================== 程序化氛围纹理辅助 ====================

func _get_lantern_glow_texture() -> Texture2D:
	if _lantern_glow_tex != null:
		return _lantern_glow_tex
	var sz: int = 128
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz) * 0.5
	for y: int in range(sz):
		for x: int in range(sz):
			var dx: float = (float(x) + 0.5 - half) / half
			var dy: float = (float(y) + 0.5 - half) / half
			var d: float = sqrt(dx * dx + dy * dy)
			var falloff: float = clampf(1.0 - d, 0.0, 1.0)
			var a: float = falloff * falloff * falloff
			img.set_pixel(x, y, Color(1.0, 0.72, 0.34, a))
	_lantern_glow_tex = ImageTexture.create_from_image(img)
	return _lantern_glow_tex


func _get_leaf_texture() -> Texture2D:
	if _leaf_tex != null:
		return _leaf_tex
	var w: int = 14
	var h: int = 8
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var cx: float = float(w) * 0.5
	var cy: float = float(h) * 0.5
	for y: int in range(h):
		for x: int in range(w):
			var nx: float = (float(x) + 0.5 - cx) / (cx * 0.92)
			var ny: float = (float(y) + 0.5 - cy) / (cy * 0.85)
			var d: float = nx * nx + ny * ny
			if d <= 1.0:
				var a: float = clampf((1.0 - d) * 2.2, 0.0, 1.0)
				img.set_pixel(x, y, Color(1.0, 0.96, 0.88, a))
			else:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
	_leaf_tex = ImageTexture.create_from_image(img)
	return _leaf_tex


func _clear_children(node: Node) -> void:
	for child: Node in node.get_children():
		child.queue_free()
