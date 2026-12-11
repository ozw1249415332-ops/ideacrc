class_name UnitVisual
extends Node3D

## 《三角战略》风格战棋角色 3D 表现节点（表现层）。
## 支持相机 360° 环绕动态切换「正 / 右 / 背 / 左」四向高清手绘棋子、真实阳光地面投影、古铜阵营朝向底座与紧凑双层气血护体微条。

const STEP_DURATION_NORMAL: float = 0.22
const STEP_DURATION_QINGGONG: float = 0.42
const FIGURE_WORLD_HEIGHT: float = 1.72
const FIGURE_TEX_HEIGHT: float = 768.0
const FIGURE_BOOT_FROM_CENTER_PX: float = 368.0
const SERIF_FONT_PATH: String = "res://assets/fonts/NotoSerifCJKsc-SemiBold.otf"

static var _shared_tex_cache: Dictionary = {}
static var _shared_serif_font: Font = null

var unit_data: UnitData = null

var _body_pivot: Node3D = null
var _figure_sprite: Sprite3D = null
var _tex_front: Texture2D = null
var _tex_right: Texture2D = null
var _tex_back: Texture2D = null
var _tex_left: Texture2D = null

var _active_ring: MeshInstance3D = null
var _model_root: Node3D = null
var _anim_player: AnimationPlayer = null
var _anim_idle: String = ""
var _anim_walk: String = ""
var _anim_attack: String = ""
var _active_ring_mat: StandardMaterial3D = null
var _bar_sprite: Sprite3D = null
var _bar_tex: ImageTexture = null
var _name_label: Label3D = null
var _status_label: Label3D = null
var _is_active: bool = false
var _exploration_style: bool = false
var _is_walking: bool = false
var _anim_time: float = 0.0
var _base_sprite_y: float = 0.85


