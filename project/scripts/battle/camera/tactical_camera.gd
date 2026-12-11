class_name TacticalCamera
extends Node3D

## 战棋 3D 战术镜头控制器。
## 支持右键拖动 / Q E 旋转、中键拖动 / WASD 平移、滚轮缩放、R F 俯仰角调节与空格重置。

@export var pan_speed: float = 11.0
@export var key_rotate_speed_deg: float = 85.0
@export var key_pitch_speed_deg: float = 48.0
@export var mouse_rotate_sensitivity: float = 0.0055
@export var mouse_pan_sensitivity: float = 0.018
@export var zoom_step: float = 1.8
@export var min_zoom: float = 6.5
@export var max_zoom: float = 28.0
@export var min_pitch_deg: float = -72.0
@export var max_pitch_deg: float = -24.0
@export var smooth_speed: float = 10.0
@export var keyboard_pan_enabled: bool = true

var follow_target: Node3D = null

var _pitch_pivot: Node3D = null
var _camera: Camera3D = null

var _target_position: Vector3 = Vector3.ZERO
var _target_yaw: float = deg_to_rad(-35.0)
var _target_pitch: float = deg_to_rad(-44.0)
var _target_zoom: float = 17.5

var _default_position: Vector3 = Vector3.ZERO
var _default_yaw: float = deg_to_rad(-35.0)
var _default_pitch: float = deg_to_rad(-44.0)
var _default_zoom: float = 17.5

var _pan_min_xz: Vector2 = Vector2(-20.0, -20.0)
var _pan_max_xz: Vector2 = Vector2(20.0, 20.0)

var _is_rotating: bool = false
var _is_panning: bool = false


func _ready() -> void:
	_pitch_pivot = get_node_or_null("PitchPivot") as Node3D
	if _pitch_pivot == null:
		_pitch_pivot = Node3D.new()
		_pitch_pivot.name = "PitchPivot"
		add_child(_pitch_pivot)

	_camera = _pitch_pivot.get_node_or_null("Camera3D") as Camera3D
	if _camera == null:
		_camera = Camera3D.new()
		_camera.name = "Camera3D"
		_camera.fov = 42.0
		_camera.near = 0.1
		_camera.far = 200.0
		_pitch_pivot.add_child(_camera)

	_camera.current = true
	_apply_transforms_immediate()


func get_camera() -> Camera3D:
	return _camera


func is_dragging() -> bool:
	return _is_rotating or _is_panning


func focus_on_bounds(bounds: AABB) -> void:
	var center: Vector3 = bounds.get_center()
	_default_position = Vector3(center.x, 0.55, center.z)
	_default_yaw = deg_to_rad(-20.0)
	_default_pitch = deg_to_rad(-37.0)
	var span: float = maxf(bounds.size.x, bounds.size.z)
	_default_zoom = clampf(span * 0.88, min_zoom, max_zoom)

	var margin: float = 2.5
	_pan_min_xz = Vector2(bounds.position.x - margin, bounds.position.z - margin)
	_pan_max_xz = Vector2(bounds.end.x + margin, bounds.end.z + margin)

	_target_position = _default_position
	_target_yaw = _default_yaw
	_target_pitch = _default_pitch
	_target_zoom = _default_zoom
	_apply_transforms_immediate()


func orbit_by_degrees(delta_deg: float, immediate: bool = false) -> void:
	_target_yaw += deg_to_rad(delta_deg)
	if immediate:
		_apply_transforms_immediate()


func reset_view() -> void:
	_target_position = _default_position
	_target_yaw = _default_yaw
	_target_pitch = _default_pitch
	_target_zoom = _default_zoom


