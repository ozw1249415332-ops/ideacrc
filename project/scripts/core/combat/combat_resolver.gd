class_name CombatResolver
extends RefCounted

## 战斗结算、朝向破防、击退/拉拽地形互动与可破坏场景物件核心逻辑类（纯逻辑层，无场景节点依赖）。

const ASPECT_FRONT: String = "front"
const ASPECT_FLANK: String = "flank"
const ASPECT_BACK: String = "back"


static func evaluate_hit_aspect(attacker_coord: Vector2i, defender_coord: Vector2i, defender_facing: int) -> String:
	var dir_from_defender_to_attacker: int = HexMath.get_direction_index(defender_coord, attacker_coord)
	var angular_steps: int = absi(posmod(dir_from_defender_to_attacker - defender_facing + 3, 6) - 3)
	if angular_steps <= 1:
		return ASPECT_FRONT
	if angular_steps == 2:
		return ASPECT_FLANK
	return ASPECT_BACK


static func get_attackable_coords(
	map_data: HexMapData,
	attacker: UnitData,
	skill: SkillData
) -> Array[Vector2i]:
	var coords: Array[Vector2i] = []
	if map_data == null or attacker == null or skill == null:
		return coords

	var attacker_tile: HexTileData = map_data.get_tile(attacker.coord)
	if attacker_tile == null:
		return coords

	for tile: HexTileData in map_data.get_all_tiles():
		var dist: int = HexMath.distance(attacker.coord, tile.coord)
		if dist < skill.min_range or dist > skill.max_range:
			continue
		if absi(tile.height - attacker_tile.height) > skill.max_height_diff:
			continue
		if skill.requires_los and not has_line_of_sight(map_data, attacker.coord, tile.coord):
			continue
		coords.append(tile.coord)

	return coords


static func get_attackable_targets(
	map_data: HexMapData,
	attacker: UnitData,
	skill: SkillData,
	all_units: Array[UnitData]
) -> Array[UnitData]:
	var targets: Array[UnitData] = []
	if map_data == null or attacker == null or skill == null:
		return targets

	var attacker_tile: HexTileData = map_data.get_tile(attacker.coord)
	if attacker_tile == null:
		return targets

	for unit: UnitData in all_units:
		if not unit.is_alive or unit.faction == attacker.faction:
			continue
		var target_tile: HexTileData = map_data.get_tile(unit.coord)
		if target_tile == null:
			continue
		var dist: int = HexMath.distance(attacker.coord, unit.coord)
		if dist < skill.min_range or dist > skill.max_range:
			continue
		if absi(target_tile.height - attacker_tile.height) > skill.max_height_diff:
			continue
		if skill.requires_los and not has_line_of_sight(map_data, attacker.coord, unit.coord):
			continue
		targets.append(unit)

	return targets


## 获取当前招式射程内可直接破坏的场景物件（大树/火油坛/木架）或石墙坐标。
static func get_destructible_coords(
	map_data: HexMapData,
	attacker: UnitData,
	skill: SkillData,
	all_units: Array[UnitData]
) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if map_data == null or attacker == null or skill == null:
		return result

	var enemy_coords: Dictionary = {}
	for u: UnitData in all_units:
		if u.is_alive and u.faction != attacker.faction:
			enemy_coords[u.coord] = true

	var attacker_tile: HexTileData = map_data.get_tile(attacker.coord)
	if attacker_tile == null:
		return result

	for tile: HexTileData in map_data.get_all_tiles():
		if enemy_coords.has(tile.coord):
			continue
		if not map_data.is_tile_destructible_at(tile.coord):
			continue
		var dist: int = HexMath.distance(attacker.coord, tile.coord)
		if dist < skill.min_range or dist > skill.max_range:
			continue
		# 对石墙放宽 1 级高度差校验，方便站在平地直接劈碎 H3 石墙！
		var allowed_h_diff: int = skill.max_height_diff + (1 if tile.is_destructible() else 0)
		if absi(tile.height - attacker_tile.height) > allowed_h_diff:
			continue
		if skill.requires_los and not has_line_of_sight(map_data, attacker.coord, tile.coord):
			continue
		result.append(tile.coord)

	return result


