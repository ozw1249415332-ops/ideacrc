class_name MenuHub
extends Control

## 全屏国风胡桃暗木鎏金菜单中枢（角色 / 内功 / 任务 / 地图）。
## 角色页四栏从左到右：
## 1. 最左竖栏：悬挂立轴「同行侠客」（鎏金头像 + 宋刻姓名，点击切换）
## 2. 第二栏：原比例鎏金红宝石立绘画框 + 下方「兵刃 / 护甲 / 饰品」三枚鎏金佩装格
## 3. 第三栏：云锦胡桃木「属性与传略卷」（雕花玉质气血/护体条、分节墨金绶带、双列属性、心法外功、人物传略）
## 4. 最右栏：云锦胡桃木「行囊背包卷」（4 列手绘图标方格 + 底部胡桃木回纹鉴赏匾框 + 朱砂鎏金佩戴按钮）
## 全套底板、槽位内底与宋刻文字配色随昼/夜背景实时联动切换。

signal unit_loadout_changed(unit: UnitData)
signal closed()

enum TabIndex {
	CHARACTER = 0,
	INNER_ARTS = 1,
	QUESTS = 2,
	MAP = 3,
}

enum TimeOfDayMode {
	AUTO = 0,
	DAY = 1,
	NIGHT = 2,
}

const DAY_BG_PATH: String = "res://assets/ui/backgrounds/menu_pavilion_bg.jpg"
const NIGHT_BG_PATH: String = "res://assets/ui/backgrounds/menu_pavilion_night_bg.jpg"
const PANEL_DAY_PATH: String = "res://assets/ui/panels/panel_scroll_day.png"
const PANEL_NIGHT_PATH: String = "res://assets/ui/panels/panel_scroll_night.png"
const ROSTER_DAY_PATH: String = "res://assets/ui/panels/roster_scroll_day_tall.png"
const ROSTER_NIGHT_PATH: String = "res://assets/ui/panels/roster_scroll_night_tall.png"
const DETAIL_DAY_PATH: String = "res://assets/ui/panels/detail_plaque_day.png"
const DETAIL_NIGHT_PATH: String = "res://assets/ui/panels/detail_plaque_night.png"

const FONT_SERIF_BOLD_PATH: String = "res://assets/fonts/NotoSerifCJKsc-SemiBold.otf"
const SLOT_FRAME_TEX_PATH: String = "res://assets/ui/frames/equip_slot_frame.png"
const SLOT_FRAME_IRON_TEX_PATH: String = "res://assets/ui/frames/equip_slot_frame_iron.png"
const PORTRAIT_FRAME_IRON_PATH: String = "res://assets/ui/frames/portrait_frame_wood_iron.png"
const PORTRAIT_FRAME_GOLD_PATH: String = "res://assets/ui/frames/portrait_frame_gold.png"

# 白天配色（蚕丝宣纸上的浓墨与古褐）
const DAY_TEXT_MAIN: Color = Color(0.14, 0.11, 0.08, 1.0)
const DAY_TEXT_SUB: Color = Color(0.40, 0.32, 0.23, 1.0)
const DAY_TEXT_ACCENT: Color = Color(0.68, 0.19, 0.15, 1.0)
const DAY_TEXT_UP: Color = Color(0.13, 0.46, 0.27, 1.0)
const DAY_SLOT_BG: Color = Color(0.975, 0.952, 0.905, 0.88)
const DAY_SLOT_HOVER: Color = Color(1.0, 0.988, 0.955, 0.96)
const DAY_SLOT_SEL: Color = Color(1.0, 0.980, 0.935, 1.0)
const DAY_SLOT_EMPTY: Color = Color(0.915, 0.880, 0.815, 0.45)

# 夜晚配色（青黛云锦上的暖象牙白与月华金）
const NIGHT_TEXT_MAIN: Color = Color(0.94, 0.90, 0.82, 1.0)
const NIGHT_TEXT_SUB: Color = Color(0.70, 0.67, 0.60, 1.0)
const NIGHT_TEXT_ACCENT: Color = Color(0.95, 0.62, 0.44, 1.0)
const NIGHT_TEXT_UP: Color = Color(0.40, 0.86, 0.62, 1.0)
const NIGHT_SLOT_BG: Color = Color(0.11, 0.15, 0.22, 0.88)
const NIGHT_SLOT_HOVER: Color = Color(0.16, 0.22, 0.31, 0.96)
const NIGHT_SLOT_SEL: Color = Color(0.20, 0.26, 0.37, 1.0)
const NIGHT_SLOT_EMPTY: Color = Color(0.09, 0.12, 0.18, 0.52)

const COLOR_GOLD_ACCENT: Color = Color(0.88, 0.73, 0.45, 1.0)
const COLOR_IVORY_BRIGHT: Color = Color(0.97, 0.94, 0.87, 1.0)
const COLOR_IVORY_MUTED: Color = Color(0.72, 0.68, 0.60, 1.0)
const COLOR_CINNABAR: Color = Color(0.68, 0.20, 0.16, 1.0)

const BACKPACK_COLUMNS: int = 7
const MIN_BACKPACK_SLOTS: int = 63

@onready var _optional_bg: TextureRect = $OptionalPaperBackdrop as TextureRect

# 顶栏横匾按钮
@onready var _tab_char_btn: Button = $SafeFrameMargin/RootVBox/TopHeaderPanel/TopBarMargin/TopBar/TabCharBtn as Button
@onready var _tab_inner_btn: Button = $SafeFrameMargin/RootVBox/TopHeaderPanel/TopBarMargin/TopBar/TabInnerBtn as Button
@onready var _tab_quest_btn: Button = $SafeFrameMargin/RootVBox/TopHeaderPanel/TopBarMargin/TopBar/TabQuestBtn as Button
@onready var _tab_map_btn: Button = $SafeFrameMargin/RootVBox/TopHeaderPanel/TopBarMargin/TopBar/TabMapBtn as Button
@onready var _day_night_btn: Button = $SafeFrameMargin/RootVBox/TopHeaderPanel/TopBarMargin/TopBar/DayNightBtn as Button
@onready var _close_btn: Button = $SafeFrameMargin/RootVBox/TopHeaderPanel/TopBarMargin/TopBar/CloseBtn as Button

# 四大页面
@onready var _page_character: Control = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage as Control
@onready var _page_inner_arts: Control = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/InnerArtsPage as Control
@onready var _page_quests: Control = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/QuestsPage as Control
@onready var _page_map: Control = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/MapPage as Control

# 昼夜联动底板贴图节点
@onready var _roster_bg_tex: TextureRect = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/RosterRailPanel/RosterBgTex as TextureRect
@onready var _stats_bg_tex: TextureRect = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/StatsPanel/StatsBgTex as TextureRect
@onready var _backpack_bg_tex: TextureRect = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/BackpackPanel/BackpackBgTex as TextureRect
@onready var _detail_bg_tex: TextureRect = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/BackpackPanel/BackpackContentMargin/BackpackCol/DetailPanel/DetailBgTex as TextureRect

# 第一栏：最左悬挂立轴（同行侠客）
@onready var _roster_title_lbl: Label = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/RosterRailPanel/RosterContentMargin/RosterVBox/RosterTitle as Label
@onready var _roster_list: VBoxContainer = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/RosterRailPanel/RosterContentMargin/RosterVBox/RosterScroll/RosterList as VBoxContainer

# 第二栏：鎏金人物大框 + 正下方三枚佩装槽
@onready var _toggle_portrait_btn: Button = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/PortraitAndEquipCol/PortraitTopArea/TogglePortraitModeBtn as Button
@onready var _portrait_texture: TextureRect = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/PortraitAndEquipCol/PortraitTopArea/PortraitAspect/PortraitStage/ClippedPortraitWindow/PortraitTexture as TextureRect
@onready var _portrait_frame_overlay: TextureRect = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/PortraitAndEquipCol/PortraitTopArea/PortraitAspect/PortraitStage/OrnateFrameOverlay as TextureRect
@onready var _portrait_viewport_container: SubViewportContainer = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/PortraitAndEquipCol/PortraitTopArea/PortraitAspect/PortraitStage/ClippedPortraitWindow/PreviewViewportContainer as SubViewportContainer
@onready var _portrait_model_pivot: Node3D = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/PortraitAndEquipCol/PortraitTopArea/PortraitAspect/PortraitStage/ClippedPortraitWindow/PreviewViewportContainer/SubViewport/StageRoot/ModelPivot as Node3D

@onready var _weapon_slot_panel: Control = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/PortraitAndEquipCol/EquippedRow/WeaponSlotPanel as Control
@onready var _weapon_slot_btn: Button = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/PortraitAndEquipCol/EquippedRow/WeaponSlotPanel/WeaponSlotBtn as Button
@onready var _weapon_slot_title: Label = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/PortraitAndEquipCol/EquippedRow/WeaponSlotPanel/SlotContentMargin/VBox/SlotTitle as Label
@onready var _weapon_icon: TextureRect = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/PortraitAndEquipCol/EquippedRow/WeaponSlotPanel/SlotContentMargin/VBox/IconCenter/WeaponIconBox/WeaponIcon as TextureRect
@onready var _weapon_glyph: Label = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/PortraitAndEquipCol/EquippedRow/WeaponSlotPanel/SlotContentMargin/VBox/IconCenter/WeaponIconBox/WeaponGlyph as Label
@onready var _weapon_name_lbl: Label = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/PortraitAndEquipCol/EquippedRow/WeaponSlotPanel/SlotContentMargin/VBox/WeaponName as Label

@onready var _armor_slot_panel: Control = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/PortraitAndEquipCol/EquippedRow/ArmorSlotPanel as Control
@onready var _armor_slot_btn: Button = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/PortraitAndEquipCol/EquippedRow/ArmorSlotPanel/ArmorSlotBtn as Button
@onready var _armor_slot_title: Label = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/PortraitAndEquipCol/EquippedRow/ArmorSlotPanel/SlotContentMargin/VBox/SlotTitle as Label
@onready var _armor_icon: TextureRect = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/PortraitAndEquipCol/EquippedRow/ArmorSlotPanel/SlotContentMargin/VBox/IconCenter/ArmorIconBox/ArmorIcon as TextureRect
@onready var _armor_glyph: Label = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/PortraitAndEquipCol/EquippedRow/ArmorSlotPanel/SlotContentMargin/VBox/IconCenter/ArmorIconBox/ArmorGlyph as Label
@onready var _armor_name_lbl: Label = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/PortraitAndEquipCol/EquippedRow/ArmorSlotPanel/SlotContentMargin/VBox/ArmorName as Label

