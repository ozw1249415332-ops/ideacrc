class_name BattleHUD
extends Control

## 《三角战略》式轻量战斗界面（表现层，纯代码构建）。
## - 左下：当前行动角色大幅抠图立绘 + 姓名 / 气血 / 护体 + 紧贴其旁的武学指令列表（状态与指令合为一组）；
## - 右下：悬停目标的抠图立绘 + 状态，出招前显示伤害预测（血条上闪烁的预计损失段）；
## - 左上：关卡名、阶段提示与行动顺序头像；右上：轻巧的视角与系统按钮。
## 不使用厚重贴图框，仅以柔和暗角渐变、细金线与描边文字承载信息，最大化战场视野。

signal skill_pressed(index: int)
signal end_turn_pressed
signal undo_pressed
signal orbit_requested(delta_deg: float)
signal focus_pressed
signal auto_ai_pressed
signal restart_pressed
signal inner_arts_pressed
signal menu_pressed

const FONT_BOLD_PATH: String = "res://assets/fonts/NotoSerifCJKsc-SemiBold.otf"
const COL_GOLD: Color = Color(0.96, 0.83, 0.52)
const COL_TEXT: Color = Color(0.97, 0.94, 0.87)
const COL_SUB: Color = Color(0.80, 0.76, 0.68)
const COL_HP_ALLY: Color = Color(0.40, 0.86, 0.56)
const COL_HP_ENEMY: Color = Color(0.92, 0.34, 0.28)
const COL_GUARD: Color = Color(0.44, 0.80, 0.94)
const COL_LOSS: Color = Color(1.0, 0.86, 0.40)

var _font: Font = null
var _tex_cache: Dictionary = {}
var _pulse_t: float = 0.0

var _stage_title: Label = null
var _stage_sub: Label = null
var _phase_label: Label = null
var _turn_row: HBoxContainer = null
var _tile_label: Label = null
var _auto_btn: Button = null
var _menu_btn: Button = null
var _inner_btn: Button = null

var _active_root: Control = null
var _active_figure: TextureRect = null
var _active_name: Label = null
var _active_title: Label = null
var _active_hp_bar: Control = null
var _active_hp_lbl: Label = null
var _active_guard_bar: Control = null
var _active_guard_lbl: Label = null
var _active_meta: Label = null
var _cmd_box: VBoxContainer = null
var _cmd_move_lbl: Label = null
var _cmd_rows: Array[Button] = []
var _cmd_icons: Array[TextureRect] = []
var _cmd_names: Array[Label] = []
var _cmd_keys: Array[Label] = []
var _enemy_turn_lbl: Label = null

var _target_root: Control = null
var _target_figure: TextureRect = null
var _target_name: Label = null
var _target_title: Label = null
var _target_hp_bar: Control = null
var _target_hp_lbl: Label = null
var _target_guard_bar: Control = null
var _target_guard_lbl: Label = null
var _target_forecast: RichTextLabel = null
var _target_forecast_title: Label = null


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(FONT_BOLD_PATH):
		_font = load(FONT_BOLD_PATH) as Font
	_build_top_left()
	_build_top_right()
	_build_active_cluster()
	_build_target_cluster()
	hide_target()


func _process(delta: float) -> void:
	_pulse_t += delta
	if _target_root != null and _target_root.visible:
		var back: ProgressBar = _target_hp_bar.get_node("Back") as ProgressBar
		var a: float = 0.55 + 0.45 * sin(_pulse_t * 7.0)
		back.modulate = Color(1.0, 1.0, 1.0, a)
		var gback: ProgressBar = _target_guard_bar.get_node("Back") as ProgressBar
		gback.modulate = Color(1.0, 1.0, 1.0, a)


# ==================== 工具 ====================

func _tex(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	if not ResourceLoader.exists(path):
		return null
	var t: Texture2D = load(path) as Texture2D
	if t != null:
		_tex_cache[path] = t
	return t


func _label(text: String, size: int, color: Color, outline: int = 6) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _font != null:
		l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.05, 0.92))
	return l


