class_name HexPathfinder
extends RefCounted

## 六边形立体高低差寻路器（纯逻辑层，支持分段剩余移动力、方案 A 阶梯轻功、踏壁登墙与物件越障）。
## 支持：
## 1. 分段移动：按 mover.remaining_move 预算寻路，走一步后只要仍有剩余移动力可继续移动
## 2. 阶梯攀爬：ΔH<=1 耗 1，ΔH=2 耗 2（轻功纵跃），ΔH=3 耗 3（轻功登顶）
## 3. 踏壁登墙：允许运轻功直接登上石墙顶端占据制高点（至少耗 2 移动力，ΔH=3 耗 3）
## 4. 轻功越障：跃过 1 格墙体 / 悬崖 / 场景物件 / 单位落地


static func compute_reachable_tiles(
	map_data: HexMapData,
	mover: UnitData,
	all_units: Array[UnitData],
	rules: CombatRules = null
) -> Dictionary:
	var entries: Dictionary = {}
	if map_data == null or mover == null or not map_data.has_tile(mover.coord):
		return entries

	var move_budget: int = mover.remaining_move
	if move_budget <= 0:
		return entries

	var active_rules: CombatRules = rules if rules != null else CombatRules.new()

	var occupied: Dictionary = {}
	for unit: UnitData in all_units:
		if unit.is_alive and unit.id != mover.id:
			occupied[unit.coord] = unit

	var start_entry: ReachableTileEntry = ReachableTileEntry.new(
		mover.coord,
		0,
		false,
		false,
		false,
		mover.coord,
		null
	)
	entries[mover.coord] = start_entry

	var open_list: Array[Vector2i] = [mover.coord]

	while not open_list.is_empty():
		var best_idx: int = _pop_best_open_index(open_list, entries)
		var current_coord: Vector2i = open_list[best_idx]
		open_list.remove_at(best_idx)

		var current_entry: ReachableTileEntry = entries[current_coord] as ReachableTileEntry
		var from_tile: HexTileData = map_data.get_tile(current_coord)
		if from_tile == null:
			continue

		for dir_idx: int in range(6):
			var dir_vec: Vector2i = HexMath.DIRECTIONS[dir_idx]

			# 1. 相邻格移动 / 阶梯攀爬 / 踏壁登墙
			var next_coord: Vector2i = current_coord + dir_vec
			_try_expand_normal_step(
				map_data,
				mover,
				move_budget,
				occupied,
				from_tile,
				current_entry,
				next_coord,
				active_rules,
				entries,
				open_list
			)

			# 2. 方案 A 轻功越障（越过 1 格墙体 / 悬崖 / 场景物件 / 单位）
			if mover.can_vault_obstacles:
				var over_coord: Vector2i = current_coord + dir_vec
				var land_coord: Vector2i = current_coord + dir_vec * 2
				_try_expand_vault_step(
					map_data,
					mover,
					move_budget,
					occupied,
					from_tile,
					current_entry,
					over_coord,
					land_coord,
					active_rules,
					entries,
					open_list
				)

	for key: Variant in entries.keys():
		var c: Vector2i = key as Vector2i
		var entry: ReachableTileEntry = entries[c] as ReachableTileEntry
		entry.can_stop = (c != mover.coord) and (not occupied.has(c)) and (not map_data.has_blocking_prop(c))

	return entries


static func reconstruct_path(reachable_entries: Dictionary, target_coord: Vector2i) -> Array[MoveStep]:
	var steps: Array[MoveStep] = []
	if not reachable_entries.has(target_coord):
		return steps

	var cursor: Vector2i = target_coord
	var guard: int = 0
	while reachable_entries.has(cursor) and guard < 64:
		guard += 1
		var entry: ReachableTileEntry = reachable_entries[cursor] as ReachableTileEntry
		if entry.incoming_step == null:
			break
		steps.append(entry.incoming_step)
		cursor = entry.parent_coord

	steps.reverse()
	return steps