static func has_line_of_sight(map_data: HexMapData, from_coord: Vector2i, to_coord: Vector2i) -> bool:
	var dist: int = HexMath.distance(from_coord, to_coord)
	if dist <= 1:
		return true

	var from_tile: HexTileData = map_data.get_tile(from_coord)
	var to_tile: HexTileData = map_data.get_tile(to_coord)
	if from_tile == null or to_tile == null:
		return false

	var start_pos: Vector3 = from_tile.get_world_center() + Vector3(0.0, 0.9, 0.0)
	var end_pos: Vector3 = to_tile.get_world_center() + Vector3(0.0, 0.9, 0.0)
	var samples: int = dist * 3

	for i: int in range(1, samples):
		var t: float = float(i) / float(samples)
		var sample_pos: Vector3 = start_pos.lerp(end_pos, t)
		var sample_coord: Vector2i = HexMath.world_to_axial(sample_pos)
		if sample_coord == from_coord or sample_coord == to_coord:
			continue
		if map_data.blocks_los_at(sample_coord):
			var mid_tile: HexTileData = map_data.get_tile(sample_coord)
			var top_y: float = mid_tile.get_surface_y() if mid_tile != null else 0.0
			var prop: MapPropData = map_data.get_prop_at(sample_coord)
			if prop != null:
				top_y += 1.6
			if top_y >= sample_pos.y - 0.15:
				return false

	return true