func _flat_style(bg: Color, border: Color, bw_left: int, radius: int) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.border_width_left = bw_left
	s.border_width_top = 0
	s.border_width_right = 0
	s.border_width_bottom = 0
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_left = radius
	s.corner_radius_bottom_right = radius
	s.content_margin_left = 10.0
	s.content_margin_right = 10.0
	s.content_margin_top = 4.0
	s.content_margin_bottom = 4.0
	return s


func _make_vignette(from_right: bool) -> TextureRect:
	var g: Gradient = Gradient.new()
	g.set_color(0, Color(0.02, 0.03, 0.05, 0.72))
	g.set_color(1, Color(0.02, 0.03, 0.05, 0.0))
	g.add_point(0.5, Color(0.02, 0.03, 0.05, 0.38))
	var gt: GradientTexture2D = GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(1.0, 1.0) if from_right else Vector2(0.0, 1.0)
	gt.fill_to = Vector2(1.0, 0.0) if from_right else Vector2(0.0, 0.0)
	gt.width = 256
	gt.height = 128
	var tr: TextureRect = TextureRect.new()
	tr.texture = gt
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


func _make_bar(fill: Color, h: float) -> Control:
	var holder: Control = Control.new()
	holder.custom_minimum_size = Vector2(0.0, h)
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = Color(0.04, 0.05, 0.07, 0.78)
	bg.border_color = Color(0.86, 0.74, 0.48, 0.55)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(2)

	var back: ProgressBar = ProgressBar.new()
	back.name = "Back"
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.show_percentage = false
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back_fill: StyleBoxFlat = StyleBoxFlat.new()
	back_fill.bg_color = COL_LOSS
	back_fill.set_corner_radius_all(2)
	back.add_theme_stylebox_override("background", bg)
	back.add_theme_stylebox_override("fill", back_fill)
	holder.add_child(back)

	var front: ProgressBar = ProgressBar.new()
	front.name = "Front"
	front.set_anchors_preset(Control.PRESET_FULL_RECT)
	front.show_percentage = false
	front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var front_fill: StyleBoxFlat = StyleBoxFlat.new()
	front_fill.bg_color = fill
	front_fill.set_corner_radius_all(2)
	front_fill.border_color = fill.lightened(0.35)
	front_fill.border_width_top = 1
	front.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	front.add_theme_stylebox_override("fill", front_fill)
	holder.add_child(front)
	return holder


func _set_bar(bar: Control, cur: int, after: int, max_v: int, fill: Color) -> void:
	var back: ProgressBar = bar.get_node("Back") as ProgressBar
	var front: ProgressBar = bar.get_node("Front") as ProgressBar
	back.max_value = float(maxi(1, max_v))
	front.max_value = float(maxi(1, max_v))
	back.value = float(clampi(cur, 0, max_v))
	front.value = float(clampi(after, 0, max_v))
	var fs: StyleBoxFlat = front.get_theme_stylebox("fill") as StyleBoxFlat
	if fs != null:
		fs.bg_color = fill
		fs.border_color = fill.lightened(0.35)
	if after >= cur:
		back.modulate = Color(1.0, 1.0, 1.0, 0.0)


func _pill_button(text: String) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	if _font != null:
		b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", COL_TEXT)
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.78))
	var n: StyleBoxFlat = StyleBoxFlat.new()
	n.bg_color = Color(0.03, 0.04, 0.06, 0.50)
	n.border_color = Color(0.92, 0.80, 0.52, 0.40)
	n.set_border_width_all(1)
	n.set_corner_radius_all(14)
	n.content_margin_left = 12.0
	n.content_margin_right = 12.0
	n.content_margin_top = 4.0
	n.content_margin_bottom = 4.0
	var h: StyleBoxFlat = n.duplicate() as StyleBoxFlat
	h.bg_color = Color(0.10, 0.08, 0.06, 0.78)
	h.border_color = Color(1.0, 0.86, 0.52, 0.85)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("disabled", n)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return b


# ==================== 构建 ====================

