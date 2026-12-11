class_name ScrollActor2D
extends Node2D

## 2.5D 手绘纵向长卷中的四向角色表现节点。
## 复用 project/assets/textures/units/<prefix>_{front,back,left,right}.png，
## 保持等比缩放、接地椭圆阴影与轻微波浪步态（无拉伸变形）。

const TARGET_HEIGHT_PX: float = 148.0
const WALK_BOB_SPEED: float = 10.5
const RUN_BOB_SPEED: float = 15.0
const WALK_BOB_AMP: float = 4.5
const RUN_BOB_AMP: float = 6.5
const WALK_SWAY_RAD: float = 0.025
const FONT_BOLD_PATH: String = "res://assets/fonts/LXGWWenKai-Bold.ttf"

var unit_data: UnitData = null
var is_enemy: bool = false
var current_facing: String = "front"

var _textures: Dictionary = {}
var _shadow_sprite: Sprite2D = null
var _body_sprite: Sprite2D = null
var _name_label: Label = null
var _base_body_offset_y: float = 0.0
var _walk_phase: float = 0.0

static var _cached_shadow_tex: Texture2D = null


func setup(data: UnitData, enemy_flag: bool = false, initial_facing: String = "front") -> void:
	unit_data = data
	is_enemy = enemy_flag
	current_facing = initial_facing
	_load_direction_textures()
	_build_visuals()
	set_facing(initial_facing)


func _load_direction_textures() -> void:
	_textures.clear()
	if unit_data == null or unit_data.sprite_prefix.is_empty():
		return
	var dirs: Array[String] = ["front", "back", "left", "right"]
	for d: String in dirs:
		var path: String = "%s_%s.png" % [unit_data.sprite_prefix, d]
		if ResourceLoader.exists(path):
			var tex: Texture2D = load(path) as Texture2D
			if tex != null:
				_textures[d] = tex


func _build_visuals() -> void:
	# 1. 柔和接地椭圆阴影
	_shadow_sprite = Sprite2D.new()
	_shadow_sprite.name = "GroundShadow"
	_shadow_sprite.texture = _get_shadow_texture()
	_shadow_sprite.position = Vector2(0.0, 2.0)
	_shadow_sprite.scale = Vector2(1.0, 0.42)
	_shadow_sprite.z_index = -1
	add_child(_shadow_sprite)

	# 2. 角色本体精灵（脚底对齐节点原点，保证 Y-Sort 精确）
	_body_sprite = Sprite2D.new()
	_body_sprite.name = "BodySprite"
	_body_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_body_sprite)

	# 3. 敌方 / NPC 雅致名牌
	if is_enemy and unit_data != null:
		_name_label = Label.new()
		_name_label.name = "NameLabel"
		_name_label.text = unit_data.display_name
		_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if ResourceLoader.exists(FONT_BOLD_PATH):
			var f: Font = load(FONT_BOLD_PATH) as Font
			if f != null:
				_name_label.add_theme_font_override("font", f)
		_name_label.add_theme_font_size_override("font_size", 15)
		_name_label.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86, 1.0))
		_name_label.add_theme_constant_override("outline_size", 5)
		_name_label.add_theme_color_override("font_outline_color", Color(0.14, 0.08, 0.07, 0.92))
		_name_label.size = Vector2(160.0, 24.0)
		_name_label.position = Vector2(-80.0, -TARGET_HEIGHT_PX - 26.0)
		add_child(_name_label)


func set_facing(dir_name: String) -> void:
	if not _textures.has(dir_name):
		if _textures.has("front"):
			dir_name = "front"
		elif not _textures.is_empty():
			var first_k: Variant = _textures.keys()[0]
			dir_name = String(first_k)
		else:
			return

	current_facing = dir_name
	var tex: Texture2D = _textures[dir_name] as Texture2D
	if _body_sprite == null or tex == null:
		return

	_body_sprite.texture = tex
	var tex_h: float = maxf(float(tex.get_height()), 1.0)
	var uniform_scale: float = TARGET_HEIGHT_PX / tex_h
	_body_sprite.scale = Vector2(uniform_scale, uniform_scale)
	# 脚底微沉 4px 贴合阴影中心
	_base_body_offset_y = -tex_h * 0.5 + 4.0 / uniform_scale
	_body_sprite.offset = Vector2(0.0, _base_body_offset_y)


func face_vector(dir: Vector2) -> void:
	if dir.length_squared() < 0.0001:
		return
	if absf(dir.x) > absf(dir.y) * 1.08:
		set_facing("right" if dir.x > 0.0 else "left")
	else:
		set_facing("back" if dir.y < 0.0 else "front")


func play_walk(walking: bool, delta: float, is_running: bool = false) -> void:
	if _body_sprite == null:
		return
	if walking:
		var spd: float = RUN_BOB_SPEED if is_running else WALK_BOB_SPEED
		var amp: float = RUN_BOB_AMP if is_running else WALK_BOB_AMP
		_walk_phase += delta * spd
		var bob_y: float = -absf(sin(_walk_phase)) * amp
		_body_sprite.position.y = lerpf(_body_sprite.position.y, bob_y, minf(1.0, delta * 18.0))
		_body_sprite.rotation = lerpf(_body_sprite.rotation, sin(_walk_phase) * WALK_SWAY_RAD, minf(1.0, delta * 14.0))
		if _shadow_sprite != null:
			var s_shrink: float = 1.0 - absf(sin(_walk_phase)) * 0.08
			_shadow_sprite.scale = Vector2(s_shrink, 0.42 * s_shrink)
	else:
		_walk_phase = 0.0
		_body_sprite.position.y = lerpf(_body_sprite.position.y, 0.0, minf(1.0, delta * 14.0))
		_body_sprite.rotation = lerpf(_body_sprite.rotation, 0.0, minf(1.0, delta * 14.0))
		if _shadow_sprite != null:
			_shadow_sprite.scale = _shadow_sprite.scale.lerp(Vector2(1.0, 0.42), minf(1.0, delta * 14.0))


static func _get_shadow_texture() -> Texture2D:
	if _cached_shadow_tex != null:
		return _cached_shadow_tex
	var size: int = 72
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half: float = float(size) * 0.5
	for y: int in range(size):
		for x: int in range(size):
			var dx: float = (float(x) + 0.5 - half) / half
			var dy: float = (float(y) + 0.5 - half) / half
			var d: float = sqrt(dx * dx + dy * dy)
			var a: float = clampf(1.0 - d, 0.0, 1.0)
			a = a * a * 0.46
			img.set_pixel(x, y, Color(0.08, 0.06, 0.05, a))
	_cached_shadow_tex = ImageTexture.create_from_image(img)
	return _cached_shadow_tex
