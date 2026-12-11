class_name CombatRules
extends RefCounted

## 战斗与移动规则数值模型（纯逻辑层），由 data/combat/combat_rules.json 驱动加载。

var climb_costs: Dictionary = {1: 1, 2: 2, 3: 3}
var vault_costs_by_height_diff: Dictionary = {0: 2, 1: 2, 2: 2, 3: 3}
var high_wall_vault_threshold: int = 3

var facing_rules: Dictionary = {}

var guard_break_bonus_multiplier: float = 1.25
var guard_break_ct_delay: float = 28.0
var reset_guard_after_break: bool = true

var high_ground_bonus_per_level: float = 0.12
var max_high_ground_bonus: float = 0.36
var low_ground_penalty_per_level: float = 0.10
var max_low_ground_penalty: float = 0.25

var defense_mitigation_factor: float = 0.45
var min_damage: int = 4

# Step 4 位移与地形互动数值
var wall_collision_damage: int = 24
var wall_collision_guard_damage: int = 35
var wall_collision_stun_turns: int = 1
var unit_collision_damage: int = 18
var unit_collision_guard_damage: int = 25
var unit_collision_stun_turns: int = 1
var steep_ledge_collision_height: int = 2
var fall_min_height_diff: int = 2
var fall_damage_per_level: int = 16
var cliff_base_fall_damage: int = 45
var cliff_height_bonus_per_level: int = 8
var cliff_survive_stun_turns: int = 1


static func load_from_json(file_path: String) -> CombatRules:
	var rules: CombatRules = CombatRules.new()
	rules._set_default_facing_rules()

	if not FileAccess.file_exists(file_path):
		push_error("CombatRules: 规则文件不存在: %s" % file_path)
		return rules

	var file: FileAccess = FileAccess.open(file_path, FileAccess.READ)
	if file == null:
		push_error("CombatRules: 打开文件失败: %s" % file_path)
		return rules

	var text: String = file.get_as_text()
	file.close()

	var json: JSON = JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		push_error("CombatRules: JSON 解析失败 (%s): %s" % [file_path, json.get_error_message()])
		return rules

	var root: Dictionary = json.data as Dictionary

	var move_raw: Variant = root.get("movement", {})
	if move_raw is Dictionary:
		var m_dict: Dictionary = move_raw as Dictionary
		rules.climb_costs = _parse_int_map(m_dict.get("climb_costs", {}), rules.climb_costs)
		rules.vault_costs_by_height_diff = _parse_int_map(m_dict.get("vault_costs_by_height_diff", {}), rules.vault_costs_by_height_diff)
		rules.high_wall_vault_threshold = int(m_dict.get("high_wall_vault_threshold", 3))

	var facing_raw: Variant = root.get("facing", {})
	if facing_raw is Dictionary:
		var f_dict: Dictionary = facing_raw as Dictionary
		for key: Variant in f_dict.keys():
			var k_str: String = String(key)
			if f_dict[key] is Dictionary:
				var entry: Dictionary = f_dict[key] as Dictionary
				rules.facing_rules[k_str] = {
					"display_name": String(entry.get("display_name", k_str)),
					"damage_multiplier": float(entry.get("damage_multiplier", 1.0)),
					"guard_damage": int(entry.get("guard_damage", 20)),
					"color": Color.html(String(entry.get("color", "#ffffff"))),
				}

	var break_raw: Variant = root.get("guard_break", {})
	if break_raw is Dictionary:
		var b_dict: Dictionary = break_raw as Dictionary
		rules.guard_break_bonus_multiplier = float(b_dict.get("bonus_damage_multiplier", 1.25))
		rules.guard_break_ct_delay = float(b_dict.get("ct_delay", 28.0))
		rules.reset_guard_after_break = bool(b_dict.get("reset_guard_after_break", true))

	var elev_raw: Variant = root.get("elevation", {})
	if elev_raw is Dictionary:
		var e_dict: Dictionary = elev_raw as Dictionary
		rules.high_ground_bonus_per_level = float(e_dict.get("high_ground_bonus_per_level", 0.12))
		rules.max_high_ground_bonus = float(e_dict.get("max_high_ground_bonus", 0.36))
		rules.low_ground_penalty_per_level = float(e_dict.get("low_ground_penalty_per_level", 0.10))
		rules.max_low_ground_penalty = float(e_dict.get("max_low_ground_penalty", 0.25))

	var dmg_raw: Variant = root.get("damage", {})
	if dmg_raw is Dictionary:
		var d_dict: Dictionary = dmg_raw as Dictionary
		rules.defense_mitigation_factor = float(d_dict.get("defense_mitigation_factor", 0.45))
		rules.min_damage = maxi(1, int(d_dict.get("min_damage", 4)))

	var disp_raw: Variant = root.get("displacement", {})
	if disp_raw is Dictionary:
		var dp: Dictionary = disp_raw as Dictionary
		rules.wall_collision_damage = int(dp.get("wall_collision_damage", 24))
		rules.wall_collision_guard_damage = int(dp.get("wall_collision_guard_damage", 35))
		rules.wall_collision_stun_turns = int(dp.get("wall_collision_stun_turns", 1))
		rules.unit_collision_damage = int(dp.get("unit_collision_damage", 18))
		rules.unit_collision_guard_damage = int(dp.get("unit_collision_guard_damage", 25))
		rules.unit_collision_stun_turns = int(dp.get("unit_collision_stun_turns", 1))
		rules.steep_ledge_collision_height = maxi(1, int(dp.get("steep_ledge_collision_height", 2)))
		rules.fall_min_height_diff = maxi(1, int(dp.get("fall_min_height_diff", 2)))
		rules.fall_damage_per_level = int(dp.get("fall_damage_per_level", 16))
		rules.cliff_base_fall_damage = int(dp.get("cliff_base_fall_damage", 45))
		rules.cliff_height_bonus_per_level = int(dp.get("cliff_height_bonus_per_level", 8))
		rules.cliff_survive_stun_turns = int(dp.get("cliff_survive_stun_turns", 1))

	return rules