@onready var _accessory_slot_panel: Control = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/PortraitAndEquipCol/EquippedRow/AccessorySlotPanel as Control
@onready var _accessory_slot_btn: Button = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/PortraitAndEquipCol/EquippedRow/AccessorySlotPanel/AccessorySlotBtn as Button
@onready var _accessory_slot_title: Label = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/PortraitAndEquipCol/EquippedRow/AccessorySlotPanel/SlotContentMargin/VBox/SlotTitle as Label
@onready var _accessory_icon: TextureRect = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/PortraitAndEquipCol/EquippedRow/AccessorySlotPanel/SlotContentMargin/VBox/IconCenter/AccessoryIconBox/AccessoryIcon as TextureRect
@onready var _accessory_glyph: Label = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/PortraitAndEquipCol/EquippedRow/AccessorySlotPanel/SlotContentMargin/VBox/IconCenter/AccessoryIconBox/AccessoryGlyph as Label
@onready var _accessory_name_lbl: Label = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/PortraitAndEquipCol/EquippedRow/AccessorySlotPanel/SlotContentMargin/VBox/AccessoryName as Label

# 第三栏：属性与人物传略卷
@onready var _seal_label: Label = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/StatsPanel/StatsContentMargin/StatsCol/IdentityHeader/SealBadge/SealLabel as Label
@onready var _name_label: Label = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/StatsPanel/StatsContentMargin/StatsCol/IdentityHeader/IdentityVBox/NameLabel as Label
@onready var _title_realm_label: Label = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/StatsPanel/StatsContentMargin/StatsCol/IdentityHeader/IdentityVBox/TitleRealmLabel as Label
@onready var _hp_title_lbl: Label = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/StatsPanel/StatsContentMargin/StatsCol/VitalsBox/HpRow/HpTitle as Label
@onready var _hp_bar: TextureProgressBar = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/StatsPanel/StatsContentMargin/StatsCol/VitalsBox/HpRow/HpBar as TextureProgressBar
@onready var _hp_val_label: Label = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/StatsPanel/StatsContentMargin/StatsCol/VitalsBox/HpRow/HpValueLabel as Label
@onready var _guard_title_lbl: Label = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/StatsPanel/StatsContentMargin/StatsCol/VitalsBox/GuardRow/GuardTitle as Label
@onready var _guard_bar: TextureProgressBar = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/StatsPanel/StatsContentMargin/StatsCol/VitalsBox/GuardRow/GuardBar as TextureProgressBar
@onready var _guard_val_label: Label = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/StatsPanel/StatsContentMargin/StatsCol/VitalsBox/GuardRow/GuardValueLabel as Label
@onready var _attr_grid: GridContainer = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/StatsPanel/StatsContentMargin/StatsCol/StatsScroll/LeftScrollVBox/AttrGrid as GridContainer
@onready var _inner_slots_box: VBoxContainer = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/StatsPanel/StatsContentMargin/StatsCol/StatsScroll/LeftScrollVBox/InnerSlotsBox as VBoxContainer
@onready var _skills_list: VBoxContainer = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/StatsPanel/StatsContentMargin/StatsCol/StatsScroll/LeftScrollVBox/SkillsList as VBoxContainer
@onready var _bio_quote_box: PanelContainer = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/StatsPanel/StatsContentMargin/StatsCol/StatsScroll/LeftScrollVBox/BioQuoteBox as PanelContainer
@onready var _bio_label: RichTextLabel = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/StatsPanel/StatsContentMargin/StatsCol/StatsScroll/LeftScrollVBox/BioQuoteBox/BioLabel as RichTextLabel

# 第四栏：行囊背包卷 + 底部胡桃木鉴赏匾框
@onready var _filter_all_btn: Button = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/BackpackPanel/BackpackContentMargin/BackpackCol/FilterBar/FilterAllBtn as Button
@onready var _filter_weapon_btn: Button = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/BackpackPanel/BackpackContentMargin/BackpackCol/FilterBar/FilterWeaponBtn as Button
@onready var _filter_armor_btn: Button = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/BackpackPanel/BackpackContentMargin/BackpackCol/FilterBar/FilterArmorBtn as Button
@onready var _filter_acc_btn: Button = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/BackpackPanel/BackpackContentMargin/BackpackCol/FilterBar/FilterAccBtn as Button
@onready var _backpack_grid: GridContainer = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/CharacterPage/BackpackPanel/BackpackContentMargin/BackpackCol/BackpackScroll/BackpackGrid as GridContainer

# 悬浮/点击物品详情弹窗
@onready var _popup_dismiss_catcher: Button = $PopupDismissCatcher as Button
@onready var _item_popup: Control = $ItemDetailPopup as Control
@onready var _popup_shadow: Panel = $ItemDetailPopup/PopupShadow as Panel
@onready var _popup_bg_tex: TextureRect = $ItemDetailPopup/PopupBgTex as TextureRect
@onready var _popup_icon_fill: Panel = $ItemDetailPopup/PopupMargin/VBox/TopRow/PopupIconBox/InnerFill as Panel
@onready var _popup_icon: TextureRect = $ItemDetailPopup/PopupMargin/VBox/TopRow/PopupIconBox/PopupIcon as TextureRect
@onready var _popup_glyph: Label = $ItemDetailPopup/PopupMargin/VBox/TopRow/PopupIconBox/PopupGlyph as Label
@onready var _popup_title: Label = $ItemDetailPopup/PopupMargin/VBox/TopRow/TitleCol/PopupTitle as Label
@onready var _popup_sub: Label = $ItemDetailPopup/PopupMargin/VBox/TopRow/TitleCol/PopupSub as Label
@onready var _popup_body: RichTextLabel = $ItemDetailPopup/PopupMargin/VBox/PopupBody as RichTextLabel
@onready var _popup_hint_lbl: Label = $ItemDetailPopup/PopupMargin/VBox/ActionRow/PopupHintLabel as Label
@onready var _popup_close_btn: Button = $ItemDetailPopup/PopupMargin/VBox/ActionRow/PopupCloseBtn as Button
@onready var _popup_use_btn: Button = $ItemDetailPopup/PopupMargin/VBox/ActionRow/PopupUseBtn as Button

# 内功页节点
@onready var _ia_unit_option: OptionButton = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/InnerArtsPage/LeftPanel/LeftCol/UnitRow/UnitSelectOption as OptionButton
@onready var _ia_main_option: OptionButton = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/InnerArtsPage/LeftPanel/LeftCol/MainRow/MainSlotOption as OptionButton
@onready var _ia_sub1_option: OptionButton = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/InnerArtsPage/LeftPanel/LeftCol/Sub1Row/Sub1SlotOption as OptionButton
@onready var _ia_sub2_option: OptionButton = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/InnerArtsPage/LeftPanel/LeftCol/Sub2Row/Sub2SlotOption as OptionButton
@onready var _ia_swap_sub1_btn: Button = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/InnerArtsPage/LeftPanel/LeftCol/Sub1Row/SwapSub1Button as Button
@onready var _ia_swap_sub2_btn: Button = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/InnerArtsPage/LeftPanel/LeftCol/Sub2Row/SwapSub2Button as Button
@onready var _ia_stats_label: Label = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/InnerArtsPage/LeftPanel/LeftCol/UnitInnerStatsLabel as Label
@onready var _ia_catalog_list: VBoxContainer = $SafeFrameMargin/RootVBox/BodyMargin/PageStack/InnerArtsPage/RightPanel/RightCol/CatalogScroll/CatalogList as VBoxContainer

var _units: Array[UnitData] = []
var _player_units: Array[UnitData] = []
var _inner_arts: Dictionary = {}
var _inner_art_ids_ordered: Array[String] = []
var _skills: Dictionary = {}
var _items_registry: Dictionary = {}
var _inventory: PartyInventory = null
var _texture_cache: Dictionary = {}

var _bold_font: Font = null
var _slot_frame_tex: Texture2D = null
var _slot_frame_iron_tex: Texture2D = null
var _portrait_frame_iron_tex: Texture2D = null
var _portrait_frame_gold_tex: Texture2D = null
var _day_bg_tex: Texture2D = null
var _night_bg_tex: Texture2D = null
var _panel_day_tex: Texture2D = null
var _panel_night_tex: Texture2D = null
var _roster_day_tex: Texture2D = null
var _roster_night_tex: Texture2D = null
var _detail_day_tex: Texture2D = null
var _detail_night_tex: Texture2D = null

var _time_mode: int = TimeOfDayMode.AUTO
var _is_night_active: bool = false

var _current_tab: int = TabIndex.CHARACTER
var _selected_char_unit_id: String = ""
var _last_animated_unit_id: String = ""
var _selected_ia_unit_index: int = 0
var _backpack_filter: String = "all"

var _selected_backpack_index: int = -1
var _selected_equipped_slot: String = ""
var _popup_pinned: bool = false
var _popup_target_bp_index: int = -1
var _popup_target_slot: String = ""
var _force_3d_preview: bool = false
var _updating_ia_ui: bool = false
var _preview_spin_angle: float = 0.35
var _open_tween: Tween = null
var _portrait_tween: Tween = null


func _ready() -> void:
	visible = false
	_bold_font = _load_font_safe(FONT_SERIF_BOLD_PATH)
	_slot_frame_tex = _load_texture_cached(SLOT_FRAME_TEX_PATH)
	_slot_frame_iron_tex = _load_texture_cached(SLOT_FRAME_IRON_TEX_PATH)
	_portrait_frame_iron_tex = _load_texture_cached(PORTRAIT_FRAME_IRON_PATH)
	_portrait_frame_gold_tex = _load_texture_cached(PORTRAIT_FRAME_GOLD_PATH)
	_day_bg_tex = _load_texture_cached(DAY_BG_PATH)
	_night_bg_tex = _load_texture_cached(NIGHT_BG_PATH)
	_panel_day_tex = _load_texture_cached(PANEL_DAY_PATH)
	_panel_night_tex = _load_texture_cached(PANEL_NIGHT_PATH)
	_roster_day_tex = _load_texture_cached(ROSTER_DAY_PATH)
	_roster_night_tex = _load_texture_cached(ROSTER_NIGHT_PATH)
	_detail_day_tex = _load_texture_cached(DETAIL_DAY_PATH)
	_detail_night_tex = _load_texture_cached(DETAIL_NIGHT_PATH)

	_bind_signals()
	_apply_time_of_day_backdrop()


func _load_font_safe(path: String) -> Font:
	if ResourceLoader.exists(path):
		return load(path) as Font
	return null


