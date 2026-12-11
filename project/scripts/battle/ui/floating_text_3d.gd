class_name FloatingText3D
extends Label3D

## 战斗 3D 伤害与破防状态飘字（广告牌朝向镜头，弹起后缓动淡出并自动销毁）。

var _lifetime: float = 1.15
var _elapsed: float = 0.0
var _start_pos: Vector3 = Vector3.ZERO
var _rise_height: float = 1.15
var _base_color: Color = Color.WHITE


static func spawn(
	parent: Node,
	world_pos: Vector3,
	text_value: String,
	color: Color,
	font_px: int = 44,
	lifetime: float = 1.25,
	rise_height: float = 1.15
) -> FloatingText3D:
	var popup: FloatingText3D = FloatingText3D.new()
	popup.text = text_value
	popup.font_size = font_px
	popup.outline_size = 12
	popup.outline_modulate = Color(0.05, 0.06, 0.08, 0.96)
	popup.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	popup.no_depth_test = true
	popup.pixel_size = 0.011
	popup.modulate = color
	popup.position = world_pos

	popup._start_pos = world_pos
	popup._base_color = color
	popup._lifetime = lifetime
	popup._rise_height = rise_height

	parent.add_child(popup)
	return popup


func _process(delta: float) -> void:
	_elapsed += delta
	var t: float = clampf(_elapsed / _lifetime, 0.0, 1.0)
	var ease_out: float = 1.0 - pow(1.0 - t, 3.0)

	position = _start_pos + Vector3(0.0, _rise_height * ease_out, 0.0)

	var pop_scale: float = 1.28 if t < 0.16 else lerpf(1.28, 0.96, (t - 0.16) / 0.84)
	scale = Vector3.ONE * pop_scale

	var alpha: float = 1.0 if t < 0.62 else clampf(1.0 - (t - 0.62) / 0.38, 0.0, 1.0)
	modulate = Color(_base_color.r, _base_color.g, _base_color.b, alpha)
	outline_modulate = Color(0.05, 0.06, 0.08, alpha * 0.96)

	if t >= 1.0:
		queue_free()
