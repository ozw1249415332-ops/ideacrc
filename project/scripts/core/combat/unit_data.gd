class_name UnitData
extends RefCounted

## 战棋角色数据模型（纯逻辑层），由 data/units/*.json 驱动加载。
## 严格分离基础属性（base_*）与内功生效后的实时属性，支持战斗中即时切换「1 主 + 2 辅」内功。

const FACTION_PLAYER: String = "player"
const FACTION_ENEMY: String = "enemy"
const GOLD_FRAME_REALM_TIER: int = 3

var id: String = ""
var display_name: String = ""
var title: String = ""
var realm: String = "初窥门径"
var realm_tier: int = 1
var bio: String = ""
var faction: String = FACTION_PLAYER
var archetype: String = "swordsman"

# 基础面板属性（来自 JSON，不随内功切换被破坏）
var base_max_hp: int = 100
var base_max_guard: int = 100
var base_atk: int = 20
var base_def: int = 10
var base_speed: int = 100
var base_move_range: int = 4
var base_max_jump_up: int = 1
var base_max_jump_down: int = 2
var base_can_vault_obstacles: bool = false
var base_max_vault_height: int = 0

# 生效后的实时属性（基础 + 1主2辅内功）
var max_hp: int = 100
var hp: int = 100
var max_guard: int = 100
var guard: int = 100
var atk: int = 20
var def: int = 10
var speed: int = 100

var move_range: int = 4
var max_jump_up: int = 1
var max_jump_down: int = 2
var can_vault_obstacles: bool = false
var max_vault_height: int = 0
var vault_move_cost: int = 2

var basic_skill_id: String = "basic_sword_slash"
var skill_ids: Array[String] = []

# 内功槽位（1 主 + 2 辅）与装备槽位（兵刃 / 护甲 / 饰品）
var unlocked_sub_slots: int = 2
var main_inner_art_id: String = ""
var sub_inner_art_ids: Array[String] = ["", ""]
var equipped_items: Dictionary = {"weapon": "", "armor": "", "accessory": ""}
var portrait_path: String = ""
var sprite_prefix: String = ""
var model_path: String = ""
var active_modifiers: InnerArtModifiers = InnerArtModifiers.new()

var primary_color: Color = Color(0.25, 0.55, 0.8)
var accent_color: Color = Color(0.9, 0.8, 0.4)

# 战斗实时状态
var coord: Vector2i = Vector2i.ZERO
var facing: int = 0
var ct_value: float = 0.0
var is_alive: bool = true
var has_moved_this_turn: bool = false
var has_acted_this_turn: bool = false
var remaining_move: int = 4
var stun_turns: int = 0


static func _infer_realm_tier(realm_name: String) -> int:
	if realm_name.contains("宗师") or realm_name.contains("返璞") or realm_name.contains("登峰") or realm_name.contains("出神"):
		return 4
	if realm_name.contains("炉火"):
		return 3
	if realm_name.contains("登堂") or realm_name.contains("融会"):
		return 2
	return 1


func has_gold_realm_frame() -> bool:
	return realm_tier >= GOLD_FRAME_REALM_TIER