func _process(delta: float) -> void:
	if visible and _current_tab == TabIndex.CHARACTER and _portrait_viewport_container.visible:
		_preview_spin_angle += delta * 0.60
		if _portrait_model_pivot != null:
			_portrait_model_pivot.rotation.y = _preview_spin_angle


func setup_context(
	units: Array[UnitData],
	inner_arts: Dictionary,
	skills: Dictionary,
	items_registry: Dictionary,
	inventory: PartyInventory
) -> void:
	_units = units
	_player_units.clear()
	for u: UnitData in _units:
		if u.is_player():
			_player_units.append(u)

	_inner_arts = inner_arts
	_inner_art_ids_ordered.clear()
	for key: Variant in _inner_arts.keys():
		_inner_art_ids_ordered.append(String(key))

	_skills = skills
	_items_registry = items_registry
	_inventory = inventory

	if not _player_units.is_empty():
		_selected_char_unit_id = _player_units[0].id
	_selected_backpack_index = -1
	_selected_equipped_slot = ""

	_populate_ia_dropdowns()
	_populate_ia_unit_selector()


func open_tab(tab_index: int, focus_unit: UnitData = null) -> void:
	if focus_unit != null:
		if focus_unit.is_player():
			_selected_char_unit_id = focus_unit.id
		for i: int in range(_units.size()):
			if _units[i].id == focus_unit.id:
				_selected_ia_unit_index = i
				break

	var was_hidden: bool = not visible
	visible = true
	_last_animated_unit_id = ""
	_apply_time_of_day_backdrop()
	_switch_tab(tab_index)

	if was_hidden:
		if _open_tween != null and _open_tween.is_running():
			_open_tween.kill()
		modulate.a = 0.0
		_open_tween = create_tween()
		_open_tween.tween_property(self, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func set_time_of_day_mode(mode: int) -> void:
	_time_mode = clampi(mode, 0, 2)
	_apply_time_of_day_backdrop()
	if visible and _current_tab == TabIndex.CHARACTER:
		_refresh_character_page()


func close_menu() -> void:
	if not visible:
		return
	_hide_item_popup()
	visible = false
	closed.emit()


func get_current_tab() -> int:
	return _current_tab


func _bind_signals() -> void:
	_tab_char_btn.pressed.connect(func() -> void: _switch_tab(TabIndex.CHARACTER))
	_tab_inner_btn.pressed.connect(func() -> void: _switch_tab(TabIndex.INNER_ARTS))
	_tab_quest_btn.pressed.connect(func() -> void: _switch_tab(TabIndex.QUESTS))
	_tab_map_btn.pressed.connect(func() -> void: _switch_tab(TabIndex.MAP))
	_day_night_btn.pressed.connect(_on_cycle_day_night_mode)
	_close_btn.pressed.connect(close_menu)

	_toggle_portrait_btn.pressed.connect(func() -> void:
		_force_3d_preview = not _force_3d_preview
		_refresh_character_page()
	)

	_bind_equipped_slot_button(_weapon_slot_btn, ItemData.SLOT_WEAPON)
	_bind_equipped_slot_button(_armor_slot_btn, ItemData.SLOT_ARMOR)
	_bind_equipped_slot_button(_accessory_slot_btn, ItemData.SLOT_ACCESSORY)

	_filter_all_btn.pressed.connect(func() -> void: _set_backpack_filter("all"))
	_filter_weapon_btn.pressed.connect(func() -> void: _set_backpack_filter(ItemData.SLOT_WEAPON))
	_filter_armor_btn.pressed.connect(func() -> void: _set_backpack_filter(ItemData.SLOT_ARMOR))
	_filter_acc_btn.pressed.connect(func() -> void: _set_backpack_filter(ItemData.SLOT_ACCESSORY))

	_popup_use_btn.pressed.connect(_on_popup_use_pressed)
	_popup_close_btn.pressed.connect(_hide_item_popup)
	_popup_dismiss_catcher.pressed.connect(_hide_item_popup)
	_item_popup.mouse_exited.connect(_on_popup_mouse_exited)

	_ia_unit_option.item_selected.connect(func(idx: int) -> void:
		_selected_ia_unit_index = idx
		_refresh_inner_arts_page()
	)
	_ia_main_option.item_selected.connect(func(idx: int) -> void: _on_ia_slot_changed(true, -1, idx))
	_ia_sub1_option.item_selected.connect(func(idx: int) -> void: _on_ia_slot_changed(false, 0, idx))
	_ia_sub2_option.item_selected.connect(func(idx: int) -> void: _on_ia_slot_changed(false, 1, idx))
	_ia_swap_sub1_btn.pressed.connect(func() -> void: _on_ia_swap_sub(0))
	_ia_swap_sub2_btn.pressed.connect(func() -> void: _on_ia_swap_sub(1))


func _bind_equipped_slot_button(btn: Button, slot_type: String) -> void:
	btn.mouse_entered.connect(func() -> void:
		if _popup_pinned:
			return
		var unit: UnitData = _get_selected_char_unit()
		if unit != null and not unit.get_equipped_item_id(slot_type).is_empty():
			_show_item_popup_for_equipped(unit, slot_type, btn, false)
	)
	btn.mouse_exited.connect(func() -> void:
		if not _popup_pinned:
			_schedule_hover_popup_check(btn)
	)
	btn.pressed.connect(func() -> void:
		var unit: UnitData = _get_selected_char_unit()
		if unit == null:
			return
		var item_id: String = unit.get_equipped_item_id(slot_type)
		if item_id.is_empty():
			_hide_item_popup()
			return
		if _popup_pinned and _popup_target_slot == slot_type:
			_on_unequip_slot(slot_type)
		else:
			_selected_equipped_slot = slot_type
			_selected_backpack_index = -1
			_refresh_character_page()
			_show_item_popup_for_equipped(unit, slot_type, btn, true)
	)


func _is_system_night() -> bool:
	var dt: Dictionary = Time.get_datetime_dict_from_system()
	var hour: int = int(dt.get("hour", 12))
	return hour < 6 or hour >= 18


func _on_cycle_day_night_mode() -> void:
	_time_mode = (_time_mode + 1) % 3
	_apply_time_of_day_backdrop()
	if _current_tab == TabIndex.CHARACTER:
		_refresh_character_page()


func _col_main() -> Color:
	return NIGHT_TEXT_MAIN if _is_night_active else DAY_TEXT_MAIN


func _col_sub() -> Color:
	return NIGHT_TEXT_SUB if _is_night_active else DAY_TEXT_SUB


func _col_accent() -> Color:
	return NIGHT_TEXT_ACCENT if _is_night_active else DAY_TEXT_ACCENT


func _col_up() -> Color:
	return NIGHT_TEXT_UP if _is_night_active else DAY_TEXT_UP


func _hex_sub() -> String:
	return "#b3aa99" if _is_night_active else "#63513d"


func _hex_main() -> String:
	return "#f0e8d6" if _is_night_active else "#241c14"


func _hex_accent() -> String:
	return "#f29b76" if _is_night_active else "#a82e24"


func _hex_up() -> String:
	return "#66e0a0" if _is_night_active else "#1f6e43"


func _hex_down() -> String:
	return "#f2786d" if _is_night_active else "#b03228"


func _apply_time_of_day_backdrop() -> void:
	var is_night: bool = _is_system_night()
	if _time_mode == TimeOfDayMode.DAY:
		is_night = false
	elif _time_mode == TimeOfDayMode.NIGHT:
		is_night = true
	_is_night_active = is_night

	var target_bg: Texture2D = _night_bg_tex if (is_night and _night_bg_tex != null) else _day_bg_tex
	if target_bg != null and _optional_bg != null:
		_optional_bg.texture = target_bg
		_optional_bg.visible = true

	var target_panel: Texture2D = _panel_night_tex if (is_night and _panel_night_tex != null) else _panel_day_tex
	if target_panel != null:
		if _stats_bg_tex != null:
			_stats_bg_tex.texture = target_panel
		if _backpack_bg_tex != null:
			_backpack_bg_tex.texture = target_panel
		if _popup_bg_tex != null:
			_popup_bg_tex.texture = target_panel

	var target_roster: Texture2D = _roster_night_tex if (is_night and _roster_night_tex != null) else _roster_day_tex
	if target_roster != null and _roster_bg_tex != null:
		_roster_bg_tex.texture = target_roster

	if _day_night_btn != null:
		if _time_mode == TimeOfDayMode.AUTO:
			_day_night_btn.text = "自动 · 夜景" if is_night else "自动 · 昼景"
		elif _time_mode == TimeOfDayMode.DAY:
			_day_night_btn.text = "锁定 · 昼景"
		else:
			_day_night_btn.text = "锁定 · 夜景"


func _load_texture_cached(path: String) -> Texture2D:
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


func _style_dark_header_tab(btn: Button, is_active: bool) -> void:
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0, 0, 0, 0)
	st.content_margin_left = 8
	st.content_margin_right = 8
	st.content_margin_top = 4
	st.content_margin_bottom = 6
	if is_active:
		st.border_width_bottom = 3
		st.border_color = COLOR_GOLD_ACCENT
		btn.add_theme_color_override("font_color", COLOR_IVORY_BRIGHT)
		btn.add_theme_color_override("font_hover_color", COLOR_IVORY_BRIGHT)
	else:
		st.border_width_bottom = 0
		btn.add_theme_color_override("font_color", COLOR_IVORY_MUTED)
		btn.add_theme_color_override("font_hover_color", COLOR_IVORY_BRIGHT)

	var hover_st: StyleBoxFlat = st.duplicate() as StyleBoxFlat
	if not is_active:
		hover_st.border_width_bottom = 1
		hover_st.border_color = Color(0.88, 0.73, 0.45, 0.45)

	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", hover_st)
	btn.add_theme_stylebox_override("pressed", st)


func _style_filter_tab(btn: Button, is_active: bool) -> void:
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0, 0, 0, 0)
	st.content_margin_left = 8
	st.content_margin_right = 8
	st.content_margin_top = 3
	st.content_margin_bottom = 5
	if is_active:
		st.border_width_bottom = 2
		st.border_color = COLOR_GOLD_ACCENT if _is_night_active else COLOR_CINNABAR
		btn.add_theme_color_override("font_color", _col_main())
		btn.add_theme_color_override("font_hover_color", _col_main())
	else:
		st.border_width_bottom = 0
		btn.add_theme_color_override("font_color", _col_sub())
		btn.add_theme_color_override("font_hover_color", _col_main())

	var hover_st: StyleBoxFlat = st.duplicate() as StyleBoxFlat
	if not is_active:
		hover_st.border_width_bottom = 1
		hover_st.border_color = Color(0.75, 0.62, 0.40, 0.45)

	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", hover_st)
	btn.add_theme_stylebox_override("pressed", st)