func _build_top_left() -> void:
	var box: VBoxContainer = VBoxContainer.new()
	box.position = Vector2(26.0, 18.0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 4)
	add_child(box)

	var title_row: HBoxContainer = HBoxContainer.new()
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_theme_constant_override("separation", 14)
	box.add_child(title_row)
	_stage_title = _label("林间古道 · 清溪破阵", 20, COL_TEXT, 7)
	title_row.add_child(_stage_title)
	_stage_sub = _label("", 13, COL_GOLD, 5)
	_stage_sub.size_flags_vertical = Control.SIZE_SHRINK_END
	title_row.add_child(_stage_sub)

	var line: ColorRect = ColorRect.new()
	line.custom_minimum_size = Vector2(420.0, 1.0)
	line.color = Color(0.95, 0.82, 0.52, 0.55)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(line)

	_phase_label = _label("", 14, COL_TEXT, 5)
	box.add_child(_phase_label)

	var spacer: Control = Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 6.0)
	box.add_child(spacer)

	_turn_row = HBoxContainer.new()
	_turn_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_turn_row.add_theme_constant_override("separation", 6)
	box.add_child(_turn_row)


func _build_top_right() -> void:
	var box: VBoxContainer = VBoxContainer.new()
	box.anchor_left = 1.0
	box.anchor_right = 1.0
	box.offset_left = -760.0
	box.offset_right = -24.0
	box.offset_top = 18.0
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 8)
	add_child(box)

	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)

	var b_left: Button = _pill_button("↺ Q")
	b_left.pressed.connect(func() -> void: orbit_requested.emit(45.0))
	row.add_child(b_left)
	var b_right: Button = _pill_button("E ↻")
	b_right.pressed.connect(func() -> void: orbit_requested.emit(-45.0))
	row.add_child(b_right)
	var b_focus: Button = _pill_button("定位 V")
	b_focus.pressed.connect(func() -> void: focus_pressed.emit())
	row.add_child(b_focus)
	_auto_btn = _pill_button("敌方 自动")
	_auto_btn.pressed.connect(func() -> void: auto_ai_pressed.emit())
	row.add_child(_auto_btn)
	var b_restart: Button = _pill_button("重开")
	b_restart.pressed.connect(func() -> void: restart_pressed.emit())
	row.add_child(b_restart)
	_inner_btn = _pill_button("内功 I")
	_inner_btn.pressed.connect(func() -> void: inner_arts_pressed.emit())
	row.add_child(_inner_btn)
	_menu_btn = _pill_button("江湖录 Tab")
	_menu_btn.pressed.connect(func() -> void: menu_pressed.emit())
	row.add_child(_menu_btn)

	_tile_label = _label("", 13, COL_SUB, 5)
	_tile_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_tile_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_tile_label)


