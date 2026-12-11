class_name ExploreScene
extends Node3D

## 非战斗探索场景：与战斗完全相同的地形、河流、景物与光照，但不显示方格，角色可在场景中自由行走。
## - WASD / 方向键按镜头方向移动，Shift 疾行，左键点击地面自动前往；
## - 同伴沿主角足迹跟随；靠近敌人时提示「F 迎战」，进入同一地图的战棋战斗。

const WALK_SPEED: float = 2.8
const RUN_SPEED: float = 5.0
const ENCOUNTER_RADIUS: float = 3.4
const MAX_STEP_HEIGHT: float = 0.52
const MIN_GROUND_NORMAL_Y: float = 0.60
const TRAIL_SPACING: float = 0.22
const FOLLOW_GAP: int = 6
const RAY_LENGTH: float = 200.0
const BATTLE_SCENE_PATH: String = "res://scenes/battle/battle_map.tscn"
const FONT_PATH: String = "res://assets/fonts/NotoSerifCJKsc-SemiBold.otf"

@export_file("*.json") var map_json_path: String = "res://data/maps/map_ch1_forest_creek.json"
@export_file("*.json") var units_json_path: String = "res://data/units/units_mvp1.json"
@export var leader_unit_id: String = "player_zhaolingxi"
@export var leader_spawn: Vector2i = Vector2i(-3, 9)

@onready var _renderer: HexGridRenderer = $HexGridRenderer as HexGridRenderer
@onready var _camera: TacticalCamera = $TacticalCamera as TacticalCamera
@onready var _actors_root: Node3D = $ActorsRoot as Node3D
@onready var _hud_root: Control = $HUD/Root as Control

var _map: HexMapData = null
var _field: TerrainFieldBuilder = null
var _leader: UnitVisual = null
var _followers: Array[UnitVisual] = []
var _enemies: Array[UnitVisual] = []
var _trail: Array[Vector3] = []
var _move_target: Vector3 = Vector3.ZERO
var _has_move_target: bool = false
var _near_enemy: UnitVisual = null
var _font: Font = null
var _prompt_label: Label = null


func _ready() -> void:
	if ResourceLoader.exists(FONT_PATH):
		_font = load(FONT_PATH) as Font
	_map = HexMapData.load_from_json_file(map_json_path)
	if _map == null:
		return
	_renderer.exploration_mode = true
	_renderer.build_map(_map)
	_field = _renderer.get_field()

	_camera.keyboard_pan_enabled = false
	_camera.focus_on_bounds(_map.get_world_bounds())
	_camera.set("_target_zoom", 10.5)
	_camera.set("_target_pitch", deg_to_rad(-38.0))

	_spawn_actors()
	_build_hud()


func _spawn_actors() -> void:
	var units: Array[UnitData] = UnitData.load_units_from_json(units_json_path)
	var leader_pos: Vector3 = _tile_center_or(leader_spawn, Vector3.ZERO)
	var follower_index: int = 0
	for u: UnitData in units:
		var vis: UnitVisual = UnitVisual.new()
		if u.is_player():
			var pos: Vector3 = leader_pos
			if u.id != leader_unit_id:
				follower_index += 1
				pos = leader_pos + Vector3(-0.6 * float(follower_index), 0.0, 0.5 * float(follower_index))
				pos.y = _ground_y(pos.x, pos.z)
			vis.setup(u, pos)
			_actors_root.add_child(vis)
			vis.set_exploration_style(false)
			if u.id == leader_unit_id:
				_leader = vis
			else:
				_followers.append(vis)
		else:
			vis.setup(u, _tile_center_or(u.coord, Vector3.ZERO))
			_actors_root.add_child(vis)
			vis.set_exploration_style(true)
			_enemies.append(vis)

	if _leader != null:
		_leader.rotation.y = PI
		_camera.follow_target = _leader
		for _i: int in range(FOLLOW_GAP * (_followers.size() + 1)):
			_trail.append(_leader.position)