func _switch_tab(tab_index: int) -> void:
	_hide_item_popup()
	_current_tab = tab_index
	_page_character.visible = (tab_index == TabIndex.CHARACTER)
	_page_inner_arts.visible = (tab_index == TabIndex.INNER_ARTS)
	_page_quests.visible = (tab_index == TabIndex.QUESTS)
	_page_map.visible = (tab_index == TabIndex.MAP)

	_style_dark_header_tab(_tab_char_btn, tab_index == TabIndex.CHARACTER)
	_style_dark_header_tab(_tab_inner_btn, tab_index == TabIndex.INNER_ARTS)
	_style_dark_header_tab(_tab_quest_btn, tab_index == TabIndex.QUESTS)
	_style_dark_header_tab(_tab_map_btn, tab_index == TabIndex.MAP)

	if tab_index == TabIndex.CHARACTER:
		_refresh_character_page()
	elif tab_index == TabIndex.INNER_ARTS:
		_refresh_inner_arts_page()


# ==================== 页面 1：角色页（四栏全贴图国风布局） ====================

func _get_selected_char_unit() -> UnitData:
	for u: UnitData in _player_units:
		if u.id == _selected_char_unit_id:
			return u
	return _player_units[0] if not _player_units.is_empty() else null


func _slot_to_glyph(slot_type: String, item: ItemData = null) -> String:
	if item != null:
		if item.display_name.contains("枪"):
			return "枪"
		if item.display_name.contains("剑"):
			return "剑"
		if item.display_name.contains("拳"):
			return "拳"
		if item.display_name.contains("履"):
			return "履"
		if item.display_name.contains("玉"):
			return "玉"
		if item.display_name.contains("指"):
			return "戒"
	if slot_type == ItemData.SLOT_WEAPON:
		return "兵"
	if slot_type == ItemData.SLOT_ARMOR:
		return "甲"
	return "饰"


func _refresh_character_page() -> void:
	var unit: UnitData = _get_selected_char_unit()
	if unit == null:
		return

	_refresh_roster_column(unit)
	_refresh_portrait_and_equipped_column(unit)
	_refresh_stats_column(unit)
	_refresh_backpack_column(unit)


func _refresh_roster_column(unit: UnitData) -> void:
	_roster_title_lbl.add_theme_color_override("font_color", COLOR_GOLD_ACCENT if _is_night_active else Color(0.38, 0.25, 0.14, 1.0))

	for child: Node in _roster_list.get_children():
		child.queue_free()

	for u: UnitData in _player_units:
		_roster_list.add_child(_build_roster_avatar_card(u, u.id == unit.id))


func _build_roster_avatar_card(u: UnitData, is_selected: bool) -> Control:
	var card: Control = Control.new()
	card.custom_minimum_size = Vector2(96.0, 114.0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var bg: Panel = Panel.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var normal_st: StyleBoxFlat = StyleBoxFlat.new()
	if _is_night_active:
		normal_st.bg_color = Color(0.22, 0.28, 0.40, 0.85) if is_selected else Color(0.11, 0.15, 0.22, 0.35)
		normal_st.border_color = COLOR_GOLD_ACCENT if is_selected else Color(0.75, 0.62, 0.40, 0.20)
	else:
		normal_st.bg_color = Color(1.0, 0.980, 0.935, 0.92) if is_selected else Color(0.95, 0.91, 0.84, 0.35)
		normal_st.border_color = COLOR_CINNABAR if is_selected else Color(0.56, 0.42, 0.25, 0.22)
	normal_st.border_width_left = 2 if is_selected else 1
	normal_st.border_width_top = 2 if is_selected else 1
	normal_st.border_width_right = 2 if is_selected else 1
	normal_st.border_width_bottom = 2 if is_selected else 1
	normal_st.corner_radius_top_left = 6
	normal_st.corner_radius_top_right = 6
	normal_st.corner_radius_bottom_left = 6
	normal_st.corner_radius_bottom_right = 6

	var hover_st: StyleBoxFlat = normal_st.duplicate() as StyleBoxFlat
	if not is_selected:
		hover_st.bg_color = NIGHT_SLOT_HOVER if _is_night_active else DAY_SLOT_HOVER
		hover_st.border_color = COLOR_GOLD_ACCENT
	bg.add_theme_stylebox_override("panel", normal_st)
	card.add_child(bg)

	var click_btn: Button = Button.new()
	click_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	click_btn.flat = true
	var target_id: String = u.id
	click_btn.mouse_entered.connect(func() -> void:
		bg.add_theme_stylebox_override("panel", hover_st)
	)
	click_btn.mouse_exited.connect(func() -> void:
		bg.add_theme_stylebox_override("panel", normal_st)
	)
	click_btn.pressed.connect(func() -> void:
		if _selected_char_unit_id != target_id:
			_selected_char_unit_id = target_id
			_selected_equipped_slot = ""
			_refresh_character_page()
	)
	card.add_child(click_btn)

	var mg: MarginContainer = MarginContainer.new()
	mg.set_anchors_preset(Control.PRESET_FULL_RECT)
	mg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mg.add_theme_constant_override("margin_left", 6)
	mg.add_theme_constant_override("margin_top", 7)
	mg.add_theme_constant_override("margin_right", 6)
	mg.add_theme_constant_override("margin_bottom", 6)
	card.add_child(mg)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 4)
	mg.add_child(vb)

	var center: CenterContainer = CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(center)

	var avatar_box: Control = Control.new()
	avatar_box.custom_minimum_size = Vector2(72.0, 72.0)
	avatar_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(avatar_box)

	var clip_panel: Panel = Panel.new()
	clip_panel.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	clip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_panel.anchor_left = 0.06
	clip_panel.anchor_top = 0.06
	clip_panel.anchor_right = 0.94
	clip_panel.anchor_bottom = 0.94
	var clip_st: StyleBoxFlat = StyleBoxFlat.new()
	clip_st.bg_color = Color(0.18, 0.22, 0.30, 1.0) if _is_night_active else Color(0.95, 0.92, 0.87, 1.0)
	clip_st.corner_radius_top_left = 8
	clip_st.corner_radius_top_right = 8
	clip_st.corner_radius_bottom_left = 8
	clip_st.corner_radius_bottom_right = 8
	clip_panel.add_theme_stylebox_override("panel", clip_st)
	avatar_box.add_child(clip_panel)

	var p_tex: Texture2D = _load_texture_cached(u.portrait_path)
	if p_tex != null:
		var avatar_img: TextureRect = TextureRect.new()
		avatar_img.set_anchors_preset(Control.PRESET_FULL_RECT)
		avatar_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		avatar_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		avatar_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		avatar_img.texture = p_tex
		clip_panel.add_child(avatar_img)
	else:
		var fallback_lbl: Label = Label.new()
		fallback_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		fallback_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fallback_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fallback_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		fallback_lbl.text = u.display_name.substr(0, 1)
		if _bold_font != null:
			fallback_lbl.add_theme_font_override("font", _bold_font)
		fallback_lbl.add_theme_font_size_override("font_size", 24)
		fallback_lbl.add_theme_color_override("font_color", _col_main())
		clip_panel.add_child(fallback_lbl)

	var use_gold_av: bool = u.has_gold_realm_frame()
	var av_tex: Texture2D = _slot_frame_tex if use_gold_av else (_slot_frame_iron_tex if _slot_frame_iron_tex != null else _slot_frame_tex)
	if av_tex != null:
		var av_frame: TextureRect = TextureRect.new()
		av_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
		av_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		av_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		av_frame.stretch_mode = TextureRect.STRETCH_SCALE
		av_frame.texture = av_tex
		if use_gold_av:
			av_frame.modulate = Color(1.22, 1.02, 0.72, 1.0) if is_selected else Color(1.05, 0.98, 0.88, 0.96)
		else:
			av_frame.modulate = Color(1.15, 1.12, 1.08, 1.0) if is_selected else Color(0.95, 0.95, 0.95, 0.92)
		avatar_box.add_child(av_frame)

	var name_lbl: Label = Label.new()
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.text = u.display_name
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _bold_font != null:
		name_lbl.add_theme_font_override("font", _bold_font)
	name_lbl.add_theme_font_size_override("font_size", 14)
	name_lbl.add_theme_color_override("font_color", (COLOR_GOLD_ACCENT if _is_night_active else COLOR_CINNABAR) if is_selected else _col_main())
	vb.add_child(name_lbl)

	return card


func _refresh_portrait_and_equipped_column(unit: UnitData) -> void:
	# 角色大框按武学境界切换材质：初中阶为古朴胡桃玄铁框，高阶（如炉火纯青及以上）蜕变为璀璨鎏金框
	if _portrait_frame_overlay != null:
		var target_frame: Texture2D = _portrait_frame_gold_tex if unit.has_gold_realm_frame() else _portrait_frame_iron_tex
		if target_frame != null:
			_portrait_frame_overlay.texture = target_frame

	var portrait_tex: Texture2D = _load_texture_cached(unit.portrait_path)
	var show_2d: bool = (portrait_tex != null) and (not _force_3d_preview)
	_toggle_portrait_btn.visible = (portrait_tex != null)
	_toggle_portrait_btn.text = "切换 3D" if show_2d else "切换立绘"

	if show_2d:
		_portrait_texture.texture = portrait_tex
		_portrait_texture.visible = true
		_portrait_viewport_container.visible = false
		if _last_animated_unit_id != unit.id:
			_last_animated_unit_id = unit.id
			_animate_portrait_entrance()
	else:
		_portrait_texture.visible = false
		_portrait_viewport_container.visible = true
		_rebuild_3d_portrait_preview(unit)

	_refresh_equip_slot_card(unit, ItemData.SLOT_WEAPON, _weapon_slot_panel, _weapon_slot_title, _weapon_icon, _weapon_glyph, _weapon_name_lbl)
	_refresh_equip_slot_card(unit, ItemData.SLOT_ARMOR, _armor_slot_panel, _armor_slot_title, _armor_icon, _armor_glyph, _armor_name_lbl)
	_refresh_equip_slot_card(unit, ItemData.SLOT_ACCESSORY, _accessory_slot_panel, _accessory_slot_title, _accessory_icon, _accessory_glyph, _accessory_name_lbl)