static func _load_cached_tex(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _shared_tex_cache.has(path):
		return _shared_tex_cache[path] as Texture2D
	if not ResourceLoader.exists(path):
		return null
	var t: Texture2D = load(path) as Texture2D
	if t != null:
		_shared_tex_cache[path] = t
	return t


static func _get_serif_font() -> Font:
	if _shared_serif_font == null and ResourceLoader.exists(SERIF_FONT_PATH):
		_shared_serif_font = load(SERIF_FONT_PATH) as Font
	return _shared_serif_font


func setup(p_unit_data: UnitData, world_pos: Vector3) -> void:
	unit_data = p_unit_data
	name = "Unit_%s" % unit_data.id
	position = world_pos
	rotation.y = HexMath.direction_to_yaw(unit_data.facing)
	_load_directional_textures()
	_build_tactical_figure()


func _load_directional_textures() -> void:
	_tex_front = null
	_tex_right = null
	_tex_back = null
	_tex_left = null
	if unit_data == null or unit_data.sprite_prefix.is_empty():
		return
	var p: String = unit_data.sprite_prefix
	_tex_front = _load_cached_tex(p + "_front.png")
	_tex_right = _load_cached_tex(p + "_right.png")
	_tex_back = _load_cached_tex(p + "_back.png")
	_tex_left = _load_cached_tex(p + "_left.png")


func _process(delta: float) -> void:
	_anim_time += delta
	if _is_active and _active_ring_mat != null:
		var pulse: float = 0.5 + 0.5 * sin(_anim_time * 4.5)
		_active_ring_mat.emission_energy_multiplier = lerpf(1.2, 2.4, pulse)

	if _body_pivot != null and _is_walking and _anim_player == null:
		_body_pivot.position.y = absf(sin(_anim_time * 9.0)) * 0.05
	elif _body_pivot != null and _is_active and unit_data != null and unit_data.is_alive:
		_body_pivot.position.y = 0.025 * sin(_anim_time * 3.2)
	elif _body_pivot != null:
		_body_pivot.position.y = lerpf(_body_pivot.position.y, 0.0, minf(1.0, delta * 10.0))

	_update_directional_sprite_for_camera()


## 根据当前 3D 摄像机水平方位与单位六向朝向的夹角，实时切换正 / 右 / 背 / 左四向立绘棋子
func _update_directional_sprite_for_camera() -> void:
	if _figure_sprite == null or _tex_front == null or not _figure_sprite.visible:
		return
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var cam: Camera3D = vp.get_camera_3d()
	if cam == null:
		return

	var yaw: float = global_rotation.y
	var unit_fwd: Vector3 = Vector3(sin(yaw), 0.0, cos(yaw))
	var cam_basis: Basis = cam.global_transform.basis
	var cam_to_viewer: Vector3 = Vector3(cam_basis.z.x, 0.0, cam_basis.z.z).normalized()
	var cam_right: Vector3 = Vector3(cam_basis.x.x, 0.0, cam_basis.x.z).normalized()

	var dot_front: float = unit_fwd.dot(cam_to_viewer)
	var dot_right: float = unit_fwd.dot(cam_right)

	var chosen: Texture2D = _tex_front
	if absf(dot_front) >= absf(dot_right):
		if dot_front >= 0.0:
			chosen = _tex_front
		else:
			chosen = _tex_back if _tex_back != null else _tex_front
	else:
		if dot_right >= 0.0:
			chosen = _tex_right if _tex_right != null else _tex_front
		else:
			chosen = _tex_left if _tex_left != null else _tex_front

	if _figure_sprite.texture != chosen:
		_figure_sprite.texture = chosen


## 探索场景用：只保留角色本体与影子，隐藏战棋底座、朝向箭头、血条与名牌。
func set_exploration_style(show_name: bool) -> void:
	_exploration_style = true
	for n: String in ["FactionDisc", "BaseDisc", "FacingArrow", "ActiveTurnRing", "OverheadBar", "StatusLabel"]:
		var node: Node3D = get_node_or_null(n) as Node3D
		if node != null:
			node.visible = false
	if _name_label != null:
		_name_label.visible = show_name
		_name_label.position.y = 2.0


func play_walk(walking: bool) -> void:
	_is_walking = walking
	_play_anim((_anim_walk if not _anim_walk.is_empty() else _anim_idle) if walking else _anim_idle)


func set_active(active: bool) -> void:
	_is_active = active
	if _active_ring != null:
		_active_ring.visible = active and (unit_data != null and unit_data.is_alive)
	refresh_status_display()


func set_facing_preview(dir_index: int) -> void:
	rotation.y = HexMath.direction_to_yaw(dir_index)
	_update_directional_sprite_for_camera()


func snap_to_unit_state(map_data: HexMapData) -> void:
	if unit_data == null or map_data == null:
		return
	var tile: HexTileData = map_data.get_tile(unit_data.coord)
	if tile != null:
		position = tile.get_world_center()
	rotation.y = HexMath.direction_to_yaw(unit_data.facing)
	visible = unit_data.is_alive
	_update_directional_sprite_for_camera()
	refresh_status_display()


func refresh_status_display() -> void:
	if unit_data == null:
		return
	if _name_label != null:
		var prefix: String = "◆ " if _is_active else ""
		_name_label.text = "%s%s" % [prefix, unit_data.display_name]
		if _is_active:
			_name_label.modulate = Color(1.0, 0.93, 0.62)
		elif unit_data.is_player():
			_name_label.modulate = Color(0.88, 0.96, 0.94)
		else:
			_name_label.modulate = Color(1.0, 0.78, 0.74)

	if _status_label != null:
		if _exploration_style:
			_status_label.visible = false
		elif unit_data.is_stunned():
			_status_label.text = "【眩晕 %d】" % unit_data.stun_turns
			_status_label.modulate = Color(1.0, 0.84, 0.28)
			_status_label.visible = true
		else:
			_status_label.text = ""
			_status_label.visible = false

	_rebuild_overhead_bar_texture()


func _rebuild_overhead_bar_texture() -> void:
	if _bar_sprite == null or unit_data == null:
		return

	var w: int = 112
	var h: int = 18
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)

	var border_col: Color = Color(0.96, 0.80, 0.38, 0.96) if _is_active else Color(0.46, 0.38, 0.26, 0.90)
	var bg_col: Color = Color(0.08, 0.09, 0.11, 0.86)
	img.fill(border_col)
	img.fill_rect(Rect2i(1, 1, w - 2, h - 2), bg_col)

	var inner_w: int = w - 6
	var hp_ratio: float = clampf(float(unit_data.hp) / float(maxi(1, unit_data.max_hp)), 0.0, 1.0)
	var gd_ratio: float = clampf(float(unit_data.guard) / float(maxi(1, unit_data.max_guard)), 0.0, 1.0)

	# 气血槽（上层 7px：我方碧翠/朱砂或统一古典朱红气血 + 护体青玉）
	var hp_track: Color = Color(0.22, 0.12, 0.12, 0.92)
	var hp_fill: Color = Color(0.32, 0.82, 0.52, 1.0) if unit_data.is_player() else Color(0.88, 0.28, 0.24, 1.0)
	var hp_hi: Color = hp_fill.lightened(0.22)
	img.fill_rect(Rect2i(3, 3, inner_w, 7), hp_track)
	var hp_px: int = int(roundf(float(inner_w) * hp_ratio))
	if hp_px > 0:
		img.fill_rect(Rect2i(3, 3, hp_px, 7), hp_fill)
		img.fill_rect(Rect2i(3, 3, hp_px, 2), hp_hi)

	# 护体槽（下层 4px：琥珀/青玉）
	var gd_track: Color = Color(0.14, 0.18, 0.22, 0.92)
	var gd_fill: Color = Color(0.38, 0.78, 0.88, 1.0)
	img.fill_rect(Rect2i(3, 11, inner_w, 4), gd_track)
	var gd_px: int = int(roundf(float(inner_w) * gd_ratio))
	if gd_px > 0:
		img.fill_rect(Rect2i(3, 11, gd_px, 4), gd_fill)

	if _bar_tex == null:
		_bar_tex = ImageTexture.create_from_image(img)
	else:
		_bar_tex.update(img)
	_bar_sprite.texture = _bar_tex


