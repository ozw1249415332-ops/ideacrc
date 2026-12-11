class_name InnerArtModifiers
extends RefCounted

## 角色当前「1 主 + 2 辅」内功汇总后的实时属性与专属机制修正（纯逻辑层）。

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

# 主位专属能力字段
var post_attack_move_refund: int = 0
var turn_start_hp_regen: int = 0
var turn_start_guard_regen: int = 0
var front_damage_reduction: float = 0.0
var flank_back_damage_bonus: float = 0.0
var extra_break_ct_delay: float = 0.0
var extra_displacement_distance: int = 0
var basic_attack_knockback: int = 0

var main_exclusive_name: String = ""
var main_exclusive_desc: String = ""


static func compute(
	main_art: InnerArtData,
	sub_arts: Array[InnerArtData],
	equipped_items: Array[ItemData] = []
) -> InnerArtModifiers:
	var mods: InnerArtModifiers = InnerArtModifiers.new()
	if main_art != null:
		mods._accumulate(main_art.main_effects, true)
		mods.main_exclusive_name = main_art.get_exclusive_name()
		mods.main_exclusive_desc = main_art.get_exclusive_description()

	for sub_art: InnerArtData in sub_arts:
		if sub_art != null:
			mods._accumulate(sub_art.sub_effects, false)

	for item: ItemData in equipped_items:
		if item != null:
			mods._accumulate_item(item)

	return mods


func _accumulate_item(item: ItemData) -> void:
	max_hp_bonus += item.max_hp_bonus
	max_guard_bonus += item.max_guard_bonus
	atk_bonus += item.atk_bonus
	def_bonus += item.def_bonus
	speed_bonus += item.speed_bonus
	move_range_bonus += item.move_range_bonus
	max_jump_up_bonus += item.max_jump_up_bonus
	if item.grant_vault_obstacles:
		grant_vault_obstacles = true
	min_vault_height = maxi(min_vault_height, item.min_vault_height)
	guard_damage_bonus += item.guard_damage_bonus
	collision_damage_bonus += item.collision_damage_bonus
	object_damage_multiplier += item.object_damage_multiplier


func _accumulate(eff: Dictionary, is_main: bool) -> void:
	max_hp_bonus += int(eff.get("max_hp_bonus", 0))
	max_guard_bonus += int(eff.get("max_guard_bonus", 0))
	atk_bonus += int(eff.get("atk_bonus", 0))
	def_bonus += int(eff.get("def_bonus", 0))
	speed_bonus += int(eff.get("speed_bonus", 0))
	move_range_bonus += int(eff.get("move_range_bonus", 0))
	max_jump_up_bonus += int(eff.get("max_jump_up_bonus", 0))

	if bool(eff.get("grant_vault_obstacles", false)):
		grant_vault_obstacles = true
	min_vault_height = maxi(min_vault_height, int(eff.get("min_vault_height", 0)))

	guard_damage_bonus += int(eff.get("guard_damage_bonus", 0))
	collision_damage_bonus += int(eff.get("collision_damage_bonus", 0))
	object_damage_multiplier += float(eff.get("object_damage_multiplier", 0.0))

	if is_main:
		post_attack_move_refund += int(eff.get("post_attack_move_refund", 0))
		turn_start_hp_regen += int(eff.get("turn_start_hp_regen", 0))
		turn_start_guard_regen += int(eff.get("turn_start_guard_regen", 0))
		front_damage_reduction += float(eff.get("front_damage_reduction", 0.0))
		flank_back_damage_bonus += float(eff.get("flank_back_damage_bonus", 0.0))
		extra_break_ct_delay += float(eff.get("extra_break_ct_delay", 0.0))
		extra_displacement_distance += int(eff.get("extra_displacement_distance", 0))
		basic_attack_knockback = maxi(basic_attack_knockback, int(eff.get("basic_attack_knockback", 0)))