func _animate_portrait_entrance() -> void:
	if _portrait_tween != null and _portrait_tween.is_running():
		_portrait_tween.kill()
	_portrait_texture.modulate.a = 0.0
	_portrait_tween = create_tween()
	_portrait_tween.tween_property(_portrait_texture, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _rebuild_3d_portrait_preview(unit: UnitData) -> void:
	if _portrait_model_pivot == null:
		return
	for child: Node in _portrait_model_pivot.get_children():
		child.queue_free()

	var preview_vis: UnitVisual = UnitVisual.new()
	preview_vis.setup(unit, Vector3.ZERO)
	preview_vis.rotation.y = 0.0
	var name_lbl: Node = preview_vis.get_node_or_null("NameLabel")
	if name_lbl is Node3D:
		(name_lbl as Node3D).visible = false
	var status_lbl: Node = preview_vis.get_node_or_null("StatusLabel")
	if status_lbl is Node3D:
		(status_lbl as Node3D).visible = false
	_portrait_model_pivot.add_child(preview_vis)


func _refresh_stats_column(unit: UnitData) -> void:
	var seal_chars: String = unit.title.substr(0, 2) if unit.title.length() >= 2 else "侠客"
	_seal_label.text = "%s\n%s" % [seal_chars.substr(0, 1), seal_chars.substr(1, 1)]
	_name_label.text = unit.display_name
	_name_label.add_theme_color_override("font_color", _col_main())

	var realm_badge: String = "✦ %s" % unit.realm if unit.has_gold_realm_frame() else unit.realm
	_title_realm_label.text = "%s  ·  %s" % [unit.title, realm_badge]
	if unit.has_gold_realm_frame():
		_title_realm_label.add_theme_color_override("font_color", Color(0.96, 0.78, 0.40, 1.0) if _is_night_active else Color(0.70, 0.46, 0.10, 1.0))
	else:
		_title_realm_label.add_theme_color_override("font_color", _col_sub())

	_hp_title_lbl.add_theme_color_override("font_color", _col_sub())
	_hp_val_label.add_theme_color_override("font_color", _col_main())
	_guard_title_lbl.add_theme_color_override("font_color", _col_sub())
	_guard_val_label.add_theme_color_override("font_color", _col_main())

	_hp_bar.max_value = float(maxi(1, unit.max_hp))
	_hp_bar.value = float(clampi(unit.hp, 0, unit.max_hp))
	_hp_val_label.text = "%d / %d" % [unit.hp, unit.max_hp]

	_guard_bar.max_value = float(maxi(1, unit.max_guard))
	_guard_bar.value = float(clampi(unit.guard, 0, unit.max_guard))
	_guard_val_label.text = "%d / %d" % [unit.guard, unit.max_guard]

	for child: Node in _attr_grid.get_children():
		child.queue_free()

	var mods: InnerArtModifiers = unit.active_modifiers
	var vault_str: String = "越障 H%d" % unit.max_vault_height if unit.can_vault_obstacles else "未习得"

	var rows: Array[Array] = [
		["攻击", str(unit.atk), unit.atk - unit.base_atk],
		["防御", str(unit.def), unit.def - unit.base_def],
		["速度", str(unit.speed), unit.speed - unit.base_speed],
		["移动力", str(unit.move_range), unit.move_range - unit.base_move_range],
		["攀爬上限", "+%d 层" % unit.max_jump_up, unit.max_jump_up - unit.base_max_jump_up],
		["轻功越障", vault_str, 0],
		["破体加成", "+%d" % mods.guard_damage_bonus if mods.guard_damage_bonus > 0 else "—", 0],
		["碰撞增伤", "+%d" % mods.collision_damage_bonus if mods.collision_damage_bonus > 0 else "—", 0],
	]

	for row: Array in rows:
		var cell: HBoxContainer = HBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", 6)

		var k_lbl: Label = Label.new()
		k_lbl.text = String(row[0])
		k_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		k_lbl.add_theme_font_size_override("font_size", 13)
		k_lbl.add_theme_color_override("font_color", _col_sub())
		cell.add_child(k_lbl)

		var v_lbl: Label = Label.new()
		var delta: int = int(row[2])
		v_lbl.text = "%s (+%d)" % [String(row[1]), delta] if delta > 0 else String(row[1])
		if _bold_font != null:
			v_lbl.add_theme_font_override("font", _bold_font)
		v_lbl.add_theme_font_size_override("font_size", 13)
		v_lbl.add_theme_color_override("font_color", _col_up() if delta > 0 else _col_main())
		v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cell.add_child(v_lbl)

		_attr_grid.add_child(cell)

	for child: Node in _inner_slots_box.get_children():
		child.queue_free()

	var main_art: InnerArtData = _inner_arts.get(unit.main_inner_art_id, null) as InnerArtData
	var sub1_art: InnerArtData = _inner_arts.get(unit.sub_inner_art_ids[0], null) as InnerArtData
	var sub2_art: InnerArtData = _inner_arts.get(unit.sub_inner_art_ids[1], null) as InnerArtData

	_inner_slots_box.add_child(_build_main_inner_art_card(unit, main_art, mods))

	var subs_row: HBoxContainer = HBoxContainer.new()
	subs_row.add_theme_constant_override("separation", 8)
	subs_row.add_child(_build_sub_inner_art_card(unit, "辅一", sub1_art))
	subs_row.add_child(_build_sub_inner_art_card(unit, "辅二", sub2_art))
	_inner_slots_box.add_child(subs_row)

	for child: Node in _skills_list.get_children():
		child.queue_free()

	for s_id: String in unit.skill_ids:
		var skill: SkillData = _skills.get(s_id, null) as SkillData
		if skill == null:
			continue
		_skills_list.add_child(_build_framed_skill_card(skill))

	var quote_st: StyleBoxFlat = StyleBoxFlat.new()
	quote_st.content_margin_left = 12.0
	quote_st.content_margin_top = 8.0
	quote_st.content_margin_right = 12.0
	quote_st.content_margin_bottom = 8.0
	quote_st.border_width_left = 3
	quote_st.corner_radius_top_right = 3
	quote_st.corner_radius_bottom_right = 3
	if _is_night_active:
		quote_st.bg_color = Color(0.08, 0.11, 0.17, 0.45)
		quote_st.border_color = COLOR_GOLD_ACCENT
	else:
		quote_st.bg_color = Color(0.54, 0.42, 0.26, 0.10)
		quote_st.border_color = COLOR_CINNABAR
	_bio_quote_box.add_theme_stylebox_override("panel", quote_st)

	var bio_raw: String = unit.bio if not unit.bio.is_empty() else "江湖路远，尚待书写。"
	_bio_label.text = "[color=%s]%s[/color]" % [_hex_main(), bio_raw]


func _make_framed_card_style(is_highlight: bool) -> StyleBoxFlat:
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.content_margin_left = 8.0
	st.content_margin_top = 6.0
	st.content_margin_right = 10.0
	st.content_margin_bottom = 6.0
	if _is_night_active:
		st.bg_color = Color(0.13, 0.18, 0.27, 0.86) if is_highlight else Color(0.10, 0.14, 0.21, 0.72)
		st.border_color = Color(0.86, 0.70, 0.42, 0.65) if is_highlight else Color(0.55, 0.50, 0.42, 0.34)
	else:
		st.bg_color = Color(0.995, 0.978, 0.940, 0.90) if is_highlight else Color(0.972, 0.948, 0.900, 0.78)
		st.border_color = Color(0.70, 0.45, 0.22, 0.55) if is_highlight else Color(0.52, 0.40, 0.26, 0.30)
	st.border_width_left = 2 if is_highlight else 1
	st.border_width_top = 1
	st.border_width_right = 1
	st.border_width_bottom = 1
	st.corner_radius_top_left = 5
	st.corner_radius_top_right = 5
	st.corner_radius_bottom_left = 5
	st.corner_radius_bottom_right = 5
	return st


func _build_framed_icon_widget(icon_path: String, fallback_glyph: String, side: float, use_gold_frame: bool) -> Control:
	var box: Control = Control.new()
	box.custom_minimum_size = Vector2(side, side)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var fill: Panel = Panel.new()
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.anchor_left = 0.06
	fill.anchor_top = 0.06
	fill.anchor_right = 0.94
	fill.anchor_bottom = 0.94
	var fst: StyleBoxFlat = StyleBoxFlat.new()
	fst.bg_color = NIGHT_SLOT_BG if _is_night_active else DAY_SLOT_BG
	fst.corner_radius_top_left = 6
	fst.corner_radius_top_right = 6
	fst.corner_radius_bottom_left = 6
	fst.corner_radius_bottom_right = 6
	fill.add_theme_stylebox_override("panel", fst)
	box.add_child(fill)

	var tex: Texture2D = _load_texture_cached(icon_path)
	if tex != null:
		var ir: TextureRect = TextureRect.new()
		ir.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ir.anchor_left = 0.12
		ir.anchor_top = 0.12
		ir.anchor_right = 0.88
		ir.anchor_bottom = 0.88
		ir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ir.texture = tex
		box.add_child(ir)
	else:
		var gl: Label = Label.new()
		gl.set_anchors_preset(Control.PRESET_FULL_RECT)
		gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		gl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		gl.text = fallback_glyph
		if _bold_font != null:
			gl.add_theme_font_override("font", _bold_font)
		gl.add_theme_font_size_override("font_size", 15)
		gl.add_theme_color_override("font_color", _col_sub())
		box.add_child(gl)

	var f_tex: Texture2D = _slot_frame_tex if use_gold_frame else (_slot_frame_iron_tex if _slot_frame_iron_tex != null else _slot_frame_tex)
	if f_tex != null:
		var fr: TextureRect = TextureRect.new()
		fr.set_anchors_preset(Control.PRESET_FULL_RECT)
		fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fr.stretch_mode = TextureRect.STRETCH_SCALE
		fr.texture = f_tex
		box.add_child(fr)
	return box


func _build_main_inner_art_card(unit: UnitData, art: InnerArtData, mods: InnerArtModifiers) -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_framed_card_style(true))

	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	card.add_child(hb)

	var icon_p: String = art.icon_path if art != null else ""
	hb.add_child(_build_framed_icon_widget(icon_p, "心", 42.0, true))

	var vb: VBoxContainer = VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 2)
	hb.add_child(vb)

	var top_hb: HBoxContainer = HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 6)
	vb.add_child(top_hb)

	var title_lbl: Label = Label.new()
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.text = ("★ 主位 · " + art.display_name) if art != null else "★ 主位 · 空置"
	if _bold_font != null:
		title_lbl.add_theme_font_override("font", _bold_font)
	title_lbl.add_theme_font_size_override("font_size", 13)
	title_lbl.add_theme_color_override("font_color", _col_accent() if art != null else _col_sub())
	top_hb.add_child(title_lbl)

	if art != null and not mods.main_exclusive_name.is_empty():
		var excl_lbl: Label = Label.new()
		excl_lbl.text = "【%s】" % mods.main_exclusive_name
		if _bold_font != null:
			excl_lbl.add_theme_font_override("font", _bold_font)
		excl_lbl.add_theme_font_size_override("font_size", 12)
		excl_lbl.add_theme_color_override("font_color", COLOR_GOLD_ACCENT if _is_night_active else Color(0.58, 0.36, 0.12, 1.0))
		top_hb.add_child(excl_lbl)

	var desc_lbl: Label = Label.new()
	desc_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	desc_lbl.text = art.tagline if art != null else "点击前往内功页装配主位心法"
	desc_lbl.add_theme_font_size_override("font_size", 11)
	desc_lbl.add_theme_color_override("font_color", _col_sub())
	vb.add_child(desc_lbl)

	card.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			open_tab(TabIndex.INNER_ARTS, unit)
	)
	return card


