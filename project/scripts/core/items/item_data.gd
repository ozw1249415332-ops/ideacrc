class_name ItemData
extends RefCounted

## 装备物品静态配置模型（纯逻辑层），由 data/items/*.json 驱动加载。

const SLOT_WEAPON: String = "weapon"
const SLOT_ARMOR: String = "armor"
const SLOT_ACCESSORY: String = "accessory"

var id: String = ""
var display_name: String = ""
var slot_type: String = SLOT_WEAPON
var rarity: String = "common"
var icon_path: String = ""
var description: String = ""
var accent_color: Color = Color(0.7, 0.7, 0.7)

var max_hp_bonus: int = 0
var max_guard_bonus: int = 0
var atk_bonus: int = 0
var def_bonus: int = 0
var speed_bonus: int = 0
var move_range_bonus: int = 0
var max_jump_up_bonus: int = 0
var grant_vault_obstacles: bool = false
var min_vault_height: int = 0
var guard_damage_bonus: int = 0
var collision_damage_bonus: int = 0
var object_damage_multiplier: float = 0.0


static func from_dict(item_id: String, raw: Dictionary) -> ItemData:
	var item: ItemData = ItemData.new()
	item.id = item_id
	item.display_name = String(raw.get("display_name", item_id))
	item.slot_type = String(raw.get("slot_type", SLOT_WEAPON))
	item.rarity = String(raw.get("rarity", "common"))
	item.icon_path = String(raw.get("icon_path", ""))
	item.description = String(raw.get("description", ""))
	item.accent_color = Color.html(String(raw.get("accent_color", "#b0b8c0")))

	item.max_hp_bonus = int(raw.get("max_hp_bonus", 0))
	item.max_guard_bonus = int(raw.get("max_guard_bonus", 0))
	item.atk_bonus = int(raw.get("atk_bonus", 0))
	item.def_bonus = int(raw.get("def_bonus", 0))
	item.speed_bonus = int(raw.get("speed_bonus", 0))
	item.move_range_bonus = int(raw.get("move_range_bonus", 0))
	item.max_jump_up_bonus = int(raw.get("max_jump_up_bonus", 0))
	item.grant_vault_obstacles = bool(raw.get("grant_vault_obstacles", false))
	item.min_vault_height = int(raw.get("min_vault_height", 0))
	item.guard_damage_bonus = int(raw.get("guard_damage_bonus", 0))
	item.collision_damage_bonus = int(raw.get("collision_damage_bonus", 0))
	item.object_damage_multiplier = float(raw.get("object_damage_multiplier", 0.0))
	return item


static func load_equipment_file(file_path: String) -> Dictionary:
	var output: Dictionary = {"items": {}, "initial_backpack": []}
	if not FileAccess.file_exists(file_path):
		push_error("ItemData: 装备数据文件不存在: %s" % file_path)
		return output

	var file: FileAccess = FileAccess.open(file_path, FileAccess.READ)
	if file == null:
		push_error("ItemData: 打开装备文件失败: %s" % file_path)
		return output

	var text: String = file.get_as_text()
	file.close()

	var json: JSON = JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		push_error("ItemData: JSON 解析失败 (%s): %s" % [file_path, json.get_error_message()])
		return output

	var root: Dictionary = json.data as Dictionary
	var items_map: Dictionary = {}
	var raw_items: Variant = root.get("items", {})
	if raw_items is Dictionary:
		var idict: Dictionary = raw_items as Dictionary
		for key: Variant in idict.keys():
			var item_id: String = String(key)
			if idict[key] is Dictionary:
				items_map[item_id] = ItemData.from_dict(item_id, idict[key] as Dictionary)
	output["items"] = items_map

	var backpack_ids: Array[String] = []
	var raw_bp: Variant = root.get("initial_party_backpack", [])
	if raw_bp is Array:
		var bp_arr: Array = raw_bp as Array
		for entry: Variant in bp_arr:
			backpack_ids.append(String(entry))
	output["initial_backpack"] = backpack_ids
	return output


func get_slot_label() -> String:
	if slot_type == SLOT_WEAPON:
		return "兵刃"
	if slot_type == SLOT_ARMOR:
		return "护甲"
	return "饰品"


func get_rarity_label() -> String:
	if rarity == "epic":
		return "绝品"
	if rarity == "rare":
		return "良品"
	return "凡品"


func get_rarity_color() -> Color:
	if rarity == "epic":
		return Color.html("#e8b84b")
	if rarity == "rare":
		return Color.html("#64c2e8")
	return Color.html("#a4b0b8")


func get_stats_summary() -> String:
	var parts: PackedStringArray = PackedStringArray()
	if atk_bonus != 0:
		parts.append("攻击 %+d" % atk_bonus)
	if def_bonus != 0:
		parts.append("防御 %+d" % def_bonus)
	if max_hp_bonus != 0:
		parts.append("气血 %+d" % max_hp_bonus)
	if max_guard_bonus != 0:
		parts.append("护体 %+d" % max_guard_bonus)
	if speed_bonus != 0:
		parts.append("速度 %+d" % speed_bonus)
	if move_range_bonus != 0:
		parts.append("移动力 %+d" % move_range_bonus)
	if max_jump_up_bonus != 0:
		parts.append("攀爬 %+d" % max_jump_up_bonus)
	if grant_vault_obstacles:
		parts.append("解锁轻功越障(H%d)" % min_vault_height)
	if guard_damage_bonus != 0:
		parts.append("破体 %+d" % guard_damage_bonus)
	if collision_damage_bonus != 0:
		parts.append("碰撞伤 %+d" % collision_damage_bonus)
	if object_damage_multiplier > 0.0:
		parts.append("拆景伤 +%d%%" % int(roundf(object_damage_multiplier * 100.0)))
	return "  |  ".join(parts) if not parts.is_empty() else "无属性加成"