## 模拟击退或拉拽的逐格地形互动结果（支持撞墙崩塌、撞碎油坛爆炸、撞树眩晕、撞人、高台坠落与坠崖）。
static func simulate_displacement(
	map_data: HexMapData,
	attacker: UnitData,
	defender: UnitData,
	skill: SkillData,
	all_units: Array[UnitData],
	rules: CombatRules
) -> DisplacementResult:
	var disp: DisplacementResult = DisplacementResult.new()
	disp.start_coord = defender.coord
	disp.final_coord = defender.coord

	if map_data == null or attacker == null or defender == null or skill == null or rules == null:
		return disp

	var atk_mods: InnerArtModifiers = attacker.active_modifiers if attacker.active_modifiers != null else InnerArtModifiers.new()
	var move_distance: int = 0
	var step_dir: int = 0
	if skill.knockback_distance > 0:
		disp.triggered = true
		disp.kind = DisplacementResult.KIND_KNOCKBACK
		move_distance = skill.knockback_distance + atk_mods.extra_displacement_distance
		step_dir = HexMath.get_direction_index(attacker.coord, defender.coord)
	elif skill.pull_distance > 0:
		disp.triggered = true
		disp.kind = DisplacementResult.KIND_PULL
		move_distance = skill.pull_distance + atk_mods.extra_displacement_distance
		step_dir = HexMath.get_direction_index(defender.coord, attacker.coord)
	elif atk_mods.basic_attack_knockback > 0:
		# 主位内功专属（如霸山震岳劲·撼山巨力）：普通招式也附带击退！
		disp.triggered = true
		disp.kind = DisplacementResult.KIND_KNOCKBACK
		move_distance = atk_mods.basic_attack_knockback
		step_dir = HexMath.get_direction_index(attacker.coord, defender.coord)
	else:
		return disp

	var wall_col_dmg: int = rules.wall_collision_damage + atk_mods.collision_damage_bonus
	var unit_col_dmg: int = rules.unit_collision_damage + atk_mods.collision_damage_bonus

	disp.direction_index = step_dir

	var occupied: Dictionary = {}
	for u: UnitData in all_units:
		if u.is_alive and u.id != defender.id:
			occupied[u.coord] = u

	var current_coord: Vector2i = defender.coord
	var current_tile: HexTileData = map_data.get_tile(current_coord)
	if current_tile == null:
		return disp

	for _step: int in range(move_distance):
		var next_coord: Vector2i = HexMath.get_neighbor(current_coord, step_dir)
		var next_tile: HexTileData = map_data.get_tile(next_coord)
		if next_tile == null:
			break

		# 1. 撞击其他存活单位
		if occupied.has(next_coord):
			var occ_unit: UnitData = occupied[next_coord] as UnitData
			if disp.kind == DisplacementResult.KIND_PULL and occ_unit.id == attacker.id:
				break
			disp.hit_unit = occ_unit
			disp.collision_damage += unit_col_dmg
			disp.collision_guard_damage += rules.unit_collision_guard_damage
			disp.secondary_unit_damage = unit_col_dmg
			disp.secondary_unit_lethal = (occ_unit.hp - disp.secondary_unit_damage) <= 0
			disp.applied_stun_turns = maxi(disp.applied_stun_turns, rules.unit_collision_stun_turns)
			disp.summary_tags.append("撞击%s（双方-%d · 眩晕）" % [occ_unit.display_name, unit_col_dmg])
			break

		# 2. 撞击场景可破坏物件（大树 / 烈火油坛 / 演武木架）
		var next_prop: MapPropData = map_data.get_prop_at(next_coord)
		if next_prop != null and next_prop.blocks_knockback():
			disp.hit_prop = next_prop
			disp.wall_coord = next_coord
			disp.collision_damage += wall_col_dmg
			disp.collision_guard_damage += rules.wall_collision_guard_damage
			disp.applied_stun_turns = maxi(disp.applied_stun_turns, rules.wall_collision_stun_turns)
			if next_prop.hp - wall_col_dmg <= 0:
				disp.prop_broken = true
				disp.prop_impact_effects = _compute_prop_destroy_effects(map_data, next_prop, step_dir, all_units, defender, current_coord)
				for eff: Dictionary in disp.prop_impact_effects:
					var eff_u: UnitData = eff["unit"] as UnitData
					if eff_u.id == defender.id:
						disp.collision_damage += int(eff["damage"])
						disp.applied_stun_turns = maxi(disp.applied_stun_turns, int(eff["stun_turns"]))
				disp.summary_tags.append("撞碎%s！（触发%s）" % [next_prop.get_display_name(), _get_prop_effect_title(next_prop)])
			else:
				disp.summary_tags.append("撞击%s（-%d · 眩晕）" % [next_prop.get_display_name(), wall_col_dmg])
			break

		# 3. 撞墙或撞上陡峭高台壁（仅当阻挡墙高于当前位置，或高台落差 >= steep_ledge_collision_height 时撞停）
		var wall_face: bool = next_tile.blocks_knockback() and (next_tile.height > current_tile.height)
		var climb_block: bool = next_tile.can_climb_on() and (next_tile.height - current_tile.height) >= rules.steep_ledge_collision_height
		if wall_face or climb_block:
			disp.hit_wall = true
			disp.hit_steep_ledge = climb_block and not wall_face
			disp.wall_coord = next_coord
			disp.collision_damage += wall_col_dmg
			disp.collision_guard_damage += rules.wall_collision_guard_damage
			disp.applied_stun_turns = maxi(disp.applied_stun_turns, rules.wall_collision_stun_turns)
			if next_tile.is_destructible() and (next_tile.hp - wall_col_dmg <= 0):
				disp.wall_broken = true
				disp.summary_tags.append("撞碎石墙！（-%d · 眩晕 · 墙体崩塌）" % wall_col_dmg)
			else:
				var wall_label: String = "高台石壁" if disp.hit_steep_ledge else "石墙"
				disp.summary_tags.append("撞击%s（-%d · 眩晕%d回合）" % [wall_label, wall_col_dmg, rules.wall_collision_stun_turns])
			break

		# 4. 跌落悬崖
		if next_tile.is_fall_hazard():
			disp.hit_cliff = true
			disp.cliff_coord = next_coord
			disp.path_coords.append(next_coord)
			var drop_to_cliff: int = maxi(0, current_tile.height - next_tile.height)
			var cliff_dmg: int = rules.cliff_base_fall_damage + drop_to_cliff * rules.cliff_height_bonus_per_level
			disp.fall_height_diff += drop_to_cliff
			disp.fall_damage += cliff_dmg
			disp.applied_stun_turns = maxi(disp.applied_stun_turns, rules.cliff_survive_stun_turns)
			disp.final_coord = current_coord
			disp.summary_tags.append("击落悬崖（-%d · 眩晕）" % cliff_dmg)
			break

		if not next_tile.can_climb_on():
			break

		# 5. 正常滑移至下一格，同时检测高台/墙头坠落伤害
		var drop_levels: int = current_tile.height - next_tile.height
		current_coord = next_coord
		current_tile = next_tile
		disp.path_coords.append(current_coord)
		disp.final_coord = current_coord

		if drop_levels >= rules.fall_min_height_diff:
			var step_fall_dmg: int = drop_levels * rules.fall_damage_per_level
			disp.fall_height_diff += drop_levels
			disp.fall_damage += step_fall_dmg
			disp.summary_tags.append("高台坠落 ΔH%d（-%d）" % [drop_levels, step_fall_dmg])

	if disp.path_coords.size() > 0 and disp.summary_tags.is_empty():
		var verb: String = "击退" if disp.kind == DisplacementResult.KIND_KNOCKBACK else "拉拽"
		disp.summary_tags.append("%s %d 格" % [verb, disp.path_coords.size()])

	return disp