func _build_sub_inner_art_card(unit: UnitData, slot_tag: String, art: InnerArtData) -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _make_framed_card_style(false))

	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	card.add_child(hb)

	var icon_p: String = art.icon_path if art != null else ""
	hb.add_child(_build_framed_icon_widget(icon_p, "辅", 34.0, false))

	var vb: VBoxContainer = VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 1)
	hb.add_child(vb)

	var tag_lbl: Label = Label.new()
	tag_lbl.text = slot_tag
	tag_lbl.add_theme_font_size_override("font_size", 10)
	tag_lbl.add_theme_color_override("font_color", _col_sub())
	vb.add_child(tag_lbl)

	var name_lbl: Label = Label.new()
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.text = art.display_name if art != null else "空置"
	if _bold_font != null and art != null:
		name_lbl.add_theme_font_override("font", _bold_font)
	name_lbl.add_theme_font_size_override("font_size", 12)
	name_lbl.add_theme_color_override("font_color", _col_main() if art != null else _col_sub())
	vb.add_child(name_lbl)

	card.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			open_tab(TabIndex.INNER_ARTS, unit)
	)
	return card


func _build_framed_skill_card(skill: SkillData) -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_framed_card_style(false))

	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 9)
	card.add_child(hb)

	hb.add_child(_build_framed_icon_widget(skill.icon_path, "武", 36.0, false))

	var vb: VBoxContainer = VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 2)
	hb.add_child(vb)

	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 6)
	vb.add_child(top_row)

	var s_name: Label = Label.new()
	s_name.text = skill.display_name
	s_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _bold_font != null:
		s_name.add_theme_font_override("font", _bold_font)
	s_name.add_theme_font_size_override("font_size", 13)
	s_name.add_theme_color_override("font_color", _col_main())
	top_row.add_child(s_name)

	var tags: PackedStringArray = PackedStringArray()
	tags.append("射程%d~%d" % [skill.min_range, skill.max_range] if skill.min_range != skill.max_range else "射程%d" % skill.max_range)
	if skill.knockback_distance > 0:
		tags.append("击退%d" % skill.knockback_distance)
	if skill.pull_distance > 0:
		tags.append("拉拽%d" % skill.pull_distance)
	if skill.guard_damage_bonus > 0:
		tags.append("破体+%d" % skill.guard_damage_bonus)

	var s_meta: Label = Label.new()
	s_meta.text = " · ".join(tags)
	s_meta.add_theme_font_size_override("font_size", 11)
	s_meta.add_theme_color_override("font_color", COLOR_GOLD_ACCENT if _is_night_active else Color(0.54, 0.36, 0.16, 1.0))
	top_row.add_child(s_meta)

	var s_desc: Label = Label.new()
	s_desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	s_desc.text = skill.description
	s_desc.add_theme_font_size_override("font_size", 11)
	s_desc.add_theme_color_override("font_color", _col_sub())
	vb.add_child(s_desc)

	return card


func _refresh_equip_slot_card(
	unit: UnitData,
	slot_type: String,
	slot_panel: Control,
	slot_title_lbl: Label,
	icon_rect: TextureRect,
	glyph_lbl: Label,
	name_lbl: Label
) -> void:
	var item_id: String = unit.get_equipped_item_id(slot_type)
	var item: ItemData = _items_registry.get(item_id, null) as ItemData
	var is_sel: bool = (_selected_equipped_slot == slot_type)

	slot_title_lbl.add_theme_color_override("font_color", _col_sub())

	var inner_fill: Panel = slot_panel.get_node_or_null("InnerFill") as Panel
	if inner_fill != null:
		var p_style: StyleBoxFlat = StyleBoxFlat.new()
		if _is_night_active:
			p_style.bg_color = NIGHT_SLOT_SEL if is_sel else NIGHT_SLOT_BG
		else:
			p_style.bg_color = DAY_SLOT_SEL if is_sel else DAY_SLOT_BG
		p_style.corner_radius_top_left = 8
		p_style.corner_radius_top_right = 8
		p_style.corner_radius_bottom_left = 8
		p_style.corner_radius_bottom_right = 8
		inner_fill.add_theme_stylebox_override("panel", p_style)

	var frame_rect: TextureRect = slot_panel.get_node_or_null("SlotFrame") as TextureRect
	if frame_rect != null:
		frame_rect.modulate = Color(1.25, 0.92, 0.62, 1.0) if is_sel else Color(1.0, 1.0, 1.0, 1.0)

	if item != null:
		var tex: Texture2D = _load_texture_cached(item.icon_path)
		if tex != null:
			icon_rect.texture = tex
			icon_rect.visible = true
			glyph_lbl.visible = false
		else:
			icon_rect.visible = false
			glyph_lbl.visible = true
			glyph_lbl.text = _slot_to_glyph(slot_type, item)
			glyph_lbl.add_theme_color_override("font_color", _col_accent() if item.rarity == "epic" else _col_main())
		name_lbl.text = item.display_name
		name_lbl.add_theme_color_override("font_color", _col_accent() if is_sel else _col_main())
	else:
		icon_rect.visible = false
		glyph_lbl.visible = true
		glyph_lbl.text = _slot_to_glyph(slot_type, null)
		glyph_lbl.add_theme_color_override("font_color", Color(0.55, 0.52, 0.46, 0.45))
		name_lbl.text = "空置"
		name_lbl.add_theme_color_override("font_color", _col_sub())


func _set_backpack_filter(filter_key: String) -> void:
	_hide_item_popup()
	_backpack_filter = filter_key
	_selected_backpack_index = -1
	_selected_equipped_slot = ""
	_refresh_character_page()


func _refresh_backpack_column(unit: UnitData) -> void:
	_style_filter_tab(_filter_all_btn, _backpack_filter == "all")
	_style_filter_tab(_filter_weapon_btn, _backpack_filter == ItemData.SLOT_WEAPON)
	_style_filter_tab(_filter_armor_btn, _backpack_filter == ItemData.SLOT_ARMOR)
	_style_filter_tab(_filter_acc_btn, _backpack_filter == ItemData.SLOT_ACCESSORY)

	for child: Node in _backpack_grid.get_children():
		child.queue_free()

	if _inventory == null:
		return

	var entries: Array[Dictionary] = _inventory.get_filtered_entries(_backpack_filter, _items_registry)

	for entry: Dictionary in entries:
		var bp_idx: int = int(entry["backpack_index"])
		var item: ItemData = entry["item"] as ItemData
		var is_selected: bool = (_popup_pinned and _popup_target_slot.is_empty() and bp_idx == _popup_target_bp_index)
		_backpack_grid.add_child(_build_backpack_grid_cell(unit, item, bp_idx, is_selected))

	var total_cells: int = maxi(MIN_BACKPACK_SLOTS, int(ceil(float(entries.size()) / float(BACKPACK_COLUMNS))) * BACKPACK_COLUMNS)
	for _i: int in range(entries.size(), total_cells):
		_backpack_grid.add_child(_build_empty_grid_cell())


func _make_cell_style(is_selected: bool, is_hovered: bool) -> StyleBoxFlat:
	var st: StyleBoxFlat = StyleBoxFlat.new()
	if _is_night_active:
		if is_selected:
			st.bg_color = NIGHT_SLOT_SEL
		elif is_hovered:
			st.bg_color = NIGHT_SLOT_HOVER
		else:
			st.bg_color = NIGHT_SLOT_BG
	else:
		if is_selected:
			st.bg_color = DAY_SLOT_SEL
		elif is_hovered:
			st.bg_color = DAY_SLOT_HOVER
		else:
			st.bg_color = DAY_SLOT_BG
	st.corner_radius_top_left = 6
	st.corner_radius_top_right = 6
	st.corner_radius_bottom_left = 6
	st.corner_radius_bottom_right = 6
	return st


func _build_backpack_grid_cell(unit: UnitData, item: ItemData, bp_idx: int, is_selected: bool) -> Control:
	var cell: Control = Control.new()
	cell.custom_minimum_size = Vector2(60.0, 60.0)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var inner_fill: Panel = Panel.new()
	inner_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner_fill.anchor_left = 0.06
	inner_fill.anchor_top = 0.06
	inner_fill.anchor_right = 0.94
	inner_fill.anchor_bottom = 0.94
	var normal_style: StyleBoxFlat = _make_cell_style(is_selected, false)
	var hover_style: StyleBoxFlat = _make_cell_style(is_selected, true)
	inner_fill.add_theme_stylebox_override("panel", normal_style)
	cell.add_child(inner_fill)

	var use_gold_slot: bool = (item.rarity == "epic") or is_selected
	var slot_tex: Texture2D = _slot_frame_tex if use_gold_slot else (_slot_frame_iron_tex if _slot_frame_iron_tex != null else _slot_frame_tex)

	var frame_overlay: TextureRect = TextureRect.new()
	frame_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame_overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame_overlay.stretch_mode = TextureRect.STRETCH_SCALE
	frame_overlay.texture = slot_tex
	var base_mod: Color = Color(1.24, 0.95, 0.65, 1.0) if is_selected else Color(1.0, 1.0, 1.0, 0.96)
	var hover_mod: Color = Color(1.26, 1.08, 0.82, 1.0)
	frame_overlay.modulate = base_mod

	var click_btn: Button = Button.new()
	click_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	click_btn.flat = true
	var captured_idx: int = bp_idx
	click_btn.mouse_entered.connect(func() -> void:
		inner_fill.add_theme_stylebox_override("panel", hover_style)
		frame_overlay.modulate = hover_mod
		frame_overlay.texture = _slot_frame_tex
		if not _popup_pinned:
			_show_item_popup_for_backpack(unit, captured_idx, cell, false)
	)
	click_btn.mouse_exited.connect(func() -> void:
		inner_fill.add_theme_stylebox_override("panel", normal_style)
		frame_overlay.modulate = base_mod
		frame_overlay.texture = slot_tex
		if not _popup_pinned:
			_schedule_hover_popup_check(cell)
	)
	click_btn.pressed.connect(func() -> void:
		if _popup_pinned and _popup_target_slot.is_empty() and _popup_target_bp_index == captured_idx:
			_on_equip_backpack_index(captured_idx)
		else:
			_selected_equipped_slot = ""
			_selected_backpack_index = captured_idx
			_show_item_popup_for_backpack(unit, captured_idx, cell, true)
			_refresh_character_page()
	)
	cell.add_child(click_btn)

	var tex: Texture2D = _load_texture_cached(item.icon_path)
	if tex != null:
		var icon_rect: TextureRect = TextureRect.new()
		icon_rect.anchor_left = 0.14
		icon_rect.anchor_top = 0.14
		icon_rect.anchor_right = 0.86
		icon_rect.anchor_bottom = 0.86
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_rect.texture = tex
		cell.add_child(icon_rect)
	else:
		var g_lbl: Label = Label.new()
		g_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		g_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		g_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		g_lbl.text = _slot_to_glyph(item.slot_type, item)
		if _bold_font != null:
			g_lbl.add_theme_font_override("font", _bold_font)
		g_lbl.add_theme_font_size_override("font_size", 18)
		g_lbl.add_theme_color_override("font_color", _col_accent() if item.rarity == "epic" else _col_main())
		cell.add_child(g_lbl)

	if slot_tex != null:
		cell.add_child(frame_overlay)

	return cell