## 按路径步骤播放平滑移动与轻功抛物线越障动画。
func animate_along_steps(steps: Array[MoveStep], map_data: HexMapData) -> void:
	if steps.is_empty() or map_data == null:
		return

	_play_anim(_anim_walk if not _anim_walk.is_empty() else _anim_idle)
	for step: MoveStep in steps:
		var from_tile: HexTileData = map_data.get_tile(step.from_coord)
		var to_tile: HexTileData = map_data.get_tile(step.to_coord)
		if from_tile == null or to_tile == null:
			continue

		var start_pos: Vector3 = from_tile.get_world_center()
		var end_pos: Vector3 = to_tile.get_world_center()
		var dir_idx: int = HexMath.get_direction_index(step.from_coord, step.to_coord)
		unit_data.facing = dir_idx
		var target_yaw: float = HexMath.direction_to_yaw(dir_idx)
		var start_yaw: float = rotation.y

		var ctrl_y: float = 2.0 * step.peak_height_y - 0.5 * (start_pos.y + end_pos.y)
		var ctrl_pos: Vector3 = Vector3(
			(start_pos.x + end_pos.x) * 0.5,
			ctrl_y,
			(start_pos.z + end_pos.z) * 0.5
		)

		var duration: float = STEP_DURATION_QINGGONG if step.is_qinggong_leap else STEP_DURATION_NORMAL
		var elapsed: float = 0.0

		while elapsed < duration:
			await get_tree().process_frame
			elapsed += get_process_delta_time()
			var t: float = clampf(elapsed / duration, 0.0, 1.0)
			var smooth_t: float = t * t * (3.0 - 2.0 * t)
			var inv: float = 1.0 - smooth_t

			position = (inv * inv) * start_pos + (2.0 * inv * smooth_t) * ctrl_pos + (smooth_t * smooth_t) * end_pos
			rotation.y = lerp_angle(start_yaw, target_yaw, minf(1.0, smooth_t * 2.2))
			_update_directional_sprite_for_camera()

		position = end_pos
		rotation.y = target_yaw
		_update_directional_sprite_for_camera()
	_play_anim(_anim_idle)