static func preview_attack(
	map_data: HexMapData,
	attacker: UnitData,
	defender: UnitData,
	skill: SkillData,
	rules: CombatRules,
	all_units: Array[UnitData] = []
) -> AttackResult:
	var res: AttackResult = AttackResult.new()
	res.attacker_id = attacker.id
	res.defender_id = defender.id
	res.skill_name = skill.display_name

	var attacker_tile: HexTileData = map_data.get_tile(attacker.coord)
	var defender_tile: HexTileData = map_data.get_tile(defender.coord)
	var height_diff: int = (attacker_tile.height - defender_tile.height) if (attacker_tile != null and defender_tile != null) else 0
	res.height_diff = height_diff

	var atk_mods: InnerArtModifiers = attacker.active_modifiers if attacker.active_modifiers != null else InnerArtModifiers.new()
	var def_mods: InnerArtModifiers = defender.active_modifiers if defender.active_modifiers != null else InnerArtModifiers.new()

	res.aspect_key = evaluate_hit_aspect(attacker.coord, defender.coord, defender.facing)
	var facing_rule: Dictionary = rules.get_facing_rule(res.aspect_key)
	res.aspect_label = String(facing_rule["display_name"])
	res.aspect_color = facing_rule["color"] as Color
	var aspect_mult: float = float(facing_rule["damage_multiplier"])

	# 主位内功修正：独孤破锋诀强化侧/背击倍率；九阳护体功强化正面招架减伤
	if res.aspect_key == ASPECT_FLANK or res.aspect_key == ASPECT_BACK:
		aspect_mult += atk_mods.flank_back_damage_bonus
	elif res.aspect_key == ASPECT_FRONT and def_mods.front_damage_reduction > 0.0:
		aspect_mult *= maxf(0.4, 1.0 - def_mods.front_damage_reduction)

	res.elevation_multiplier = rules.get_elevation_multiplier(height_diff)
	if height_diff > 0:
		res.elevation_label = "高打低 +%d%%" % int(roundf((res.elevation_multiplier - 1.0) * 100.0))
	elif height_diff < 0:
		res.elevation_label = "低打高 -%d%%" % int(roundf((1.0 - res.elevation_multiplier) * 100.0))
	else:
		res.elevation_label = "平势"

	var raw_attack: float = float(attacker.atk) * skill.power_multiplier
	var mitigated: float = maxf(float(rules.min_damage), raw_attack - float(defender.def) * rules.defense_mitigation_factor)
	res.base_damage = maxi(rules.min_damage, int(roundf(mitigated)))

	var unit_list: Array[UnitData] = all_units if not all_units.is_empty() else [attacker, defender]
	res.displacement = simulate_displacement(map_data, attacker, defender, skill, unit_list, rules)

	var guard_dmg: int = int(facing_rule["guard_damage"]) + skill.guard_damage_bonus + atk_mods.guard_damage_bonus
	if height_diff > 0:
		guard_dmg += height_diff * 6
	if res.displacement != null:
		guard_dmg += res.displacement.collision_guard_damage

	res.guard_damage = maxi(0, guard_dmg)
	res.guard_before = defender.guard
	res.guard_after = maxi(0, defender.guard - res.guard_damage)
	res.triggers_guard_break = (defender.guard > 0) and (res.guard_after <= 0)

	var total_mult: float = aspect_mult * res.elevation_multiplier
	if res.triggers_guard_break:
		total_mult *= rules.guard_break_bonus_multiplier
		res.ct_delay_applied = rules.guard_break_ct_delay + atk_mods.extra_break_ct_delay
	else:
		res.ct_delay_applied = 0.0

	res.final_damage = maxi(rules.min_damage, int(roundf(mitigated * total_mult)))
	var extra_disp_dmg: int = res.displacement.get_extra_damage() if res.displacement != null else 0
	res.total_damage = res.final_damage + extra_disp_dmg
	res.is_lethal = (defender.hp - res.total_damage) <= 0
	return res