## 敌方 AI 选点：综合评估所有外功（含击退撞墙/撞油坛、坠崖、拉拽高台与背击破防）。
static func choose_ai_move(
	map_data: HexMapData,
	mover: UnitData,
	all_units: Array[UnitData],
	reachable_entries: Dictionary,
	skills_by_id: Dictionary,
	rules: CombatRules
) -> Vector2i:
	var targets: Array[UnitData] = []
	for u: UnitData in all_units:
		if u.is_alive and u.faction != mover.faction:
			targets.append(u)

	if targets.is_empty():
		return mover.coord

	var candidates: Array[Vector2i] = [mover.coord]
	for key: Variant in reachable_entries.keys():
		var coord: Vector2i = key as Vector2i
		var entry: ReachableTileEntry = reachable_entries[coord] as ReachableTileEntry
		if entry.can_stop:
			candidates.append(coord)

	var best_coord: Vector2i = mover.coord
	var best_score: float = -INF
	var original_coord: Vector2i = mover.coord

	for cand_coord: Vector2i in candidates:
		var tile: HexTileData = map_data.get_tile(cand_coord)
		if tile == null:
			continue

		var min_dist: int = 999
		for enemy_target: UnitData in targets:
			min_dist = mini(min_dist, HexMath.distance(cand_coord, enemy_target.coord))

		var score: float = -float(min_dist) * 2.4 + float(tile.height) * 1.1

		if rules != null:
			mover.coord = cand_coord
			var best_attack_bonus: float = 0.0
			for s_id: String in mover.skill_ids:
				if not skills_by_id.has(s_id):
					continue
				var skill: SkillData = skills_by_id[s_id] as SkillData
				var attackable: Array[UnitData] = CombatResolver.get_attackable_targets(map_data, mover, skill, all_units)
				for target: UnitData in attackable:
					var preview: AttackResult = CombatResolver.preview_attack(map_data, mover, target, skill, rules, all_units)
					var atk_score: float = 12.0 + float(preview.total_damage) * 0.30
					if preview.aspect_key == CombatResolver.ASPECT_BACK:
						atk_score += 7.0
					elif preview.aspect_key == CombatResolver.ASPECT_FLANK:
						atk_score += 4.0
					if preview.triggers_guard_break:
						atk_score += 6.0
					if preview.displacement != null and preview.displacement.triggered:
						if preview.displacement.applied_stun_turns > 0:
							atk_score += 9.0
						if preview.displacement.fall_damage > 0:
							atk_score += 8.0
						if preview.displacement.hit_unit != null or preview.displacement.prop_broken:
							atk_score += 7.0
					if preview.is_lethal:
						atk_score += 18.0
					best_attack_bonus = maxf(best_attack_bonus, atk_score)
			score += best_attack_bonus

		if score > best_score:
			best_score = score
			best_coord = cand_coord

	mover.coord = original_coord
	return best_coord


static func choose_ai_facing(mover: UnitData, all_units: Array[UnitData]) -> int:
	var nearest: UnitData = null
	var best_dist: int = 999
	for u: UnitData in all_units:
		if not u.is_alive or u.faction == mover.faction:
			continue
		var d: int = HexMath.distance(mover.coord, u.coord)
		if d < best_dist:
			best_dist = d
			nearest = u

	if nearest == null:
		return mover.facing
	return HexMath.get_direction_index(mover.coord, nearest.coord)


static func _try_expand_normal_step(
	map_data: HexMapData,
	mover: UnitData,
	move_budget: int,
	occupied: Dictionary,
	from_tile: HexTileData,
	current_entry: ReachableTileEntry,
	next_coord: Vector2i,
	rules: CombatRules,
	entries: Dictionary,
	open_list: Array[Vector2i]
) -> void:
	var next_tile: HexTileData = map_data.get_tile(next_coord)
	if next_tile == null or not next_tile.can_climb_on():
		return

	# 被完好场景物件占据的格子不可直接停立/走入（需轻功越过或击碎）
	if map_data.has_blocking_prop(next_coord):
		return

	if occupied.has(next_coord):
		var occ_unit: UnitData = occupied[next_coord] as UnitData
		if occ_unit.faction != mover.faction:
			return

	var is_wall_perch: bool = not next_tile.is_walkable()
	var height_diff: int = next_tile.height - from_tile.height
	if height_diff > mover.max_jump_up:
		return
	if -height_diff > mover.max_jump_down:
		return

	# 方案 A 阶梯攀爬消耗：ΔH<=1 耗 1，ΔH=2 耗 2，ΔH=3 耗 3；踏壁登墙至少耗 2 移动力
	var base_cost: int = 2 if is_wall_perch else next_tile.get_move_cost()
	var step_cost: int = rules.get_climb_cost(height_diff, base_cost)
	var new_cost: int = current_entry.cost + step_cost
	if new_cost > move_budget:
		return

	var step_is_qinggong: bool = is_wall_perch or (height_diff >= 2) or (-height_diff >= 3)
	var new_used_qinggong: bool = current_entry.used_qinggong or step_is_qinggong
	var new_used_vault: bool = current_entry.used_vault

	if not _should_replace(entries, next_coord, new_cost, new_used_qinggong):
		return

	var extra_arc: float = 0.16
	if is_wall_perch or height_diff >= 3:
		extra_arc = 0.92
	elif step_is_qinggong:
		extra_arc = 0.68

	var peak_y: float = maxf(from_tile.get_surface_y(), next_tile.get_surface_y()) + extra_arc
	var desc: String = "步行"
	if is_wall_perch:
		desc = "踏壁登墙(ΔH%+d · 耗%d)" % [height_diff, step_cost]
	elif height_diff >= 3:
		desc = "轻功登顶(ΔH+%d · 耗%d)" % [height_diff, step_cost]
	elif height_diff >= 2:
		desc = "轻功纵跃(ΔH+%d · 耗%d)" % [height_diff, step_cost]
	elif -height_diff >= 3:
		desc = "轻功缓降(ΔH%d)" % height_diff

	var step: MoveStep = MoveStep.new(
		from_tile.coord,
		next_coord,
		step_cost,
		step_is_qinggong,
		false,
		Vector2i.ZERO,
		peak_y,
		desc
	)

	entries[next_coord] = ReachableTileEntry.new(
		next_coord,
		new_cost,
		new_used_qinggong,
		new_used_vault,
		false,
		from_tile.coord,
		step
	)
	if not open_list.has(next_coord):
		open_list.append(next_coord)