func _build_active_cluster() -> void:
	var vign: TextureRect = _make_vignette(false)
	vign.anchor_top = 1.0
	vign.anchor_bottom = 1.0
	vign.offset_top = -460.0
	vign.offset_right = 1080.0
	add_child(vign)

	_active_root = Control.new()
	_active_root.anchor_top = 1.0
	_active_root.anchor_bottom = 1.0
	_active_root.offset_top = -300.0
	_active_root.offset_right = 900.0
	_active_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_active_root)

	_active_figure = TextureRect.new()
	_active_figure.position = Vector2(-10.0, -150.0)
	_active_figure.size = Vector2(340.0, 450.0)
	_active_figure.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_active_figure.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_active_figure.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_active_root.add_child(_active_figure)

	var info: VBoxContainer = VBoxContainer.new()
	info.position = Vector2(290.0, 96.0)
	info.size = Vector2(300.0, 180.0)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_theme_constant_override("separation", 5)
	_active_root.add_child(info)

	_active_name = _label("", 32, COL_TEXT, 8)
	info.add_child(_active_name)
	_active_title = _label("", 13, COL_GOLD, 5)
	info.add_child(_active_title)

	var hp_row: HBoxContainer = HBoxContainer.new()
	hp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_row.add_theme_constant_override("separation", 8)
	info.add_child(hp_row)
	hp_row.add_child(_label("气血", 12, COL_SUB, 4))
	_active_hp_bar = _make_bar(COL_HP_ALLY, 12.0)
	_active_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_row.add_child(_active_hp_bar)
	_active_hp_lbl = _label("", 13, COL_TEXT, 4)
	_active_hp_lbl.custom_minimum_size = Vector2(70.0, 0.0)
	_active_hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hp_row.add_child(_active_hp_lbl)

	var gd_row: HBoxContainer = HBoxContainer.new()
	gd_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gd_row.add_theme_constant_override("separation", 8)
	info.add_child(gd_row)
	gd_row.add_child(_label("护体", 12, COL_SUB, 4))
	_active_guard_bar = _make_bar(COL_GUARD, 8.0)
	_active_guard_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gd_row.add_child(_active_guard_bar)
	_active_guard_lbl = _label("", 12, COL_TEXT, 4)
	_active_guard_lbl.custom_minimum_size = Vector2(70.0, 0.0)
	_active_guard_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gd_row.add_child(_active_guard_lbl)

	_active_meta = _label("", 12, COL_SUB, 4)
	info.add_child(_active_meta)

	_cmd_box = VBoxContainer.new()
	_cmd_box.position = Vector2(612.0, 44.0)
	_cmd_box.size = Vector2(262.0, 240.0)
	_cmd_box.add_theme_constant_override("separation", 4)
	_active_root.add_child(_cmd_box)

	_cmd_move_lbl = _label("", 13, COL_GOLD, 5)
	_cmd_box.add_child(_cmd_move_lbl)

	for i: int in range(4):
		var row: Button = Button.new()
		row.custom_minimum_size = Vector2(262.0, 40.0)
		row.focus_mode = Control.FOCUS_NONE
		row.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var hb: HBoxContainer = HBoxContainer.new()
		hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		hb.offset_left = 10.0
		hb.offset_right = -10.0
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_theme_constant_override("separation", 8)
		row.add_child(hb)
		var icon: TextureRect = TextureRect.new()
		icon.custom_minimum_size = Vector2(28.0, 28.0)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(icon)
		var nm: Label = _label("", 14, COL_TEXT, 4)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		hb.add_child(nm)
		var key: Label = _label("", 12, COL_SUB, 3)
		key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(key)
		_cmd_box.add_child(row)
		_cmd_rows.append(row)
		_cmd_icons.append(icon)
		_cmd_names.append(nm)
		_cmd_keys.append(key)

	_cmd_rows[0].pressed.connect(func() -> void: skill_pressed.emit(0))
	_cmd_rows[1].pressed.connect(func() -> void: skill_pressed.emit(1))
	_cmd_rows[2].pressed.connect(func() -> void: undo_pressed.emit())
	_cmd_rows[3].pressed.connect(func() -> void: end_turn_pressed.emit())

	_enemy_turn_lbl = _label("", 16, Color(1.0, 0.74, 0.66), 6)
	_enemy_turn_lbl.position = Vector2(612.0, 200.0)
	_active_root.add_child(_enemy_turn_lbl)


func _style_cmd_row(row: Button, selected: bool, accent: bool) -> void:
	var bg: Color = Color(0.03, 0.04, 0.06, 0.62)
	var border: Color = Color(0.92, 0.80, 0.52, 0.45)
	if selected:
		bg = Color(0.32, 0.13, 0.10, 0.86)
		border = Color(1.0, 0.86, 0.50, 1.0)
	elif accent:
		bg = Color(0.42, 0.12, 0.09, 0.78)
		border = Color(1.0, 0.70, 0.48, 0.9)
	var n: StyleBoxFlat = _flat_style(bg, border, 3, 3)
	var h: StyleBoxFlat = _flat_style(Color(bg.r + 0.10, bg.g + 0.07, bg.b + 0.05, minf(1.0, bg.a + 0.15)), Color(1.0, 0.88, 0.56, 1.0), 4, 3)
	row.add_theme_stylebox_override("normal", n)
	row.add_theme_stylebox_override("hover", h)
	row.add_theme_stylebox_override("pressed", h)
	row.add_theme_stylebox_override("disabled", n)