## 攻击突进演出（朝向目标前冲并回位）。
func animate_attack_lunge(target_world_pos: Vector3) -> void:
	var origin_pos: Vector3 = position
	var to_target: Vector3 = target_world_pos - origin_pos
	var flat_dir: Vector3 = Vector3(to_target.x, 0.0, to_target.z)
	if flat_dir.length() > 0.01:
		rotation.y = atan2(flat_dir.x, flat_dir.z)
		_update_directional_sprite_for_camera()

	var lunge_offset: Vector3 = flat_dir.normalized() * minf(0.55, flat_dir.length() * 0.42) + Vector3(0.0, 0.12, 0.0)
	var peak_pos: Vector3 = origin_pos + lunge_offset
	_play_anim(_anim_attack if not _anim_attack.is_empty() else _anim_idle)

	var half_dur: float = 0.11
	var elapsed: float = 0.0
	while elapsed < half_dur:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		position = origin_pos.lerp(peak_pos, clampf(elapsed / half_dur, 0.0, 1.0))

	elapsed = 0.0
	while elapsed < half_dur:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		position = peak_pos.lerp(origin_pos, clampf(elapsed / half_dur, 0.0, 1.0))

	position = origin_pos
	_play_anim(_anim_idle)


## 击退 / 拉拽位移演出（含高台坠落弧线、撞墙/撞人回弹与坠涧表现）。
func animate_displacement(disp: DisplacementResult, map_data: HexMapData, is_lethal: bool) -> void:
	if disp == null or not disp.triggered or map_data == null:
		return

	var current_pos: Vector3 = position
	for coord: Vector2i in disp.path_coords:
		var next_tile: HexTileData = map_data.get_tile(coord)
		if next_tile == null:
			continue
		var next_pos: Vector3 = next_tile.get_world_center()
		var is_drop: bool = (current_pos.y - next_pos.y) > 0.35
		var dur: float = 0.22 if is_drop else 0.15
		var peak_y: float = maxf(current_pos.y, next_pos.y) + (0.42 if is_drop else 0.24)
		var ctrl_y: float = 2.0 * peak_y - 0.5 * (current_pos.y + next_pos.y)
		var ctrl_pos: Vector3 = Vector3((current_pos.x + next_pos.x) * 0.5, ctrl_y, (current_pos.z + next_pos.z) * 0.5)

		var elapsed: float = 0.0
		while elapsed < dur:
			await get_tree().process_frame
			elapsed += get_process_delta_time()
			var t: float = clampf(elapsed / dur, 0.0, 1.0)
			var inv: float = 1.0 - t
			position = (inv * inv) * current_pos + (2.0 * inv * t) * ctrl_pos + (t * t) * next_pos

		position = next_pos
		current_pos = next_pos

	if disp.hit_wall or disp.hit_unit != null:
		var obstacle_coord: Vector2i = disp.wall_coord if disp.hit_wall else disp.hit_unit.coord
		var obs_tile: HexTileData = map_data.get_tile(obstacle_coord)
		if obs_tile != null:
			var obs_pos: Vector3 = obs_tile.get_world_center()
			var dir_xz: Vector3 = Vector3(obs_pos.x - current_pos.x, 0.0, obs_pos.z - current_pos.z).normalized()
			var slam_pos: Vector3 = current_pos + dir_xz * 0.42 + Vector3(0.0, 0.12, 0.0)
			var half_dur: float = 0.09
			var elapsed: float = 0.0
			while elapsed < half_dur:
				await get_tree().process_frame
				elapsed += get_process_delta_time()
				position = current_pos.lerp(slam_pos, clampf(elapsed / half_dur, 0.0, 1.0))
			elapsed = 0.0
			while elapsed < half_dur:
				await get_tree().process_frame
				elapsed += get_process_delta_time()
				position = slam_pos.lerp(current_pos, clampf(elapsed / half_dur, 0.0, 1.0))
			position = current_pos

	if disp.hit_cliff:
		var plunge_start: Vector3 = position
		var plunge_end: Vector3 = plunge_start + Vector3(0.0, -1.35, 0.0)
		var plunge_dur: float = 0.26
		var elapsed: float = 0.0
		while elapsed < plunge_dur:
			await get_tree().process_frame
			elapsed += get_process_delta_time()
			var t: float = clampf(elapsed / plunge_dur, 0.0, 1.0)
			position = plunge_start.lerp(plunge_end, t * t)

		if is_lethal:
			visible = false
			return

		var ledge_tile: HexTileData = map_data.get_tile(disp.final_coord)
		if ledge_tile != null:
			var ledge_pos: Vector3 = ledge_tile.get_world_center()
			elapsed = 0.0
			while elapsed < 0.22:
				await get_tree().process_frame
				elapsed += get_process_delta_time()
				position = plunge_end.lerp(ledge_pos, clampf(elapsed / 0.22, 0.0, 1.0))
			position = ledge_pos