func focus_on_point(world_pos: Vector3) -> void:
	_target_position = Vector3(world_pos.x, 0.4, world_pos.z)
	_clamp_target_position()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_is_rotating = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_is_panning = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_target_zoom = clampf(_target_zoom - zoom_step, min_zoom, max_zoom)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_target_zoom = clampf(_target_zoom + zoom_step, min_zoom, max_zoom)

	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if _is_rotating:
			_target_yaw -= mm.relative.x * mouse_rotate_sensitivity
			_target_pitch = clampf(
				_target_pitch - mm.relative.y * mouse_rotate_sensitivity * 0.75,
				deg_to_rad(min_pitch_deg),
				deg_to_rad(max_pitch_deg)
			)
		elif _is_panning:
			var scale_factor: float = mouse_pan_sensitivity * (_target_zoom / 15.0)
			var right_dir: Vector3 = Vector3(cos(rotation.y), 0.0, -sin(rotation.y))
			var forward_dir: Vector3 = Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))
			_target_position -= right_dir * (mm.relative.x * scale_factor)
			_target_position += forward_dir * (mm.relative.y * scale_factor)
			_clamp_target_position()

	elif event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo:
			if key_ev.keycode == KEY_SPACE or key_ev.keycode == KEY_HOME:
				reset_view()


func _process(delta: float) -> void:
	_handle_keyboard_controls(delta)
	if follow_target != null and is_instance_valid(follow_target):
		var fp: Vector3 = follow_target.global_position
		_target_position = Vector3(fp.x, fp.y + 0.6, fp.z)
	_clamp_target_position()

	var weight: float = 1.0 - exp(-smooth_speed * delta)
	position = position.lerp(_target_position, weight)
	rotation.y = lerp_angle(rotation.y, _target_yaw, weight)
	if _pitch_pivot != null:
		_pitch_pivot.rotation.x = lerpf(_pitch_pivot.rotation.x, _target_pitch, weight)
	if _camera != null:
		_camera.position.z = lerpf(_camera.position.z, _target_zoom, weight)


func _handle_keyboard_controls(delta: float) -> void:
	var pan_input: Vector2 = Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		pan_input.y += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		pan_input.y -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		pan_input.x += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		pan_input.x -= 1.0

	if pan_input != Vector2.ZERO and keyboard_pan_enabled:
		pan_input = pan_input.normalized()
		var right_dir: Vector3 = Vector3(cos(rotation.y), 0.0, -sin(rotation.y))
		var forward_dir: Vector3 = Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))
		var zoom_scale: float = clampf(_target_zoom / 15.0, 0.55, 1.8)
		_target_position += (right_dir * pan_input.x + forward_dir * pan_input.y) * (pan_speed * zoom_scale * delta)

	if Input.is_key_pressed(KEY_Q):
		_target_yaw += deg_to_rad(key_rotate_speed_deg) * delta
	if Input.is_key_pressed(KEY_E):
		_target_yaw -= deg_to_rad(key_rotate_speed_deg) * delta

	if Input.is_key_pressed(KEY_R):
		_target_pitch = clampf(
			_target_pitch - deg_to_rad(key_pitch_speed_deg) * delta,
			deg_to_rad(min_pitch_deg),
			deg_to_rad(max_pitch_deg)
		)
	if Input.is_key_pressed(KEY_F):
		_target_pitch = clampf(
			_target_pitch + deg_to_rad(key_pitch_speed_deg) * delta,
			deg_to_rad(min_pitch_deg),
			deg_to_rad(max_pitch_deg)
		)

	if Input.is_key_pressed(KEY_EQUAL) or Input.is_key_pressed(KEY_KP_ADD):
		_target_zoom = clampf(_target_zoom - zoom_step * 4.0 * delta, min_zoom, max_zoom)
	if Input.is_key_pressed(KEY_MINUS) or Input.is_key_pressed(KEY_KP_SUBTRACT):
		_target_zoom = clampf(_target_zoom + zoom_step * 4.0 * delta, min_zoom, max_zoom)


func _clamp_target_position() -> void:
	_target_position.x = clampf(_target_position.x, _pan_min_xz.x, _pan_max_xz.x)
	_target_position.z = clampf(_target_position.z, _pan_min_xz.y, _pan_max_xz.y)


func _apply_transforms_immediate() -> void:
	position = _target_position
	rotation.y = _target_yaw
	if _pitch_pivot != null:
		_pitch_pivot.rotation.x = _target_pitch
	if _camera != null:
		_camera.position = Vector3(0.0, 0.0, _target_zoom)