func _build_target_cluster() -> void:
	_target_root = Control.new()
	_target_root.anchor_left = 1.0
	_target_root.anchor_right = 1.0
	_target_root.anchor_top = 1.0
	_target_root.anchor_bottom = 1.0
	_target_root.offset_left = -900.0
	_target_root.offset_top = -300.0
	_target_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_target_root)

	var vign: TextureRect = _make_vignette(true)
	vign.position = Vector2(-180.0, -160.0)
	vign.size = Vector2(1080.0, 460.0)
	_target_root.add_child(vign)

	_target_figure = TextureRect.new()
	_target_figure.position = Vector2(570.0, -150.0)
	_target_figure.size = Vector2(340.0, 450.0)
	_target_figure.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_target_figure.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_target_figure.flip_h = true
	_target_figure.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_target_root.add_child(_target_figure)

	var info: VBoxContainer = VBoxContainer.new()
	info.position = Vector2(250.0, 60.0)
	info.size = Vector2(330.0, 230.0)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_theme_constant_override("separation", 5)
	_target_root.add_child(info)

	_target_forecast_title = _label("", 15, COL_GOLD, 6)
	_target_forecast_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	info.add_child(_target_forecast_title)

	_target_name = _label("", 30, COL_TEXT, 8)
	_target_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	info.add_child(_target_name)
	_target_title = _label("", 13, COL_GOLD, 5)
	_target_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	info.add_child(_target_title)

	var hp_row: HBoxContainer = HBoxContainer.new()
	hp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_row.add_theme_constant_override("separation", 8)
	info.add_child(hp_row)
	_target_hp_lbl = _label("", 13, COL_TEXT, 4)
	_target_hp_lbl.custom_minimum_size = Vector2(90.0, 0.0)
	hp_row.add_child(_target_hp_lbl)
	_target_hp_bar = _make_bar(COL_HP_ENEMY, 12.0)
	_target_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_row.add_child(_target_hp_bar)
	hp_row.add_child(_label("气血", 12, COL_SUB, 4))

	var gd_row: HBoxContainer = HBoxContainer.new()
	gd_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gd_row.add_theme_constant_override("separation", 8)
	info.add_child(gd_row)
	_target_guard_lbl = _label("", 12, COL_TEXT, 4)
	_target_guard_lbl.custom_minimum_size = Vector2(90.0, 0.0)
	gd_row.add_child(_target_guard_lbl)
	_target_guard_bar = _make_bar(COL_GUARD, 8.0)
	_target_guard_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gd_row.add_child(_target_guard_bar)
	gd_row.add_child(_label("护体", 12, COL_SUB, 4))

	_target_forecast = RichTextLabel.new()
	_target_forecast.bbcode_enabled = true
	_target_forecast.fit_content = true
	_target_forecast.scroll_active = false
	_target_forecast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_target_forecast.custom_minimum_size = Vector2(330.0, 0.0)
	if _font != null:
		_target_forecast.add_theme_font_override("normal_font", _font)
	_target_forecast.add_theme_font_size_override("normal_font_size", 13)
	_target_forecast.add_theme_color_override("default_color", COL_TEXT)
	_target_forecast.add_theme_constant_override("outline_size", 4)
	_target_forecast.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.05, 0.9))
	info.add_child(_target_forecast)


# ==================== 对外接口 ====================

func set_stage(title: String, sub: String) -> void:
	_stage_title.text = title
	_stage_sub.text = sub


func set_phase_hint(text: String, color: Color) -> void:
	_phase_label.text = text
	_phase_label.add_theme_color_override("font_color", color)


func set_tile_info(text: String) -> void:
	_tile_label.text = text


func set_auto_ai(enabled: bool) -> void:
	_auto_btn.text = "敌方 自动" if enabled else "敌方 手动"


func set_menus_enabled(enabled: bool) -> void:
	_menu_btn.disabled = not enabled
	_inner_btn.disabled = not enabled