static func _try_expand_vault_step(
	map_data: HexMapData,
	mover: UnitData,
	move_budget: int,
	occupied: Dictionary,
	from_tile: HexTileData,
	current_entry: ReachableTileEntry,
	over_coord: Vector2i,
	land_coord: Vector2i,
	rules: CombatRules,
	entries: Dictionary,
	open_list: Array[Vector2i]
) -> void:
	var over_tile: HexTileData = map_data.get_tile(over_coord)
	var land_tile: HexTileData = map_data.get_tile(land_coord)
	if over_tile == null or land_tile == null:
		return
	if not land_tile.can_climb_on():
		return
	if occupied.has(land_coord) or map_data.has_blocking_prop(land_coord):
		return

	var over_prop: MapPropData = map_data.get_prop_at(over_coord)
	var over_is_obstacle: bool = (not over_tile.is_walkable()) or (over_prop != null and over_prop.blocks_movement()) or occupied.has(over_coord)
	if not over_is_obstacle:
		return

	var effective_over_height: int = over_tile.height
	if over_prop != null:
		effective_over_height += over_prop.get_vault_height_bonus()

	var over_height_diff: int = effective_over_height - from_tile.height
	if over_height_diff > mover.max_vault_height:
		return

	var land_height_diff: int = land_tile.height - from_tile.height
	if land_height_diff > mover.max_jump_up:
		return
	if -land_height_diff > mover.max_jump_down:
		return

	var vault_cost: int = rules.get_vault_cost(over_height_diff, mover.vault_move_cost)
	var new_cost: int = current_entry.cost + vault_cost
	if new_cost > move_budget:
		return

	var new_used_qinggong: bool = true
	var new_used_vault: bool = true

	if not _should_replace(entries, land_coord, new_cost, new_used_qinggong):
		return

	var obstacle_surface_y: float = over_tile.get_surface_y()
	if over_prop != null:
		obstacle_surface_y += float(over_prop.get_vault_height_bonus()) * 0.55
	if occupied.has(over_coord):
		obstacle_surface_y += 1.15

	var highest_y: float = maxf(maxf(from_tile.get_surface_y(), land_tile.get_surface_y()), obstacle_surface_y)
	var peak_y: float = highest_y + (1.05 if over_height_diff >= rules.high_wall_vault_threshold else 0.82)

	var obstacle_name: String = over_tile.get_display_name()
	if over_prop != null:
		obstacle_name = over_prop.get_display_name()
	elif occupied.has(over_coord):
		var occ_u: UnitData = occupied[over_coord] as UnitData
		obstacle_name = occ_u.display_name

	var desc: String = "踏壁越障（高%s · 耗%d）" % [obstacle_name, vault_cost] if over_height_diff >= rules.high_wall_vault_threshold else "轻功越障（越过%s · 耗%d）" % [obstacle_name, vault_cost]

	var step: MoveStep = MoveStep.new(
		from_tile.coord,
		land_coord,
		vault_cost,
		true,
		true,
		over_coord,
		peak_y,
		desc
	)

	entries[land_coord] = ReachableTileEntry.new(
		land_coord,
		new_cost,
		new_used_qinggong,
		new_used_vault,
		false,
		from_tile.coord,
		step
	)
	if not open_list.has(land_coord):
		open_list.append(land_coord)


static func _should_replace(entries: Dictionary, coord: Vector2i, new_cost: int, new_used_qinggong: bool) -> bool:
	if not entries.has(coord):
		return true
	var old_entry: ReachableTileEntry = entries[coord] as ReachableTileEntry
	if new_cost < old_entry.cost:
		return true
	if new_cost == old_entry.cost and (not new_used_qinggong) and old_entry.used_qinggong:
		return true
	return false


static func _pop_best_open_index(open_list: Array[Vector2i], entries: Dictionary) -> int:
	var best_idx: int = 0
	var best_entry: ReachableTileEntry = entries[open_list[0]] as ReachableTileEntry
	for i: int in range(1, open_list.size()):
		var candidate: ReachableTileEntry = entries[open_list[i]] as ReachableTileEntry
		if candidate.cost < best_entry.cost or (candidate.cost == best_entry.cost and (not candidate.used_qinggong) and best_entry.used_qinggong):
			best_idx = i
			best_entry = candidate
	return best_idx