static func from_dict(raw: Dictionary) -> UnitData:
	var unit: UnitData = UnitData.new()
	unit.id = String(raw.get("id", "unit_unknown"))
	unit.display_name = String(raw.get("display_name", unit.id))
	unit.title = String(raw.get("title", ""))
	unit.realm = String(raw.get("realm", "初窥门径"))
	unit.realm_tier = maxi(1, int(raw.get("realm_tier", _infer_realm_tier(unit.realm))))
	unit.bio = String(raw.get("bio", ""))
	unit.faction = String(raw.get("faction", FACTION_PLAYER))
	unit.archetype = String(raw.get("archetype", "swordsman"))

	unit.base_max_hp = int(raw.get("max_hp", 100))
	unit.base_max_guard = maxi(10, int(raw.get("max_guard", 100)))
	unit.base_atk = int(raw.get("atk", 20))
	unit.base_def = int(raw.get("def", 10))
	unit.base_speed = maxi(1, int(raw.get("speed", 100)))

	unit.base_move_range = maxi(1, int(raw.get("move_range", 4)))
	unit.base_max_jump_up = maxi(0, int(raw.get("max_jump_up", 1)))
	unit.base_max_jump_down = maxi(1, int(raw.get("max_jump_down", 2)))
	unit.base_can_vault_obstacles = bool(raw.get("can_vault_obstacles", false))
	unit.base_max_vault_height = maxi(0, int(raw.get("max_vault_height", 0)))
	unit.vault_move_cost = maxi(1, int(raw.get("vault_move_cost", 2)))

	unit.max_hp = unit.base_max_hp
	unit.hp = unit.max_hp
	unit.max_guard = unit.base_max_guard
	unit.guard = unit.max_guard
	unit.atk = unit.base_atk
	unit.def = unit.base_def
	unit.speed = unit.base_speed
	unit.move_range = unit.base_move_range
	unit.remaining_move = unit.move_range
	unit.max_jump_up = unit.base_max_jump_up
	unit.max_jump_down = unit.base_max_jump_down
	unit.can_vault_obstacles = unit.base_can_vault_obstacles
	unit.max_vault_height = unit.base_max_vault_height

	unit.basic_skill_id = String(raw.get("basic_skill_id", "basic_sword_slash"))
	unit.skill_ids.clear()
	var raw_skills: Variant = raw.get("skill_ids", [])
	if raw_skills is Array:
		var s_arr: Array = raw_skills as Array
		for s_item: Variant in s_arr:
			unit.skill_ids.append(String(s_item))
	if unit.skill_ids.is_empty():
		unit.skill_ids.append(unit.basic_skill_id)
	else:
		unit.basic_skill_id = unit.skill_ids[0]

	# 解析 1 主 2 辅内功默认配置
	unit.unlocked_sub_slots = clampi(int(raw.get("unlocked_sub_slots", 2)), 0, 2)
	unit.main_inner_art_id = String(raw.get("main_inner_art", ""))
	unit.sub_inner_art_ids = ["", ""]
	var raw_subs: Variant = raw.get("sub_inner_arts", [])
	if raw_subs is Array:
		var sub_arr: Array = raw_subs as Array
		for i: int in range(mini(2, sub_arr.size())):
			unit.sub_inner_art_ids[i] = String(sub_arr[i])

	# 解析初始装备与预留手绘立绘路径
	unit.equipped_items = {"weapon": "", "armor": "", "accessory": ""}
	var raw_eq: Variant = raw.get("equipped_items", {})
	if raw_eq is Dictionary:
		var eq_dict: Dictionary = raw_eq as Dictionary
		for slot_k: String in ["weapon", "armor", "accessory"]:
			unit.equipped_items[slot_k] = String(eq_dict.get(slot_k, ""))
	unit.portrait_path = String(raw.get("portrait_path", ""))
	unit.sprite_prefix = String(raw.get("sprite_prefix", ""))
	unit.model_path = String(raw.get("model_path", ""))

	unit.coord = Vector2i(int(raw.get("spawn_q", 0)), int(raw.get("spawn_r", 0)))
	unit.facing = posmod(int(raw.get("facing", 0)), 6)
	unit.primary_color = Color.html(String(raw.get("primary_color", "#347ab0")))
	unit.accent_color = Color.html(String(raw.get("accent_color", "#e8ca6d")))
	return unit


static func load_units_from_json(file_path: String) -> Array[UnitData]:
	var result: Array[UnitData] = []
	if not FileAccess.file_exists(file_path):
		push_error("UnitData: 角色数据文件不存在: %s" % file_path)
		return result

	var file: FileAccess = FileAccess.open(file_path, FileAccess.READ)
	if file == null:
		push_error("UnitData: 无法打开角色数据文件: %s" % file_path)
		return result

	var text: String = file.get_as_text()
	file.close()

	var json: JSON = JSON.new()
	var err: Error = json.parse(text)
	if err != OK or not (json.data is Dictionary):
		push_error("UnitData: 解析角色 JSON 失败 (%s): %s" % [file_path, json.get_error_message()])
		return result

	var root: Dictionary = json.data as Dictionary
	var raw_units: Variant = root.get("units", [])
	if raw_units is Array:
		var arr: Array = raw_units as Array
		for item: Variant in arr:
			if item is Dictionary:
				result.append(UnitData.from_dict(item as Dictionary))
	return result


func get_equipped_item_id(slot_type: String) -> String:
	return String(equipped_items.get(slot_type, ""))


func set_equipped_item_id(slot_type: String, item_id: String) -> void:
	equipped_items[slot_type] = item_id


## 兼容旧接口：仅传内功表时保留当前已装备项（若未传 items_registry）。
func recalculate_inner_arts(inner_arts_registry: Dictionary, is_initial_setup: bool = false) -> void:
	recalculate_stats(inner_arts_registry, {}, is_initial_setup)