func set_turn_order(entries: Array[Dictionary]) -> void:
	for c: Node in _turn_row.get_children():
		c.queue_free()
	for i: int in range(entries.size()):
		var e: Dictionary = entries[i]
		var u: UnitData = e["unit"] as UnitData
		var is_active: bool = bool(e.get("is_active", false))
		_turn_row.add_child(_build_turn_tile(u, is_active, i + 1))


func _build_turn_tile(u: UnitData, is_active: bool, seq: int) -> Control:
	var side: float = 58.0 if is_active else 44.0
	var tile: Control = Control.new()
	tile.custom_minimum_size = Vector2(side, side + 14.0)
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var frame: Panel = Panel.new()
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	frame.position = Vector2.ZERO
	frame.size = Vector2(side, side)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0.10, 0.14, 0.18, 0.9) if u.is_player() else Color(0.20, 0.09, 0.09, 0.9)
	st.border_color = COL_GOLD if is_active else (Color(0.50, 0.80, 0.70, 0.85) if u.is_player() else Color(0.92, 0.42, 0.36, 0.85))
	st.set_border_width_all(2 if is_active else 1)
	st.set_corner_radius_all(6)
	frame.add_theme_stylebox_override("panel", st)
	tile.add_child(frame)

	var p_tex: Texture2D = _tex(u.portrait_path)
	if p_tex != null:
		var img: TextureRect = TextureRect.new()
		img.set_anchors_preset(Control.PRESET_FULL_RECT)
		img.offset_left = 2.0
		img.offset_top = 2.0
		img.offset_right = -2.0
		img.offset_bottom = -2.0
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		img.texture = p_tex
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(img)

	var hp_ratio: float = clampf(float(u.hp) / float(maxi(1, u.max_hp)), 0.0, 1.0)
	var hp_bg: ColorRect = ColorRect.new()
	hp_bg.position = Vector2(0.0, side + 4.0)
	hp_bg.size = Vector2(side, 4.0)
	hp_bg.color = Color(0.05, 0.05, 0.07, 0.8)
	hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(hp_bg)
	var hp_fg: ColorRect = ColorRect.new()
	hp_fg.position = Vector2(0.0, side + 4.0)
	hp_fg.size = Vector2(side * hp_ratio, 4.0)
	hp_fg.color = COL_HP_ALLY if u.is_player() else COL_HP_ENEMY
	hp_fg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(hp_fg)

	if not is_active:
		var n_lbl: Label = _label(str(seq), 11, COL_TEXT, 4)
		n_lbl.position = Vector2(3.0, 0.0)
		tile.add_child(n_lbl)
	if u.is_stunned():
		var s_lbl: Label = _label("晕", 12, Color(1.0, 0.86, 0.36), 4)
		s_lbl.position = Vector2(side - 16.0, 0.0)
		tile.add_child(s_lbl)
	return tile


func set_active_unit(u: UnitData, meta_text: String, main_art_name: String) -> void:
	if u == null:
		_active_root.visible = false
		return
	_active_root.visible = true
	_active_figure.texture = _figure_texture(u)
	_active_name.text = u.display_name
	_active_title.text = "%s  ·  %s  ·  ★ %s" % [u.title, u.realm, main_art_name]
	var hp_col: Color = COL_HP_ALLY if u.is_player() else COL_HP_ENEMY
	_set_bar(_active_hp_bar, u.hp, u.hp, u.max_hp, hp_col)
	_set_bar(_active_guard_bar, u.guard, u.guard, u.max_guard, COL_GUARD)
	_active_hp_lbl.text = "%d / %d" % [u.hp, u.max_hp]
	_active_guard_lbl.text = "%d / %d" % [u.guard, u.max_guard]
	_active_meta.text = meta_text


func _figure_texture(u: UnitData) -> Texture2D:
	var full: Texture2D = _tex(u.sprite_prefix + "_front.png") if not u.sprite_prefix.is_empty() else null
	if full == null:
		return _tex(u.portrait_path)
	var at: AtlasTexture = AtlasTexture.new()
	at.atlas = full
	at.region = Rect2(36.0, 8.0, 440.0, 560.0)
	return at