func _tile_center_or(coord: Vector2i, fallback: Vector3) -> Vector3:
	var t: HexTileData = _map.get_tile(coord)
	return t.get_world_center() if t != null else fallback


func _build_hud() -> void:
	var title: Label = _make_label("林间古道", 30, Color(0.97, 0.94, 0.86), 8)
	title.position = Vector2(30.0, 22.0)
	_hud_root.add_child(title)
	var sub: Label = _make_label("第一章  ·  清溪之畔", 14, Color(0.96, 0.83, 0.52), 5)
	sub.position = Vector2(32.0, 68.0)
	_hud_root.add_child(sub)

	var hint: Label = _make_label("WASD 移动   Shift 疾行   左键点击前往   右键拖拽旋转视角   滚轮缩放", 14, Color(0.90, 0.87, 0.80), 5)
	hint.anchor_left = 0.5
	hint.anchor_right = 0.5
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = -400.0
	hint.offset_right = 400.0
	hint.offset_top = -46.0
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_root.add_child(hint)

	_prompt_label = _make_label("", 22, Color(1.0, 0.88, 0.56), 7)
	_prompt_label.anchor_left = 0.5
	_prompt_label.anchor_right = 0.5
	_prompt_label.anchor_top = 1.0
	_prompt_label.anchor_bottom = 1.0
	_prompt_label.offset_left = -300.0
	_prompt_label.offset_right = 300.0
	_prompt_label.offset_top = -110.0
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_root.add_child(_prompt_label)


func _make_label(text: String, size: int, color: Color, outline: int) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _font != null:
		l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("outline_size", outline)
	l.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.05, 0.92))
	return l


# ==================== 地面与通行判定 ====================

func _ground_y(x: float, z: float) -> float:
	var h: float = _field.sample_height(x, z)
	if _field.is_water_at(x, z):
		var w: float = _field.sample_water_height(x, z)
		if w > h:
			h = maxf(h, w - 0.30)
	return h


func _can_stand(p: Vector3, from_y: float) -> bool:
	if not _field.is_inside_play_area(p.x, p.z):
		return false
	var coord: Vector2i = HexMath.world_to_axial(p)
	var tile: HexTileData = _map.get_tile(coord)
	if tile != null:
		if not tile.is_walkable() or tile.is_fall_hazard():
			return false
		if _map.has_blocking_prop(coord):
			var c: Vector3 = tile.get_world_center()
			if Vector2(p.x - c.x, p.z - c.z).length() < 0.62:
				return false
	elif _field.is_water_at(p.x, p.z) and _field.sample_water_height(p.x, p.z) - _field.sample_height(p.x, p.z) > 0.42:
		return false
	if _field.sample_normal(p.x, p.z).y < MIN_GROUND_NORMAL_Y:
		return false
	if absf(_ground_y(p.x, p.z) - from_y) > MAX_STEP_HEIGHT:
		return false
	for e: UnitVisual in _enemies:
		if Vector2(p.x - e.position.x, p.z - e.position.z).length() < 0.6:
			return false
	return true


# ==================== 输入与移动 ====================

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_set_click_target(mb.position)
	elif event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_F and _near_enemy != null:
			get_tree().change_scene_to_file(BATTLE_SCENE_PATH)


func _set_click_target(screen_pos: Vector2) -> void:
	var cam: Camera3D = _camera.get_camera()
	if cam == null:
		return
	var from: Vector3 = cam.project_ray_origin(screen_pos)
	var to: Vector3 = from + cam.project_ray_normal(screen_pos) * RAY_LENGTH
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = 1
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return
	var p: Vector3 = hit["position"] as Vector3
	_move_target = Vector3(p.x, 0.0, p.z)
	_has_move_target = true