static func apply_attack(
	map_data: HexMapData,
	attacker: UnitData,
	defender: UnitData,
	result: AttackResult,
	rules: CombatRules
) -> void:
	attacker.facing = HexMath.get_direction_index(attacker.coord, defender.coord)
	defender.hp = maxi(0, defender.hp - result.total_damage)
	defender.guard = result.guard_after

	if result.triggers_guard_break:
		defender.ct_value = maxf(0.0, defender.ct_value - result.ct_delay_applied)
		if rules.reset_guard_after_break:
			defender.guard = defender.max_guard

	if result.displacement != null and result.displacement.triggered:
		var disp: DisplacementResult = result.displacement
		defender.coord = disp.final_coord
		if disp.applied_stun_turns > 0:
			defender.stun_turns = maxi(defender.stun_turns, disp.applied_stun_turns)

		# 撞击第三方单位
		if disp.hit_unit != null and disp.hit_unit.is_alive and disp.secondary_unit_damage > 0:
			disp.hit_unit.hp = maxi(0, disp.hit_unit.hp - disp.secondary_unit_damage)
			if disp.hit_unit.hp <= 0:
				disp.hit_unit.is_alive = false

		var atk_mods: InnerArtModifiers = attacker.active_modifiers if attacker.active_modifiers != null else InnerArtModifiers.new()
		var wall_col_dmg: int = rules.wall_collision_damage + atk_mods.collision_damage_bonus

		# 撞击石墙 -> 同步扣减墙体耐久，若耐久归零则墙体崩塌为瓦砾
		if disp.hit_wall and map_data != null:
			var wall_tile: HexTileData = map_data.get_tile(disp.wall_coord)
			if wall_tile != null and wall_tile.is_destructible():
				wall_tile.hp = maxi(0, wall_tile.hp - wall_col_dmg)
				if wall_tile.hp <= 0:
					var rubble_def: TerrainDefinition = map_data.get_terrain_def(wall_tile.terrain_def.destroyed_terrain_type)
					wall_tile.transform_to_destroyed(rubble_def)

		# 撞击场景物件 -> 同步扣减物件耐久，若碎裂则结算连带爆炸/倒木
		if disp.hit_prop != null and disp.hit_prop.is_intact:
			disp.hit_prop.hp = maxi(0, disp.hit_prop.hp - wall_col_dmg)
			if disp.hit_prop.hp <= 0:
				disp.hit_prop.is_intact = false
				for eff: Dictionary in disp.prop_impact_effects:
					var eff_u: UnitData = eff["unit"] as UnitData
					if eff_u.id == defender.id:
						continue # 已合并计入 defender 的 total_damage 与 stun
					if eff_u.is_alive:
						eff_u.hp = maxi(0, eff_u.hp - int(eff["damage"]))
						eff_u.guard = maxi(0, eff_u.guard - int(eff["guard_damage"]))
						eff_u.stun_turns = maxi(eff_u.stun_turns, int(eff["stun_turns"]))
						if eff_u.hp <= 0:
							eff_u.is_alive = false

	if defender.hp <= 0:
		defender.is_alive = false
		defender.stun_turns = 0