## 受击震颤 / 闪红 / 战败退场演出。
func animate_hit_reaction(is_break: bool, is_lethal: bool) -> void:
	refresh_status_display()
	var origin_pos: Vector3 = position
	var shake_dur: float = 0.28 if is_break else 0.18
	var shake_amp: float = 0.16 if is_break else 0.09
	var elapsed: float = 0.0

	if _figure_sprite != null:
		_figure_sprite.modulate = Color(1.45, 0.65, 0.60, 1.0)

	while elapsed < shake_dur:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		var decay: float = 1.0 - clampf(elapsed / shake_dur, 0.0, 1.0)
		var jitter: float = sin(elapsed * 58.0) * shake_amp * decay
		position = origin_pos + Vector3(jitter, 0.0, jitter * 0.5)

	if _figure_sprite != null:
		_figure_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
	position = origin_pos

	if is_lethal:
		var fall_dur: float = 0.30
		elapsed = 0.0
		while elapsed < fall_dur:
			await get_tree().process_frame
			elapsed += get_process_delta_time()
			var t: float = clampf(elapsed / fall_dur, 0.0, 1.0)
			if _figure_sprite != null:
				_figure_sprite.modulate.a = lerpf(1.0, 0.0, t)
			scale = Vector3.ONE * lerpf(1.0, 0.65, t)
		visible = false