## cmd 键：controllable(bool) skills(Array) selected(int) can_attack(bool) can_undo(bool) can_end(bool) end_text(String) move_text(String) enemy_text(String)
func set_commands(cmd: Dictionary) -> void:
	var controllable: bool = bool(cmd.get("controllable", false))
	_cmd_box.visible = controllable
	_enemy_turn_lbl.visible = not controllable
	_enemy_turn_lbl.text = String(cmd.get("enemy_text", ""))
	if not controllable:
		return

	_cmd_move_lbl.text = String(cmd.get("move_text", ""))
	var skills: Array = cmd.get("skills", []) as Array
	var selected: int = int(cmd.get("selected", -1))
	var can_attack: bool = bool(cmd.get("can_attack", false))

	for i: int in range(2):
		var row: Button = _cmd_rows[i]
		if i < skills.size():
			var s: SkillData = skills[i] as SkillData
			row.visible = true
			_cmd_names[i].text = s.display_name
			_cmd_keys[i].text = "[%d]" % (i + 1)
			_cmd_icons[i].texture = _tex(s.icon_path)
			row.disabled = not can_attack
			row.modulate = Color(1.0, 1.0, 1.0, 1.0 if can_attack else 0.45)
			_style_cmd_row(row, selected == i, false)
		else:
			row.visible = false

	var can_undo: bool = bool(cmd.get("can_undo", false))
	_cmd_rows[2].visible = can_undo
	_cmd_names[2].text = "撤回走位"
	_cmd_keys[2].text = "[Z]"
	_cmd_icons[2].texture = null
	_style_cmd_row(_cmd_rows[2], false, false)

	var can_end: bool = bool(cmd.get("can_end", false))
	_cmd_rows[3].disabled = not can_end
	_cmd_names[3].text = String(cmd.get("end_text", "定向待命"))
	_cmd_keys[3].text = "[Enter]"
	_cmd_icons[3].texture = null
	_style_cmd_row(_cmd_rows[3], false, true)


## preview 键（可选）：hp_after(int) guard_after(int) title(String) title_color(Color) bbcode(String)
func show_target(u: UnitData, preview: Dictionary) -> void:
	_target_root.visible = true
	_target_figure.visible = true
	_target_figure.texture = _figure_texture(u)
	_target_name.text = u.display_name
	_target_title.text = "%s  ·  %s  ·  朝%s" % [u.get_faction_label(), u.title, u.get_facing_name()]
	var hp_after: int = int(preview.get("hp_after", u.hp))
	var gd_after: int = int(preview.get("guard_after", u.guard))
	var hp_col: Color = COL_HP_ALLY if u.is_player() else COL_HP_ENEMY
	_set_bar(_target_hp_bar, u.hp, hp_after, u.max_hp, hp_col)
	_set_bar(_target_guard_bar, u.guard, gd_after, u.max_guard, COL_GUARD)
	_target_hp_lbl.text = "%d → %d" % [u.hp, hp_after] if hp_after != u.hp else "%d / %d" % [u.hp, u.max_hp]
	_target_guard_lbl.text = "%d → %d" % [u.guard, gd_after] if gd_after != u.guard else "%d / %d" % [u.guard, u.max_guard]
	_target_forecast_title.text = String(preview.get("title", ""))
	_target_forecast_title.add_theme_color_override("font_color", preview.get("title_color", COL_GOLD) as Color)
	_target_forecast.text = "[right]%s[/right]" % String(preview.get("bbcode", "")) if preview.has("bbcode") else ""
	_set_target_bars_visible(true)


func show_object_forecast(title: String, name_text: String, bbcode: String) -> void:
	_target_root.visible = true
	_target_figure.visible = false
	_target_forecast_title.text = title
	_target_forecast_title.add_theme_color_override("font_color", COL_GOLD)
	_target_name.text = name_text
	_target_title.text = "可破坏景物"
	_target_forecast.text = "[right]%s[/right]" % bbcode
	_set_target_bars_visible(false)


func _set_target_bars_visible(v: bool) -> void:
	_target_hp_bar.get_parent().visible = v
	_target_guard_bar.get_parent().visible = v


func hide_target() -> void:
	if _target_root != null:
		_target_root.visible = false