## 统一重算「1 主 + 2 辅内功」与「兵刃 / 护甲 / 饰品装备」的综合属性加成。
func recalculate_stats(
	inner_arts_registry: Dictionary,
	items_registry: Dictionary = {},
	is_initial_setup: bool = false
) -> void:
	var old_max_hp: int = max_hp
	var old_max_guard: int = max_guard
	var old_move_range: int = move_range

	var main_art: InnerArtData = inner_arts_registry.get(main_inner_art_id, null) as InnerArtData
	var sub_arts: Array[InnerArtData] = []
	for i: int in range(mini(unlocked_sub_slots, sub_inner_art_ids.size())):
		var s_id: String = sub_inner_art_ids[i]
		if not s_id.is_empty() and inner_arts_registry.has(s_id):
			sub_arts.append(inner_arts_registry[s_id] as InnerArtData)

	var gear_list: Array[ItemData] = []
	if not items_registry.is_empty():
		for slot_k: String in ["weapon", "armor", "accessory"]:
			var eq_id: String = get_equipped_item_id(slot_k)
			if not eq_id.is_empty() and items_registry.has(eq_id):
				gear_list.append(items_registry[eq_id] as ItemData)

	active_modifiers = InnerArtModifiers.compute(main_art, sub_arts, gear_list)

	max_hp = maxi(10, base_max_hp + active_modifiers.max_hp_bonus)
	max_guard = maxi(10, base_max_guard + active_modifiers.max_guard_bonus)
	atk = maxi(1, base_atk + active_modifiers.atk_bonus)
	def = maxi(0, base_def + active_modifiers.def_bonus)
	speed = maxi(10, base_speed + active_modifiers.speed_bonus)
	move_range = maxi(1, base_move_range + active_modifiers.move_range_bonus)
	max_jump_up = maxi(0, base_max_jump_up + active_modifiers.max_jump_up_bonus)
	max_jump_down = maxi(base_max_jump_down, max_jump_up)
	can_vault_obstacles = base_can_vault_obstacles or active_modifiers.grant_vault_obstacles
	max_vault_height = maxi(base_max_vault_height, active_modifiers.min_vault_height)

	if is_initial_setup:
		hp = max_hp
		guard = max_guard
		remaining_move = move_range
	else:
		var hp_delta: int = max_hp - old_max_hp
		hp = clampi(hp + maxi(0, hp_delta), 1 if is_alive else 0, max_hp)
		var guard_delta: int = max_guard - old_max_guard
		guard = clampi(guard + maxi(0, guard_delta), 0, max_guard)
		var move_delta: int = move_range - old_move_range
		remaining_move = clampi(remaining_move + move_delta, 0, move_range)


## 装配内功至主位或辅位；若目标内功已在当前角色的其他槽位，自动执行两槽互换，操作零阻力。
func equip_inner_art(
	is_main_slot: bool,
	sub_index: int,
	art_id: String,
	inner_arts_registry: Dictionary,
	items_registry: Dictionary = {}
) -> void:
	if is_main_slot:
		var prev_main: String = main_inner_art_id
		if not art_id.is_empty():
			for i: int in range(sub_inner_art_ids.size()):
				if sub_inner_art_ids[i] == art_id:
					sub_inner_art_ids[i] = prev_main
					break
		main_inner_art_id = art_id
	else:
		if sub_index < 0 or sub_index >= unlocked_sub_slots:
			return
		var prev_sub: String = sub_inner_art_ids[sub_index]
		if not art_id.is_empty():
			if main_inner_art_id == art_id:
				main_inner_art_id = prev_sub
			else:
				for i: int in range(sub_inner_art_ids.size()):
					if i != sub_index and sub_inner_art_ids[i] == art_id:
						sub_inner_art_ids[i] = prev_sub
						break
		sub_inner_art_ids[sub_index] = art_id

	recalculate_stats(inner_arts_registry, items_registry, false)


## 一键互换主位与指定辅位，方便直观对比主/辅效果差异。
func swap_main_with_sub(
	sub_index: int,
	inner_arts_registry: Dictionary,
	items_registry: Dictionary = {}
) -> void:
	if sub_index < 0 or sub_index >= unlocked_sub_slots:
		return
	var tmp: String = main_inner_art_id
	main_inner_art_id = sub_inner_art_ids[sub_index]
	sub_inner_art_ids[sub_index] = tmp
	recalculate_stats(inner_arts_registry, items_registry, false)


func is_player() -> bool:
	return faction == FACTION_PLAYER


func get_faction_label() -> String:
	return "我方" if is_player() else "敌方"


func get_facing_name() -> String:
	return HexMath.DIRECTION_NAMES[posmod(facing, 6)]


func is_stunned() -> bool:
	return stun_turns > 0