func _build_tactical_figure() -> void:
	for child: Node in get_children():
		child.queue_free()

	var is_ally: bool = unit_data.is_player()

	# 1. 古风阵营圆环底座（青玉鎏金 = 我方，赤炎玄铁 = 敌方）
	var ring_mat: StandardMaterial3D = StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.76, 0.64, 0.38, 0.94) if is_ally else Color(0.72, 0.28, 0.24, 0.94)
	ring_mat.metallic = 0.55
	ring_mat.roughness = 0.35

	var inner_disc_mat: StandardMaterial3D = StandardMaterial3D.new()
	inner_disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	inner_disc_mat.albedo_color = Color(0.16, 0.48, 0.52, 0.38) if is_ally else Color(0.56, 0.16, 0.16, 0.38)
	inner_disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var inner_disc: MeshInstance3D = MeshInstance3D.new()
	inner_disc.name = "FactionDisc"
	inner_disc.mesh = HexTileMeshBuilder.build_hex_cap_mesh(0.46, 0.018, inner_disc_mat)
	inner_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inner_disc)

	var base_ring: MeshInstance3D = MeshInstance3D.new()
	base_ring.name = "BaseDisc"
	base_ring.mesh = HexTileMeshBuilder.build_hex_ring_mesh(0.45, 0.54, 0.022, ring_mat)
	base_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(base_ring)

	# 2. 正面六向朝向金标箭头（沿局部 +Z 明确指示正前方，方便侧击/背击博弈）
	var arrow_mat: StandardMaterial3D = StandardMaterial3D.new()
	arrow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	arrow_mat.albedo_color = Color(0.98, 0.84, 0.42, 0.96) if is_ally else Color(0.98, 0.44, 0.34, 0.96)
	arrow_mat.emission_enabled = true
	arrow_mat.emission = arrow_mat.albedo_color
	arrow_mat.emission_energy_multiplier = 1.25
	arrow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var arrow_mesh: PrismMesh = PrismMesh.new()
	arrow_mesh.size = Vector3(0.26, 0.30, 0.05)
	var arrow_node: MeshInstance3D = MeshInstance3D.new()
	arrow_node.name = "FacingArrow"
	arrow_node.mesh = arrow_mesh
	arrow_node.material_override = arrow_mat
	arrow_node.position = Vector3(0.0, 0.045, 0.63)
	arrow_node.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	arrow_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(arrow_node)

	# 3. 角色主体根节点
	_body_pivot = Node3D.new()
	_body_pivot.name = "BodyPivot"
	add_child(_body_pivot)

	if _tex_front != null:
		_figure_sprite = Sprite3D.new()
		_figure_sprite.name = "FigureSprite"
		_figure_sprite.texture = _tex_front
		_figure_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		_figure_sprite.shaded = true
		_figure_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
		_figure_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var px_size: float = FIGURE_WORLD_HEIGHT / FIGURE_TEX_HEIGHT
		_figure_sprite.pixel_size = px_size
		_base_sprite_y = 0.025 + FIGURE_BOOT_FROM_CENTER_PX * px_size
		_figure_sprite.position = Vector3(0.0, _base_sprite_y, 0.0)
		_body_pivot.add_child(_figure_sprite)
	else:
		# 优雅降级白模（若未来新增测试单位尚未配置四向贴图）
		var fallback_cyl: MeshInstance3D = MeshInstance3D.new()
		var cm: CylinderMesh = CylinderMesh.new()
		cm.top_radius = 0.22
		cm.bottom_radius = 0.30
		cm.height = 1.15
		fallback_cyl.mesh = cm
		var fm: StandardMaterial3D = StandardMaterial3D.new()
		fm.albedo_color = unit_data.primary_color
		fallback_cyl.material_override = fm
		fallback_cyl.position = Vector3(0.0, 0.60, 0.0)
		_body_pivot.add_child(fallback_cyl)

	# 3b. 若已提供真 3D 角色模型（GLB），优先使用模型并隐藏手绘立牌
	if _try_build_3d_model():
		if _figure_sprite != null:
			_figure_sprite.visible = false

	# 4. 当前行动单位脚下脉冲鎏金光环
	_active_ring_mat = StandardMaterial3D.new()
	_active_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_active_ring_mat.albedo_color = Color(1.0, 0.88, 0.38, 0.94)
	_active_ring_mat.emission_enabled = true
	_active_ring_mat.emission = Color(1.0, 0.82, 0.28)
	_active_ring_mat.emission_energy_multiplier = 1.7
	_active_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	_active_ring = MeshInstance3D.new()
	_active_ring.name = "ActiveTurnRing"
	_active_ring.mesh = HexTileMeshBuilder.build_hex_ring_mesh(
		HexMath.HEX_RADIUS * 0.58,
		HexMath.HEX_RADIUS * 0.72,
		0.030,
		_active_ring_mat
	)
	_active_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_active_ring.visible = false
	add_child(_active_ring)

	# 5. 《三角战略》风格紧凑头顶双层微条（气血 + 护体）与雅致姓名牌
	_bar_sprite = Sprite3D.new()
	_bar_sprite.name = "OverheadBar"
	_bar_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bar_sprite.shaded = false
	_bar_sprite.no_depth_test = false
	_bar_sprite.pixel_size = 0.0056
	_bar_sprite.position = Vector3(0.0, 1.92, 0.0)
	_bar_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bar_sprite)

	var serif_font: Font = _get_serif_font()

	_name_label = Label3D.new()
	_name_label.name = "NameLabel"
	_name_label.position = Vector3(0.0, 2.12, 0.0)
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	if serif_font != null:
		_name_label.font = serif_font
	_name_label.font_size = 26
	_name_label.outline_size = 8
	_name_label.outline_modulate = Color(0.06, 0.06, 0.08, 0.94)
	_name_label.pixel_size = 0.0062
	add_child(_name_label)

	_status_label = Label3D.new()
	_status_label.name = "StatusLabel"
	_status_label.position = Vector3(0.0, 2.30, 0.0)
	_status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	if serif_font != null:
		_status_label.font = serif_font
	_status_label.font_size = 24
	_status_label.outline_size = 7
	_status_label.outline_modulate = Color(0.06, 0.06, 0.08, 0.95)
	_status_label.pixel_size = 0.0065
	add_child(_status_label)

	_update_directional_sprite_for_camera()
	refresh_status_display()