func get_climb_cost(height_diff: int, base_tile_cost: int) -> int:
	if height_diff <= 1:
		return maxi(1, base_tile_cost)
	if climb_costs.has(height_diff):
		return maxi(base_tile_cost, int(climb_costs[height_diff]))
	return maxi(base_tile_cost, height_diff)


func get_vault_cost(over_height_diff: int, unit_default_cost: int) -> int:
	var clamped_diff: int = maxi(0, over_height_diff)
	if vault_costs_by_height_diff.has(clamped_diff):
		return maxi(unit_default_cost, int(vault_costs_by_height_diff[clamped_diff]))
	if clamped_diff >= high_wall_vault_threshold:
		return maxi(unit_default_cost, 3)
	return maxi(1, unit_default_cost)


func get_facing_rule(aspect_key: String) -> Dictionary:
	if facing_rules.has(aspect_key):
		return facing_rules[aspect_key] as Dictionary
	return {
		"display_name": "正面招架",
		"damage_multiplier": 1.0,
		"guard_damage": 20,
		"color": Color.WHITE,
	}


func get_elevation_multiplier(height_diff: int) -> float:
	if height_diff > 0:
		var bonus: float = minf(max_high_ground_bonus, float(height_diff) * high_ground_bonus_per_level)
		return 1.0 + bonus
	if height_diff < 0:
		var penalty: float = minf(max_low_ground_penalty, float(-height_diff) * low_ground_penalty_per_level)
		return maxf(0.5, 1.0 - penalty)
	return 1.0


func _set_default_facing_rules() -> void:
	facing_rules = {
		"front": {"display_name": "正面招架", "damage_multiplier": 0.78, "guard_damage": 18, "color": Color.html("#c8d4e0")},
		"flank": {"display_name": "侧击破防", "damage_multiplier": 1.22, "guard_damage": 48, "color": Color.html("#f4b942")},
		"back": {"display_name": "背击要害", "damage_multiplier": 1.55, "guard_damage": 82, "color": Color.html("#ff5247")},
	}


static func _parse_int_map(raw: Variant, fallback: Dictionary) -> Dictionary:
	if not (raw is Dictionary):
		return fallback.duplicate()
	var parsed: Dictionary = {}
	var raw_dict: Dictionary = raw as Dictionary
	for key: Variant in raw_dict.keys():
		parsed[int(String(key))] = int(raw_dict[key])
	return parsed if not parsed.is_empty() else fallback.duplicate()