## 预测直接攻击场景物件（大树/火油坛/木架）或可破坏石墙的效果。
static func preview_object_attack(
	map_data: HexMapData,
	attacker: UnitData,
	target_coord: Vector2i,
	skill: SkillData,
	all_units: Array[UnitData],
	rules: CombatRules
) -> ObjectAttackResult:
	var res: ObjectAttackResult = ObjectAttackResult.new()
	res.target_coord = target_coord
	res.skill_name = skill.display_name
	res.strike_direction = HexMath.get_direction_index(attacker.coord, target_coord)
	var atk_mods: InnerArtModifiers = attacker.active_modifiers if attacker.active_modifiers != null else InnerArtModifiers.new()
	var obj_mult: float = 1.0 + atk_mods.object_damage_multiplier
	res.damage = maxi(rules.min_damage, int(roundf(float(attacker.atk) * skill.power_multiplier * obj_mult)))

	var prop: MapPropData = map_data.get_prop_at(target_coord)
	if prop != null:
		res.target_kind = ObjectAttackResult.TARGET_KIND_PROP
		res.target_name = prop.get_display_name()
		res.hp_before = prop.hp
		res.hp_after = maxi(0, prop.hp - res.damage)
		res.will_destroy = res.hp_after <= 0
		res.destroy_effect_kind = prop.prop_def.on_destroy_effect if prop.prop_def != null else ""

		if res.will_destroy and prop.prop_def != null:
			res.affected_units = _compute_prop_destroy_effects(map_data, prop, res.strike_direction, all_units, null, Vector2i.ZERO)
			res.effect_coords = _compute_prop_effect_coords(map_data, prop, res.strike_direction)
			if prop.prop_def.on_destroy_effect == PropDefinition.EFFECT_TOPPLE_CRUSH:
				res.destroy_summary = "倒木砸击前方格（-%d · 眩晕%d回合）" % [prop.prop_def.effect_damage, prop.prop_def.effect_stun_turns]
			elif prop.prop_def.on_destroy_effect == PropDefinition.EFFECT_EXPLODE_AOE:
				res.destroy_summary = "烈焰爆裂周围 1 格（-%d · 破体-%d）" % [prop.prop_def.effect_damage, prop.prop_def.effect_guard_damage]
			else:
				res.destroy_summary = "击碎障碍，打通道路"
		else:
			res.destroy_summary = "削减耐久（再补一击即可破坏）"
		return res

	var tile: HexTileData = map_data.get_tile(target_coord)
	if tile != null and tile.is_destructible():
		res.target_kind = ObjectAttackResult.TARGET_KIND_WALL
		res.target_name = "%s (H%d)" % [tile.get_display_name(), tile.height]
		res.hp_before = tile.hp
		res.hp_after = maxi(0, tile.hp - res.damage)
		res.will_destroy = res.hp_after <= 0
		res.destroy_effect_kind = "wall_collapse"
		res.effect_coords = [target_coord]

		if res.will_destroy:
			res.destroy_summary = "石墙崩塌化为碎石平地，打通通道与视线！"
			# 若有单位正站在墙头，墙体崩塌会令其直接坠落受伤
			for u: UnitData in all_units:
				if u.is_alive and u.coord == target_coord:
					var drop_h: int = maxi(1, tile.height - tile.terrain_def.destroyed_height)
					var fall_dmg: int = drop_h * rules.fall_damage_per_level
					res.affected_units.append({
						"unit": u,
						"damage": fall_dmg,
						"guard_damage": 30,
						"stun_turns": 1,
						"is_lethal": (u.hp - fall_dmg) <= 0,
						"reason": "墙塌坠落(ΔH%d)" % drop_h,
					})
		else:
			res.destroy_summary = "震裂石墙（剩余耐久 %d）" % res.hp_after

	return res