# ==================== 真 3D 角色模型（GLB）接入 ====================

## 加载 unit_data.model_path 指向的 GLB：自动按身高缩放、脚底贴地，并识别 idle / walk / attack 动画。
func _try_build_3d_model() -> bool:
	if unit_data == null or unit_data.model_path.is_empty() or not ResourceLoader.exists(unit_data.model_path):
		return false
	var ps: PackedScene = load(unit_data.model_path) as PackedScene
	if ps == null:
		return false
	var inst: Node3D = ps.instantiate() as Node3D
	if inst == null:
		return false

	var aabb: AABB = _accumulate_aabb(inst, Transform3D.IDENTITY)
	var height: float = maxf(0.01, aabb.size.y)
	var s: float = FIGURE_WORLD_HEIGHT / height
	_model_root = Node3D.new()
	_model_root.name = "Model3D"
	_model_root.scale = Vector3.ONE * s
	_model_root.position = Vector3(-aabb.get_center().x * s, 0.025 - aabb.position.y * s, -aabb.get_center().z * s)
	_model_root.add_child(inst)
	_body_pivot.add_child(_model_root)
	_set_shadows_recursive(inst)

	_anim_player = _find_anim_player(inst)
	if _anim_player != null:
		for anim_name: StringName in _anim_player.get_animation_list():
			var lower: String = String(anim_name).to_lower()
			if _anim_idle.is_empty() and (lower.contains("idle") or lower.contains("stand")):
				_anim_idle = String(anim_name)
			elif _anim_walk.is_empty() and (lower.contains("walk") or lower.contains("run")):
				_anim_walk = String(anim_name)
			elif _anim_attack.is_empty() and (lower.contains("attack") or lower.contains("slash") or lower.contains("punch")):
				_anim_attack = String(anim_name)
		if _anim_idle.is_empty() and _anim_player.get_animation_list().size() > 0:
			_anim_idle = String(_anim_player.get_animation_list()[0])
		_play_anim(_anim_idle)
	return true


func _accumulate_aabb(node: Node, xf: Transform3D) -> AABB:
	var result: AABB = AABB()
	var has: bool = false
	var local_xf: Transform3D = xf
	if node is Node3D:
		local_xf = xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		result = local_xf * mi.get_aabb()
		has = true
	for child: Node in node.get_children():
		var sub: AABB = _accumulate_aabb(child, local_xf)
		if sub.size == Vector3.ZERO:
			continue
		if has:
			result = result.merge(sub)
		else:
			result = sub
			has = true
	return result


func _set_shadows_recursive(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for child: Node in node.get_children():
		_set_shadows_recursive(child)


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child: Node in node.get_children():
		var found: AnimationPlayer = _find_anim_player(child)
		if found != null:
			return found
	return null


func _play_anim(anim_name: String) -> void:
	if _anim_player == null or anim_name.is_empty():
		return
	if _anim_player.current_animation != anim_name:
		_anim_player.play(anim_name, 0.15)