func _process(delta: float) -> void:
	if _leader == null or _field == null:
		return

	var input_v: Vector2 = Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		input_v.y += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		input_v.y -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		input_v.x += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		input_v.x -= 1.0

	var dir: Vector3 = Vector3.ZERO
	if input_v != Vector2.ZERO:
		_has_move_target = false
		var cam_basis: Basis = _camera.get_camera().global_transform.basis
		var fwd: Vector3 = Vector3(-cam_basis.z.x, 0.0, -cam_basis.z.z).normalized()
		var right: Vector3 = Vector3(cam_basis.x.x, 0.0, cam_basis.x.z).normalized()
		dir = (fwd * input_v.y + right * input_v.x).normalized()
	elif _has_move_target:
		var to_t: Vector3 = Vector3(_move_target.x - _leader.position.x, 0.0, _move_target.z - _leader.position.z)
		if to_t.length() < 0.12:
			_has_move_target = false
		else:
			dir = to_t.normalized()

	var moving: bool = false
	if dir != Vector3.ZERO:
		var speed: float = RUN_SPEED if Input.is_key_pressed(KEY_SHIFT) else WALK_SPEED
		var step: Vector3 = dir * speed * delta
		var cur: Vector3 = _leader.position
		var cand: Vector3 = cur + step
		if not _can_stand(cand, cur.y):
			# 沿障碍滑动
			var cand_x: Vector3 = cur + Vector3(step.x, 0.0, 0.0)
			var cand_z: Vector3 = cur + Vector3(0.0, 0.0, step.z)
			if absf(step.x) > 0.0001 and _can_stand(cand_x, cur.y):
				cand = cand_x
			elif absf(step.z) > 0.0001 and _can_stand(cand_z, cur.y):
				cand = cand_z
			else:
				cand = cur
				_has_move_target = false
		if cand != cur:
			moving = true
			var gy: float = _ground_y(cand.x, cand.z)
			_leader.position = Vector3(cand.x, lerpf(cur.y, gy, minf(1.0, delta * 18.0)), cand.z)
			_leader.rotation.y = lerp_angle(_leader.rotation.y, atan2(dir.x, dir.z), minf(1.0, delta * 14.0))
			_record_trail()
	_leader.play_walk(moving)

	_update_followers(delta)
	_update_encounter()


func _record_trail() -> void:
	if _trail.is_empty() or _trail[0].distance_to(_leader.position) >= TRAIL_SPACING:
		_trail.push_front(_leader.position)
		var max_len: int = FOLLOW_GAP * (_followers.size() + 2)
		while _trail.size() > max_len:
			_trail.pop_back()


func _update_followers(delta: float) -> void:
	for i: int in range(_followers.size()):
		var f: UnitVisual = _followers[i]
		var idx: int = mini(FOLLOW_GAP * (i + 1), _trail.size() - 1)
		var target: Vector3 = _trail[idx]
		var to_t: Vector3 = target - f.position
		var flat: Vector3 = Vector3(to_t.x, 0.0, to_t.z)
		var walking: bool = flat.length() > 0.08
		if walking:
			var spd: float = clampf(flat.length() * 6.0, 0.0, RUN_SPEED * 1.1)
			var mv: Vector3 = flat.normalized() * minf(flat.length(), spd * delta)
			var np: Vector3 = f.position + mv
			np.y = lerpf(f.position.y, _ground_y(np.x, np.z), minf(1.0, delta * 18.0))
			f.position = np
			f.rotation.y = lerp_angle(f.rotation.y, atan2(flat.x, flat.z), minf(1.0, delta * 10.0))
		f.play_walk(walking)


func _update_encounter() -> void:
	var nearest: UnitVisual = null
	var best: float = ENCOUNTER_RADIUS
	for e: UnitVisual in _enemies:
		var d: float = Vector2(e.position.x - _leader.position.x, e.position.z - _leader.position.z).length()
		if d < best:
			best = d
			nearest = e
	_near_enemy = nearest
	if nearest != null:
		_prompt_label.text = "【F】迎战  %s" % nearest.unit_data.display_name
		# 敌人察觉主角：转身相向
		var to_l: Vector3 = _leader.position - nearest.position
		nearest.rotation.y = lerp_angle(nearest.rotation.y, atan2(to_l.x, to_l.z), 0.08)
	else:
		_prompt_label.text = ""