static func apply_object_attack(
	map_data: HexMapData,
	attacker: UnitData,
	result: ObjectAttackResult
) -> void:
	attacker.facing = result.strike_direction

	if result.target_kind == ObjectAttackResult.TARGET_KIND_PROP:
		var prop: MapPropData = map_data.get_prop_at(result.target_coord)
		if prop != null:
			prop.hp = result.hp_after
			if result.will_destroy:
				prop.is_intact = false
	elif result.target_kind == ObjectAttackResult.TARGET_KIND_WALL:
		var tile: HexTileData = map_data.get_tile(result.target_coord)
		if tile != null and tile.is_destructible():
			tile.hp = result.hp_after
			if result.will_destroy:
				var rubble_def: TerrainDefinition = map_data.get_terrain_def(tile.terrain_def.destroyed_terrain_type)
				tile.transform_to_destroyed(rubble_def)

	if result.will_destroy:
		for eff: Dictionary in result.affected_units:
			var u: UnitData = eff["unit"] as UnitData
			if not u.is_alive:
				continue
			u.hp = maxi(0, u.hp - int(eff["damage"]))
			u.guard = maxi(0, u.guard - int(eff["guard_damage"]))
			var stun_add: int = int(eff["stun_turns"])
			if stun_add > 0:
				u.stun_turns = maxi(u.stun_turns, stun_add)
			if u.hp <= 0:
				u.is_alive = false
				u.stun_turns = 0


static func _compute_prop_effect_coords(map_data: HexMapData, prop: MapPropData, strike_dir: int) -> Array[Vector2i]:
	var coords: Array[Vector2i] = []
	if prop == null or prop.prop_def == null:
		return coords

	if prop.prop_def.on_destroy_effect == PropDefinition.EFFECT_TOPPLE_CRUSH:
		var crush_coord: Vector2i = HexMath.get_neighbor(prop.coord, strike_dir)
		if map_data.has_tile(crush_coord):
			coords.append(crush_coord)
	elif prop.prop_def.on_destroy_effect == PropDefinition.EFFECT_EXPLODE_AOE:
		coords.append(prop.coord)
		for n_coord: Vector2i in HexMath.get_neighbors(prop.coord):
			if map_data.has_tile(n_coord):
				coords.append(n_coord)
	return coords


static func _compute_prop_destroy_effects(
	map_data: HexMapData,
	prop: MapPropData,
	strike_dir: int,
	all_units: Array[UnitData],
	moved_unit: UnitData,
	moved_unit_override_coord: Vector2i
) -> Array[Dictionary]:
	var affected: Array[Dictionary] = []
	if prop == null or prop.prop_def == null:
		return affected

	var eff_coords: Array[Vector2i] = _compute_prop_effect_coords(map_data, prop, strike_dir)
	var coord_set: Dictionary = {}
	for c: Vector2i in eff_coords:
		coord_set[c] = true

	var reason: String = _get_prop_effect_title(prop)
	for u: UnitData in all_units:
		if not u.is_alive:
			continue
		var u_coord: Vector2i = moved_unit_override_coord if (moved_unit != null and u.id == moved_unit.id) else u.coord
		if not coord_set.has(u_coord):
			continue
		var dmg: int = prop.prop_def.effect_damage
		affected.append({
			"unit": u,
			"damage": dmg,
			"guard_damage": prop.prop_def.effect_guard_damage,
			"stun_turns": prop.prop_def.effect_stun_turns,
			"is_lethal": (u.hp - dmg) <= 0,
			"reason": reason,
		})
	return affected


static func _get_prop_effect_title(prop: MapPropData) -> String:
	if prop == null or prop.prop_def == null:
		return "碎裂"
	if prop.prop_def.on_destroy_effect == PropDefinition.EFFECT_TOPPLE_CRUSH:
		return "倒木砸击"
	if prop.prop_def.on_destroy_effect == PropDefinition.EFFECT_EXPLODE_AOE:
		return "烈焰爆裂"
	return "木屑崩碎"