func _build_empty_grid_cell() -> Control:
	var cell: Control = Control.new()
	cell.custom_minimum_size = Vector2(60.0, 60.0)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var inner_fill: Panel = Panel.new()
	inner_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner_fill.anchor_left = 0.06
	inner_fill.anchor_top = 0.06
	inner_fill.anchor_right = 0.94
	inner_fill.anchor_bottom = 0.94
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = NIGHT_SLOT_EMPTY if _is_night_active else DAY_SLOT_EMPTY
	st.corner_radius_top_left = 6
	st.corner_radius_top_right = 6
	st.corner_radius_bottom_left = 6
	st.corner_radius_bottom_right = 6
	inner_fill.add_theme_stylebox_override("panel", st)
	cell.add_child(inner_fill)

	var empty_tex: Texture2D = _slot_frame_iron_tex if _slot_frame_iron_tex != null else _slot_frame_tex
	if empty_tex != null:
		var frame_overlay: TextureRect = TextureRect.new()
		frame_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		frame_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame_overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frame_overlay.stretch_mode = TextureRect.STRETCH_SCALE
		frame_overlay.texture = empty_tex
		frame_overlay.modulate = Color(1.0, 1.0, 1.0, 0.34 if _is_night_active else 0.42)
		cell.add_child(frame_overlay)
	return cell


# ==================== 悬浮 / 点击弹出式物品详情卡（含「使用 / 卸载」按钮） ====================

func _style_popup_theme() -> void:
	if _popup_bg_tex != null:
		_popup_bg_tex.texture = _panel_night_tex if (_is_night_active and _panel_night_tex != null) else _panel_day_tex
	if _popup_shadow != null:
		var sh: StyleBoxFlat = StyleBoxFlat.new()
		sh.bg_color = Color(0.02, 0.02, 0.03, 0.48)
		sh.corner_radius_top_left = 14
		sh.corner_radius_top_right = 14
		sh.corner_radius_bottom_left = 14
		sh.corner_radius_bottom_right = 14
		sh.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
		sh.shadow_size = 16
		sh.shadow_offset = Vector2(0, 6)
		_popup_shadow.add_theme_stylebox_override("panel", sh)
	if _popup_icon_fill != null:
		var fst: StyleBoxFlat = StyleBoxFlat.new()
		fst.bg_color = NIGHT_SLOT_BG if _is_night_active else DAY_SLOT_BG
		fst.corner_radius_top_left = 6
		fst.corner_radius_top_right = 6
		fst.corner_radius_bottom_left = 6
		fst.corner_radius_bottom_right = 6
		_popup_icon_fill.add_theme_stylebox_override("panel", fst)


func _position_popup_near(anchor_ctrl: Control) -> void:
	if anchor_ctrl == null or _item_popup == null:
		return
	var a_rect: Rect2 = anchor_ctrl.get_global_rect()
	var pop_size: Vector2 = _item_popup.size
	if pop_size.x < 100.0:
		pop_size = Vector2(360.0, 260.0)
	var vp_size: Vector2 = get_viewport_rect().size

	# 右半屏（行囊格子）优先向左侧弹出；左半屏（已佩装备槽）优先向右上方弹出
	var px: float = a_rect.position.x - pop_size.x - 12.0
	if a_rect.position.x < vp_size.x * 0.52:
		px = a_rect.position.x + a_rect.size.x + 12.0
	var py: float = a_rect.position.y - 12.0

	px = clampf(px, 20.0, vp_size.x - pop_size.x - 20.0)
	py = clampf(py, 72.0, vp_size.y - pop_size.y - 24.0)
	_item_popup.global_position = Vector2(px, py)


func show_backpack_popup_at_index(bp_idx: int, pin: bool = true) -> void:
	var unit: UnitData = _get_selected_char_unit()
	if unit == null:
		return
	var anchor: Control = _backpack_grid.get_child(bp_idx) as Control if bp_idx >= 0 and bp_idx < _backpack_grid.get_child_count() else _backpack_grid
	_show_item_popup_for_backpack(unit, bp_idx, anchor, pin)


func _show_item_popup_for_backpack(unit: UnitData, bp_idx: int, anchor_ctrl: Control, pin: bool) -> void:
	if _inventory == null or bp_idx < 0 or bp_idx >= _inventory.backpack_item_ids.size():
		return
	var item_id: String = _inventory.backpack_item_ids[bp_idx]
	var item: ItemData = _items_registry.get(item_id, null) as ItemData
	if item == null:
		return

	_popup_pinned = pin
	_popup_target_bp_index = bp_idx
	_popup_target_slot = ""
	_popup_dismiss_catcher.visible = pin

	_style_popup_theme()
	_set_popup_icon(item)

	var current_id: String = unit.get_equipped_item_id(item.slot_type)
	var current_item: ItemData = _items_registry.get(current_id, null) as ItemData
	var compare_bbcode: String = _build_item_compare_bbcode(item, current_item)

	_popup_title.text = item.display_name
	_popup_title.add_theme_color_override("font_color", _col_accent() if item.rarity == "epic" else _col_main())
	_popup_sub.text = "%s  ·  %s" % [item.get_slot_label(), item.get_rarity_label()]
	_popup_sub.add_theme_color_override("font_color", _col_sub())
	_popup_body.text = "[color=%s]%s[/color]\n%s\n[color=%s]%s[/color]" % [
		_hex_main(),
		item.get_stats_summary(),
		compare_bbcode,
		_hex_sub(),
		item.description,
	]
	_popup_hint_lbl.text = "已锁定详情" if pin else "单击锁定 · 可直接点使用"
	_popup_hint_lbl.add_theme_color_override("font_color", _col_sub())
	_popup_close_btn.visible = pin
	_popup_use_btn.disabled = false
	_popup_use_btn.text = "使 用"

	_item_popup.visible = true
	_position_popup_near(anchor_ctrl)


func _show_item_popup_for_equipped(unit: UnitData, slot_type: String, anchor_ctrl: Control, pin: bool) -> void:
	var item_id: String = unit.get_equipped_item_id(slot_type)
	var item: ItemData = _items_registry.get(item_id, null) as ItemData
	if item == null:
		return

	_popup_pinned = pin
	_popup_target_bp_index = -1
	_popup_target_slot = slot_type
	_popup_dismiss_catcher.visible = pin

	_style_popup_theme()
	_set_popup_icon(item)

	_popup_title.text = item.display_name
	_popup_title.add_theme_color_override("font_color", _col_accent() if item.rarity == "epic" else _col_main())
	_popup_sub.text = "已佩戴  ·  %s（%s）" % [item.get_slot_label(), item.get_rarity_label()]
	_popup_sub.add_theme_color_override("font_color", _col_sub())
	_popup_body.text = "[color=%s]%s[/color]\n[color=%s]%s[/color]" % [
		_hex_main(),
		item.get_stats_summary(),
		_hex_sub(),
		item.description,
	]
	_popup_hint_lbl.text = "已锁定详情" if pin else "单击锁定 · 可直接卸下"
	_popup_hint_lbl.add_theme_color_override("font_color", _col_sub())
	_popup_close_btn.visible = pin
	_popup_use_btn.disabled = false
	_popup_use_btn.text = "卸 下"

	_item_popup.visible = true
	_position_popup_near(anchor_ctrl)


func _set_popup_icon(item: ItemData) -> void:
	var tex: Texture2D = _load_texture_cached(item.icon_path)
	if tex != null:
		_popup_icon.texture = tex
		_popup_icon.visible = true
		_popup_glyph.visible = false
	else:
		_popup_icon.visible = false
		_popup_glyph.visible = true
		_popup_glyph.text = _slot_to_glyph(item.slot_type, item)
		_popup_glyph.add_theme_color_override("font_color", _col_accent() if item.rarity == "epic" else _col_main())


func _schedule_hover_popup_check(source_ctrl: Control) -> void:
	get_tree().create_timer(0.08).timeout.connect(func() -> void:
		if _popup_pinned or not _item_popup.visible:
			return
		var mp: Vector2 = get_global_mouse_position()
		var over_popup: bool = _item_popup.get_global_rect().grow(8.0).has_point(mp)
		var over_source: bool = is_instance_valid(source_ctrl) and source_ctrl.get_global_rect().grow(4.0).has_point(mp)
		if not over_popup and not over_source:
			_hide_item_popup()
	)


func _on_popup_mouse_exited() -> void:
	if _popup_pinned:
		return
	get_tree().create_timer(0.08).timeout.connect(func() -> void:
		if _popup_pinned or not _item_popup.visible:
			return
		var mp: Vector2 = get_global_mouse_position()
		if not _item_popup.get_global_rect().grow(6.0).has_point(mp):
			_hide_item_popup()
	)


func _hide_item_popup() -> void:
	_popup_pinned = false
	_popup_target_bp_index = -1
	_popup_target_slot = ""
	if _item_popup != null:
		_item_popup.visible = false
	if _popup_dismiss_catcher != null:
		_popup_dismiss_catcher.visible = false


func _on_popup_use_pressed() -> void:
	if not _popup_target_slot.is_empty():
		var slot: String = _popup_target_slot
		_hide_item_popup()
		_on_unequip_slot(slot)
	elif _popup_target_bp_index >= 0:
		var idx: int = _popup_target_bp_index
		_hide_item_popup()
		_on_equip_backpack_index(idx)


func _build_item_compare_bbcode(new_item: ItemData, old_item: ItemData) -> String:
	var diffs: PackedStringArray = PackedStringArray()
	var pairs: Array[Array] = [
		["攻击", new_item.atk_bonus - (old_item.atk_bonus if old_item != null else 0)],
		["防御", new_item.def_bonus - (old_item.def_bonus if old_item != null else 0)],
		["气血", new_item.max_hp_bonus - (old_item.max_hp_bonus if old_item != null else 0)],
		["护体", new_item.max_guard_bonus - (old_item.max_guard_bonus if old_item != null else 0)],
		["速度", new_item.speed_bonus - (old_item.speed_bonus if old_item != null else 0)],
		["移动力", new_item.move_range_bonus - (old_item.move_range_bonus if old_item != null else 0)],
		["攀爬", new_item.max_jump_up_bonus - (old_item.max_jump_up_bonus if old_item != null else 0)],
	]

	var c_up: String = _hex_up()
	var c_dn: String = _hex_down()
	for p: Array in pairs:
		var lbl: String = String(p[0])
		var delta: int = int(p[1])
		if delta > 0:
			diffs.append("[color=%s]%s +%d ▲[/color]" % [c_up, lbl, delta])
		elif delta < 0:
			diffs.append("[color=%s]%s %d ▼[/color]" % [c_dn, lbl, delta])

	if new_item.grant_vault_obstacles and (old_item == null or not old_item.grant_vault_obstacles):
		diffs.append("[color=%s]解锁轻功越障 ▲[/color]" % c_up)

	var target_name: String = "「%s」" % old_item.display_name if old_item != null else "空槽"
	return "[color=%s]对比%s：[/color]%s" % [_hex_sub(), target_name, "  ".join(diffs) if not diffs.is_empty() else "[color=%s]属性持平[/color]" % _hex_sub()]


func _on_equip_backpack_index(bp_idx: int) -> void:
	var unit: UnitData = _get_selected_char_unit()
	if unit == null or _inventory == null or bp_idx < 0:
		return
	if _inventory.equip_from_backpack(unit, bp_idx, _items_registry, _inner_arts):
		_selected_backpack_index = -1
		_selected_equipped_slot = ""
		_refresh_character_page()
		unit_loadout_changed.emit(unit)


func _on_unequip_slot(slot_type: String) -> void:
	var unit: UnitData = _get_selected_char_unit()
	if unit == null or _inventory == null:
		return
	if _inventory.unequip_from_unit(unit, slot_type, _items_registry, _inner_arts):
		_selected_equipped_slot = ""
		_refresh_character_page()
		unit_loadout_changed.emit(unit)


# ==================== 页面 2：内功页（1 主 2 辅） ====================

func _populate_ia_dropdowns() -> void:
	var dropdowns: Array[OptionButton] = [_ia_main_option, _ia_sub1_option, _ia_sub2_option]
	for dd: OptionButton in dropdowns:
		dd.clear()
		dd.add_item("（空置槽位）", 0)
		for i: int in range(_inner_art_ids_ordered.size()):
			var art_id: String = _inner_art_ids_ordered[i]
			var art: InnerArtData = _inner_arts[art_id] as InnerArtData
			dd.add_item("%s（%s）" % [art.display_name, art.tagline], i + 1)


func _populate_ia_unit_selector() -> void:
	_ia_unit_option.clear()
	for i: int in range(_units.size()):
		var u: UnitData = _units[i]
		_ia_unit_option.add_item("【%s】%s · %s" % [u.get_faction_label(), u.display_name, u.title], i)


func _get_selected_ia_unit() -> UnitData:
	if _units.is_empty():
		return null
	return _units[clampi(_selected_ia_unit_index, 0, _units.size() - 1)]


func _art_id_to_opt(art_id: String) -> int:
	if art_id.is_empty():
		return 0
	var pos: int = _inner_art_ids_ordered.find(art_id)
	return (pos + 1) if pos >= 0 else 0


func _opt_to_art_id(opt_idx: int) -> String:
	if opt_idx <= 0:
		return ""
	var arr_idx: int = opt_idx - 1
	return _inner_art_ids_ordered[arr_idx] if arr_idx < _inner_art_ids_ordered.size() else ""


func _on_ia_slot_changed(is_main_slot: bool, sub_index: int, opt_idx: int) -> void:
	if _updating_ia_ui:
		return
	var unit: UnitData = _get_selected_ia_unit()
	if unit == null:
		return
	unit.equip_inner_art(is_main_slot, sub_index, _opt_to_art_id(opt_idx), _inner_arts, _items_registry)
	_refresh_inner_arts_page()
	unit_loadout_changed.emit(unit)


func _on_ia_swap_sub(sub_index: int) -> void:
	var unit: UnitData = _get_selected_ia_unit()
	if unit == null:
		return
	unit.swap_main_with_sub(sub_index, _inner_arts, _items_registry)
	_refresh_inner_arts_page()
	unit_loadout_changed.emit(unit)


func _refresh_inner_arts_page() -> void:
	var unit: UnitData = _get_selected_ia_unit()
	if unit == null:
		return

	_updating_ia_ui = true
	_ia_unit_option.selected = _selected_ia_unit_index
	_ia_main_option.selected = _art_id_to_opt(unit.main_inner_art_id)
	_ia_sub1_option.selected = _art_id_to_opt(unit.sub_inner_art_ids[0])
	_ia_sub2_option.selected = _art_id_to_opt(unit.sub_inner_art_ids[1])
	_updating_ia_ui = false

	var mods: InnerArtModifiers = unit.active_modifiers
	var main_art: InnerArtData = _inner_arts.get(unit.main_inner_art_id, null) as InnerArtData
	var sub1_art: InnerArtData = _inner_arts.get(unit.sub_inner_art_ids[0], null) as InnerArtData
	var sub2_art: InnerArtData = _inner_arts.get(unit.sub_inner_art_ids[1], null) as InnerArtData

	var excl_line: String = "【%s】%s" % [mods.main_exclusive_name, mods.main_exclusive_desc] if not mods.main_exclusive_name.is_empty() else "（未装配主位内功）"
	var sub1_line: String = "%s：%s" % [sub1_art.display_name, sub1_art.get_slot_summary(false)] if sub1_art != null else "空置"
	var sub2_line: String = "%s：%s" % [sub2_art.display_name, sub2_art.get_slot_summary(false)] if sub2_art != null else "空置"

	_ia_stats_label.text = "综合生效面板（基础 + 内功 + 装备）\n气血：%d (%+d)   护体：%d (%+d)\n攻击：%d (%+d)   防御：%d (%+d)\n速度：%d (%+d)   移动力：%d (%+d)   攀爬：+%d\n\n★ 主位专属（%s）：\n%s\n\n● 辅位一：%s\n● 辅位二：%s" % [
		unit.max_hp,
		mods.max_hp_bonus,
		unit.max_guard,
		mods.max_guard_bonus,
		unit.atk,
		mods.atk_bonus,
		unit.def,
		mods.def_bonus,
		unit.speed,
		mods.speed_bonus,
		unit.move_range,
		mods.move_range_bonus,
		unit.max_jump_up,
		main_art.display_name if main_art != null else "无",
		excl_line,
		sub1_line,
		sub2_line,
	]

	for child: Node in _ia_catalog_list.get_children():
		child.queue_free()

	for art_id: String in _inner_art_ids_ordered:
		var art: InnerArtData = _inner_arts[art_id] as InnerArtData
		var badge: String = "未装配"
		var is_in_main: bool = false
		if unit.main_inner_art_id == art_id:
			badge = "★ 主位生效"
			is_in_main = true
		elif unit.sub_inner_art_ids[0] == art_id:
			badge = "● 辅位一"
		elif unit.sub_inner_art_ids[1] == art_id:
			badge = "● 辅位二"

		var prereq_names: PackedStringArray = PackedStringArray()
		for p_id: String in art.prerequisites:
			var p_art: InnerArtData = _inner_arts.get(p_id, null) as InnerArtData
			prereq_names.append(p_art.display_name if p_art != null else p_id)
		var prereq_text: String = "前置：" + (" → ".join(prereq_names) if not prereq_names.is_empty() else "无")

		var card: PanelContainer = PanelContainer.new()
		var c_style: StyleBoxFlat = StyleBoxFlat.new()
		c_style.bg_color = DAY_SLOT_SEL if is_in_main else DAY_SLOT_BG
		c_style.border_width_left = 3 if is_in_main else 1
		c_style.border_width_top = 1
		c_style.border_width_right = 1
		c_style.border_width_bottom = 1
		c_style.border_color = COLOR_CINNABAR if is_in_main else Color(0.46, 0.38, 0.27, 0.28)
		c_style.corner_radius_top_left = 3
		c_style.corner_radius_top_right = 3
		c_style.corner_radius_bottom_left = 3
		c_style.corner_radius_bottom_right = 3
		card.add_theme_stylebox_override("panel", c_style)

		var mg: MarginContainer = MarginContainer.new()
		mg.add_theme_constant_override("margin_left", 14)
		mg.add_theme_constant_override("margin_top", 10)
		mg.add_theme_constant_override("margin_right", 14)
		mg.add_theme_constant_override("margin_bottom", 10)

		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)

		var title_lbl: Label = Label.new()
		title_lbl.text = "%s   [%s]   %s" % [art.display_name, art.school, badge]
		if _bold_font != null:
			title_lbl.add_theme_font_override("font", _bold_font)
		title_lbl.add_theme_font_size_override("font_size", 15)
		title_lbl.add_theme_color_override("font_color", COLOR_CINNABAR if is_in_main else DAY_TEXT_MAIN)
		vb.add_child(title_lbl)

		var detail_lbl: Label = Label.new()
		detail_lbl.text = "%s（第%d阶）\n[主位] %s\n[辅位] %s" % [
			prereq_text,
			art.unlock_tier,
			art.get_slot_summary(true),
			art.get_slot_summary(false),
		]
		detail_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail_lbl.add_theme_font_size_override("font_size", 13)
		detail_lbl.add_theme_color_override("font_color", DAY_TEXT_SUB)
		vb.add_child(detail_lbl)

		mg.add_child(vb)
		card.add_child(mg)
		_ia_catalog_list.add_child(card)
