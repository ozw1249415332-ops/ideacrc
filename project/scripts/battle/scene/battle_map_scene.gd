class_name BattleMapScene
extends Node3D

## 战棋主场景控制器（「林间古道·清溪破阵」立体沙盘 + 《三角战略》风格四向角色棋子与古风战术 HUD）。

enum TurnPhase {
	ACTION,
	ATTACK_SELECT,
	FACING_SELECT,
	BATTLE_OVER,
}

const RAY_LENGTH: float = 200.0
const AI_THINK_DELAY: float = 0.50
const AI_POST_ACTION_DELAY: float = 0.45


@export_file("*.json") var map_json_path: String = "res://data/maps/map_ch1_forest_creek.json"
@export_file("*.json") var units_json_path: String = "res://data/units/units_mvp1.json"
@export_file("*.json") var skills_json_path: String = "res://data/skills/skills_mvp1.json"
@export_file("*.json") var combat_rules_json_path: String = "res://data/combat/combat_rules.json"
@export_file("*.json") var inner_arts_json_path: String = "res://data/inner_arts/inner_arts_mvp1.json"
@export_file("*.json") var equipment_json_path: String = "res://data/items/equipment_mvp1.json"

@onready var _hex_grid_renderer: HexGridRenderer = $HexGridRenderer as HexGridRenderer
@onready var _units_root: Node3D = $UnitsRoot as Node3D
@onready var _fx_root: Node3D = $FXRoot as Node3D
@onready var _tactical_camera: TacticalCamera = $TacticalCamera as TacticalCamera

@onready var _hud: BattleHUD = $HUD/BattleHUD as BattleHUD

@onready var _menu_hub: MenuHub = $HUD/MenuHub as MenuHub

var _map_data: HexMapData = null
var _combat_rules: CombatRules = null
var _skills: Dictionary = {}
var _inner_arts: Dictionary = {}
var _items_registry: Dictionary = {}
var _initial_backpack_ids: Array[String] = []
var _party_inventory: PartyInventory = PartyInventory.new()
var _units: Array[UnitData] = []
var _unit_visuals: Dictionary = {}
var _ctb: CtbTimeline = CtbTimeline.new()
var _forecast_active: bool = false

var _phase: int = TurnPhase.ACTION
var _active_unit: UnitData = null
var _selected_skill_index: int = 0
var _turn_start_coord: Vector2i = Vector2i.ZERO
var _turn_start_facing: int = 0
var _preview_facing: int = 0

var _reachable_entries: Dictionary = {}
var _attackable_targets: Array[UnitData] = []
var _destructible_coords: Array[Vector2i] = []
var _hovered_tile: HexTileData = null
var _selected_tile: HexTileData = null
var _is_busy: bool = false
var _auto_enemy_enabled: bool = true
var _ai_turn_token: int = 0
var _battle_result_text: String = ""


func _ready() -> void:
	_bind_ui_signals()
	_load_and_initialize_battle()


func _hide_forecast() -> void:
	_forecast_active = false
	if _hud != null:
		_hud.hide_target()


func _process(_delta: float) -> void:
	if _map_data == null or _tactical_camera == null:
		return
	if _menu_hub != null and _menu_hub.visible:
		return
	if _tactical_camera.is_dragging():
		return

	if _phase == TurnPhase.FACING_SELECT and _can_player_control_active_unit() and not _is_busy:
		_update_facing_from_mouse()
		return

	_update_mouse_hover()


func _unhandled_input(event: InputEvent) -> void:
	if _is_busy:
		return

	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo:
			if key_ev.keycode == KEY_TAB or key_ev.keycode == KEY_P or key_ev.keycode == KEY_C:
				_toggle_menu_hub(MenuHub.TabIndex.CHARACTER)
				return
			elif key_ev.keycode == KEY_I:
				_toggle_menu_hub(MenuHub.TabIndex.INNER_ARTS)
				return
			elif key_ev.keycode == KEY_J:
				_toggle_menu_hub(MenuHub.TabIndex.QUESTS)
				return
			elif key_ev.keycode == KEY_M:
				_toggle_menu_hub(MenuHub.TabIndex.MAP)
				return
			elif _menu_hub != null and _menu_hub.visible and key_ev.keycode == KEY_ESCAPE:
				_menu_hub.close_menu()
				return

	if _menu_hub != null and _menu_hub.visible:
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_handle_left_click()

	elif event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if not key_ev.pressed or key_ev.echo:
			return

		if _phase == TurnPhase.FACING_SELECT and _can_player_control_active_unit():
			if key_ev.keycode == KEY_ENTER or key_ev.keycode == KEY_KP_ENTER:
				_confirm_facing_and_end_turn(_preview_facing)
			elif key_ev.keycode == KEY_ESCAPE and _active_unit != null and not _active_unit.has_acted_this_turn:
				_cancel_facing_select()
			elif key_ev.keycode >= KEY_1 and key_ev.keycode <= KEY_6:
				var dir_idx: int = int(key_ev.keycode - KEY_1)
				_set_preview_facing(dir_idx)
			return

		if key_ev.keycode == KEY_1:
			_on_skill_button_pressed(0)
		elif key_ev.keycode == KEY_2:
			_on_skill_button_pressed(1)
		elif key_ev.keycode == KEY_ENTER or key_ev.keycode == KEY_KP_ENTER:
			_on_end_turn_pressed()
		elif key_ev.keycode == KEY_Z:
			_on_undo_move_pressed()
		elif key_ev.keycode == KEY_V:
			_on_focus_unit_pressed()
		elif key_ev.keycode == KEY_ESCAPE and _phase == TurnPhase.ATTACK_SELECT:
			_phase = TurnPhase.ACTION
			_refresh_action_overlays()
			_refresh_active_unit_panel()


func _bind_ui_signals() -> void:
	_hud.skill_pressed.connect(_on_skill_button_pressed)
	_hud.orbit_requested.connect(func(d: float) -> void: _tactical_camera.orbit_by_degrees(d))
	_hud.inner_arts_pressed.connect(func() -> void: _toggle_menu_hub(MenuHub.TabIndex.INNER_ARTS))
	_hud.menu_pressed.connect(func() -> void: _toggle_menu_hub(MenuHub.TabIndex.CHARACTER))
	_hud.end_turn_pressed.connect(_on_end_turn_pressed)
	_hud.undo_pressed.connect(_on_undo_move_pressed)
	_hud.focus_pressed.connect(_on_focus_unit_pressed)
	_hud.restart_pressed.connect(_on_restart_pressed)
	_hud.auto_ai_pressed.connect(_on_auto_enemy_btn_pressed)
	if _menu_hub != null:
		_menu_hub.unit_loadout_changed.connect(_on_unit_loadout_changed)


func _load_and_initialize_battle() -> void:
	_combat_rules = CombatRules.load_from_json(combat_rules_json_path)
	_skills = SkillData.load_skills_from_json(skills_json_path)
	_inner_arts = InnerArtData.load_from_json(inner_arts_json_path)

	var eq_bundle: Dictionary = ItemData.load_equipment_file(equipment_json_path)
	_items_registry = eq_bundle.get("items", {}) as Dictionary
	_initial_backpack_ids.clear()
	var raw_bp: Variant = eq_bundle.get("initial_backpack", [])
	if raw_bp is Array:
		for item_id: Variant in (raw_bp as Array):
			_initial_backpack_ids.append(String(item_id))

	_restart_battle_state(true)


func _restart_battle_state(reset_camera: bool = false) -> void:
	_ai_turn_token += 1
	_is_busy = false
	_battle_result_text = ""
	_phase = TurnPhase.ACTION
	_selected_skill_index = 0
	_hovered_tile = null
	_selected_tile = null
	_hide_forecast()
	if _menu_hub != null:
		_menu_hub.close_menu()

	for child: Node in _fx_root.get_children():
		child.queue_free()

	_map_data = HexMapData.load_from_json_file(map_json_path)
	if _map_data == null:
		_hud.set_stage("地图加载失败", "JSON 异常")
		return

	_hex_grid_renderer.build_map(_map_data)
	if reset_camera:
		_tactical_camera.focus_on_bounds(_map_data.get_world_bounds())

	_hud.set_stage(_map_data.display_name, "")

	_party_inventory.initialize(_initial_backpack_ids)
	_spawn_units()
	_ctb.initialize(_units)
	if _menu_hub != null:
		_menu_hub.setup_context(_units, _inner_arts, _skills, _items_registry, _party_inventory)
	_begin_next_turn()


func _spawn_units() -> void:
	for child: Node in _units_root.get_children():
		child.queue_free()
	_unit_visuals.clear()

	_units = UnitData.load_units_from_json(units_json_path)
	for unit: UnitData in _units:
		unit.recalculate_stats(_inner_arts, _items_registry, true)
		var spawn_tile: HexTileData = _map_data.get_tile(unit.coord)
		var world_pos: Vector3 = spawn_tile.get_world_center() if spawn_tile != null else HexMath.axial_to_world(unit.coord, 0)
		var visual: UnitVisual = UnitVisual.new()
		visual.setup(unit, world_pos)
		_units_root.add_child(visual)
		_unit_visuals[unit.id] = visual


func _begin_next_turn() -> void:
	_ai_turn_token += 1
	_clear_turn_overlays()
	_hide_forecast()

	if _check_battle_over():
		return

	_active_unit = _ctb.advance_to_next_actor()
	if _active_unit == null:
		return

	_phase = TurnPhase.ACTION
	_selected_skill_index = 0
	_turn_start_coord = _active_unit.coord
	_turn_start_facing = _active_unit.facing
	_preview_facing = _active_unit.facing

	for unit: UnitData in _units:
		var vis: UnitVisual = _unit_visuals.get(unit.id, null) as UnitVisual
		if vis != null:
			vis.set_active(unit.id == _active_unit.id)

	_trigger_turn_start_inner_art(_active_unit)

	_refresh_ctb_bar()
	_refresh_active_unit_panel()
	_refresh_tile_info_panel()

	if _active_unit.is_stunned():
		_handle_stunned_turn(_ai_turn_token)
		return

	_refresh_action_overlays()

	if (not _active_unit.is_player()) and _auto_enemy_enabled:
		_run_enemy_ai_turn(_ai_turn_token)


func _trigger_turn_start_inner_art(unit: UnitData) -> void:
	if unit == null or unit.active_modifiers == null:
		return
	var hp_regen: int = unit.active_modifiers.turn_start_hp_regen
	var guard_regen: int = unit.active_modifiers.turn_start_guard_regen
	if hp_regen <= 0 and guard_regen <= 0:
		return

	var hp_gain: int = mini(unit.max_hp - unit.hp, hp_regen)
	var guard_gain: int = mini(unit.max_guard - unit.guard, guard_regen)
	unit.hp += hp_gain
	unit.guard += guard_gain

	var vis: UnitVisual = _unit_visuals.get(unit.id, null) as UnitVisual
	if vis != null:
		vis.refresh_status_display()

	if hp_gain > 0 or guard_gain > 0:
		var tile: HexTileData = _map_data.get_tile(unit.coord)
		var world_pos: Vector3 = tile.get_world_center() if tile != null else Vector3.ZERO
		var parts: PackedStringArray = PackedStringArray()
		if hp_gain > 0:
			parts.append("+%d气血" % hp_gain)
		if guard_gain > 0:
			parts.append("+%d护体" % guard_gain)
		FloatingText3D.spawn(
			_fx_root,
			world_pos + Vector3(0.0, 2.25, 0.0),
			"★ %s %s" % [unit.active_modifiers.main_exclusive_name, " ".join(parts)],
			Color(0.48, 0.96, 0.62),
			38,
			1.35,
			1.1
		)


func _handle_stunned_turn(token: int) -> void:
	if _active_unit == null:
		return
	var stunned_unit: UnitData = _active_unit
	_is_busy = true
	_refresh_active_unit_panel()

	var tile: HexTileData = _map_data.get_tile(stunned_unit.coord)
	var world_pos: Vector3 = tile.get_world_center() if tile != null else Vector3.ZERO
	FloatingText3D.spawn(
		_fx_root,
		world_pos + Vector3(0.0, 2.2, 0.0),
		"★ 眩晕中！跳过本回合",
		Color(1.0, 0.84, 0.24),
		44,
		1.2,
		1.1
	)

	await get_tree().create_timer(0.85).timeout
	if token != _ai_turn_token or _active_unit != stunned_unit:
		return

	stunned_unit.stun_turns = maxi(0, stunned_unit.stun_turns - 1)
	var vis: UnitVisual = _unit_visuals.get(stunned_unit.id, null) as UnitVisual
	if vis != null:
		vis.refresh_status_display()

	_is_busy = false
	_ctb.complete_active_turn()
	_begin_next_turn()


func _clear_turn_overlays() -> void:
	_reachable_entries.clear()
	_attackable_targets.clear()
	_destructible_coords.clear()
	_hex_grid_renderer.clear_move_range()
	_hex_grid_renderer.clear_attack_targets()
	_hex_grid_renderer.clear_path_preview()
	_hex_grid_renderer.clear_displacement_preview()
	_hex_grid_renderer.clear_facing_compass()


func _refresh_action_overlays() -> void:
	_hex_grid_renderer.clear_move_range()
	_hex_grid_renderer.clear_attack_targets()
	_hex_grid_renderer.clear_path_preview()
	_hex_grid_renderer.clear_displacement_preview()
	_hex_grid_renderer.clear_facing_compass()

	if _active_unit == null or _phase == TurnPhase.BATTLE_OVER:
		return

	if _phase == TurnPhase.FACING_SELECT:
		var unit_tile: HexTileData = _map_data.get_tile(_active_unit.coord)
		if unit_tile != null:
			_hex_grid_renderer.show_facing_compass(unit_tile.get_world_center(), _preview_facing)
		return

	var skill: SkillData = _get_active_skill(_active_unit)
	if not _active_unit.has_acted_this_turn:
		_attackable_targets = CombatResolver.get_attackable_targets(_map_data, _active_unit, skill, _units)
		_destructible_coords = CombatResolver.get_destructible_coords(_map_data, _active_unit, skill, _units)
	else:
		_attackable_targets.clear()
		_destructible_coords.clear()

	var enemy_coords: Array[Vector2i] = []
	for target: UnitData in _attackable_targets:
		enemy_coords.append(target.coord)

	if _phase == TurnPhase.ATTACK_SELECT:
		var all_range_coords: Array[Vector2i] = CombatResolver.get_attackable_coords(_map_data, _active_unit, skill)
		_hex_grid_renderer.show_attack_targets(all_range_coords, enemy_coords, _destructible_coords)
		_update_hover_feedback()
		return

	if _active_unit.remaining_move > 0:
		_reachable_entries = HexPathfinder.compute_reachable_tiles(_map_data, _active_unit, _units, _combat_rules)
		_hex_grid_renderer.show_move_range(_reachable_entries)
	else:
		_reachable_entries.clear()

	var direct_prop_coords: Array[Vector2i] = []
	for dc: Vector2i in _destructible_coords:
		if _map_data.get_prop_at(dc) != null:
			direct_prop_coords.append(dc)

	if not enemy_coords.is_empty() or not direct_prop_coords.is_empty():
		_hex_grid_renderer.show_attack_targets([], enemy_coords, direct_prop_coords)

	_update_hover_feedback()


func _handle_left_click() -> void:
	if _phase == TurnPhase.BATTLE_OVER:
		return

	if _phase == TurnPhase.FACING_SELECT and _can_player_control_active_unit():
		_confirm_facing_and_end_turn(_preview_facing)
		return

	if _hovered_tile == null:
		_selected_tile = null
		_hex_grid_renderer.clear_selected()
		_refresh_tile_info_panel()
		return

	if _can_player_control_active_unit() and _active_unit != null:
		if not _active_unit.has_acted_this_turn:
			var target_unit: UnitData = _find_attackable_target_at(_hovered_tile.coord)
			if target_unit != null:
				_execute_attack(target_unit, _get_active_skill(_active_unit))
				return

		if _phase == TurnPhase.ATTACK_SELECT and not _active_unit.has_acted_this_turn:
			if _destructible_coords.has(_hovered_tile.coord):
				_execute_object_attack(_hovered_tile.coord, _get_active_skill(_active_unit))
				return
			_phase = TurnPhase.ACTION
			_refresh_action_overlays()
			_refresh_active_unit_panel()
			return

		if _phase == TurnPhase.ACTION and _active_unit.remaining_move > 0:
			if _reachable_entries.has(_hovered_tile.coord):
				var entry: ReachableTileEntry = _reachable_entries[_hovered_tile.coord] as ReachableTileEntry
				if entry != null and entry.can_stop:
					_execute_move_to(_hovered_tile.coord)
					return

		if _phase == TurnPhase.ACTION and not _active_unit.has_acted_this_turn:
			if _map_data.get_prop_at(_hovered_tile.coord) != null and _destructible_coords.has(_hovered_tile.coord):
				_execute_object_attack(_hovered_tile.coord, _get_active_skill(_active_unit))
				return

	_selected_tile = _hovered_tile
	_hex_grid_renderer.set_selected_coord(_selected_tile.coord)
	_refresh_tile_info_panel()


func _can_player_control_active_unit() -> bool:
	if _active_unit == null or _phase == TurnPhase.BATTLE_OVER:
		return false
	if _active_unit.is_player():
		return true
	return not _auto_enemy_enabled


func _get_unit_skill_by_index(unit: UnitData, idx: int) -> SkillData:
	if unit == null or unit.skill_ids.is_empty():
		return SkillData.new()
	var safe_idx: int = clampi(idx, 0, unit.skill_ids.size() - 1)
	var s_id: String = unit.skill_ids[safe_idx]
	if _skills.has(s_id):
		return _skills[s_id] as SkillData
	return SkillData.new()


func _get_active_skill(unit: UnitData) -> SkillData:
	return _get_unit_skill_by_index(unit, _selected_skill_index)


func _find_attackable_target_at(coord: Vector2i) -> UnitData:
	for target: UnitData in _attackable_targets:
		if target.coord == coord and target.is_alive:
			return target
	return null


func _execute_move_to(target_coord: Vector2i) -> void:
	if _active_unit == null or _is_busy:
		return
	if not _reachable_entries.has(target_coord):
		return

	var target_entry: ReachableTileEntry = _reachable_entries[target_coord] as ReachableTileEntry
	var steps: Array[MoveStep] = HexPathfinder.reconstruct_path(_reachable_entries, target_coord)
	if steps.is_empty() or target_entry == null:
		return

	var spent_cost: int = target_entry.cost

	_is_busy = true
	_clear_turn_overlays()
	_hide_forecast()
	_refresh_active_unit_panel()

	var vis: UnitVisual = _unit_visuals.get(_active_unit.id, null) as UnitVisual
	if vis != null:
		await vis.animate_along_steps(steps, _map_data)

	_active_unit.coord = target_coord
	_active_unit.has_moved_this_turn = true
	_active_unit.remaining_move = maxi(0, _active_unit.remaining_move - spent_cost)
	_preview_facing = _active_unit.facing

	_is_busy = false

	if _active_unit.has_acted_this_turn and _active_unit.remaining_move <= 0 and _can_player_control_active_unit():
		_enter_facing_select_phase()
		return

	_refresh_action_overlays()
	_refresh_active_unit_panel()
	_refresh_tile_info_panel()


func _execute_attack(defender: UnitData, skill: SkillData) -> void:
	if _active_unit == null or defender == null or skill == null or _is_busy:
		return

	var result: AttackResult = CombatResolver.preview_attack(_map_data, _active_unit, defender, skill, _combat_rules, _units)

	_is_busy = true
	_clear_turn_overlays()
	_hide_forecast()
	_refresh_active_unit_panel()

	var attacker_vis: UnitVisual = _unit_visuals.get(_active_unit.id, null) as UnitVisual
	var defender_vis: UnitVisual = _unit_visuals.get(defender.id, null) as UnitVisual
	var defender_tile: HexTileData = _map_data.get_tile(defender.coord)
	var defender_start_world: Vector3 = defender_tile.get_world_center() if defender_tile != null else Vector3.ZERO

	if attacker_vis != null:
		await attacker_vis.animate_attack_lunge(defender_start_world)

	CombatResolver.apply_attack(_map_data, _active_unit, defender, result, _combat_rules)
	_active_unit.has_acted_this_turn = true
	_preview_facing = _active_unit.facing

	_spawn_primary_hit_texts(defender_start_world, result)

	var disp: DisplacementResult = result.displacement
	if disp != null and disp.triggered and defender_vis != null:
		await defender_vis.animate_displacement(disp, _map_data, result.is_lethal)
		var end_tile: HexTileData = _map_data.get_tile(disp.final_coord)
		var end_world: Vector3 = end_tile.get_world_center() if end_tile != null else defender_start_world
		_spawn_displacement_texts(end_world, disp)

		if disp.hit_wall and disp.wall_broken:
			await _hex_grid_renderer.animate_destruction(disp.wall_coord, "wall_collapse", disp.direction_index)
			var wall_tile: HexTileData = _map_data.get_tile(disp.wall_coord)
			if wall_tile != null:
				FloatingText3D.spawn(_fx_root, wall_tile.get_world_center() + Vector3(0.0, 1.8, 0.0), "巨岩崩裂！", Color(1.0, 0.78, 0.35), 42, 1.35, 1.1)

		if disp.hit_prop != null:
			if disp.prop_broken:
				var eff_kind: String = disp.hit_prop.prop_def.on_destroy_effect if disp.hit_prop.prop_def != null else ""
				await _hex_grid_renderer.animate_destruction(disp.hit_prop.coord, eff_kind, disp.direction_index)
				for eff: Dictionary in disp.prop_impact_effects:
					var eff_u: UnitData = eff["unit"] as UnitData
					var eff_vis: UnitVisual = _unit_visuals.get(eff_u.id, null) as UnitVisual
					var eff_tile: HexTileData = _map_data.get_tile(eff_u.coord)
					var eff_world: Vector3 = eff_tile.get_world_center() if eff_tile != null else end_world
					FloatingText3D.spawn(
						_fx_root,
						eff_world + Vector3(0.0, 2.35, 0.0),
						"%s -%d" % [String(eff["reason"]), int(eff["damage"])],
						Color(1.0, 0.45, 0.16),
						44,
						1.4,
						1.2
					)
					if eff_vis != null and eff_u.id != defender.id:
						await eff_vis.animate_hit_reaction(int(eff["stun_turns"]) > 0, bool(eff["is_lethal"]))
			else:
				_hex_grid_renderer.refresh_prop_visual(disp.hit_prop.coord)

		if disp.hit_unit != null and disp.secondary_unit_damage > 0:
			var other_vis: UnitVisual = _unit_visuals.get(disp.hit_unit.id, null) as UnitVisual
			var other_tile: HexTileData = _map_data.get_tile(disp.hit_unit.coord)
			var other_world: Vector3 = other_tile.get_world_center() if other_tile != null else end_world
			FloatingText3D.spawn(
				_fx_root,
				other_world + Vector3(0.0, 2.2, 0.0),
				"连带撞击 -%d" % disp.secondary_unit_damage,
				Color(1.0, 0.62, 0.24),
				40,
				1.3,
				1.15
			)
			if other_vis != null:
				await other_vis.animate_hit_reaction(false, disp.secondary_unit_lethal)

	if defender_vis != null:
		if not (disp != null and disp.hit_cliff and result.is_lethal):
			await defender_vis.animate_hit_reaction(result.triggers_guard_break or (disp != null and disp.applied_stun_turns > 0), result.is_lethal)
		else:
			defender_vis.refresh_status_display()

	_is_busy = false
	_refresh_ctb_bar()

	if _check_battle_over():
		return

	if _can_player_control_active_unit():
		_handle_post_attack_phase()


func _execute_object_attack(target_coord: Vector2i, skill: SkillData) -> void:
	if _active_unit == null or skill == null or _is_busy:
		return

	var obj_res: ObjectAttackResult = CombatResolver.preview_object_attack(
		_map_data,
		_active_unit,
		target_coord,
		skill,
		_units,
		_combat_rules
	)

	_is_busy = true
	_clear_turn_overlays()
	_hide_forecast()
	_refresh_active_unit_panel()

	var attacker_vis: UnitVisual = _unit_visuals.get(_active_unit.id, null) as UnitVisual
	var target_tile: HexTileData = _map_data.get_tile(target_coord)
	var target_world: Vector3 = target_tile.get_world_center() if target_tile != null else Vector3.ZERO

	if attacker_vis != null:
		await attacker_vis.animate_attack_lunge(target_world)

	CombatResolver.apply_object_attack(_map_data, _active_unit, obj_res)
	_active_unit.has_acted_this_turn = true
	_preview_facing = _active_unit.facing

	FloatingText3D.spawn(
		_fx_root,
		target_world + Vector3(0.0, 1.85, 0.0),
		"%s -%d" % [obj_res.target_name, obj_res.damage],
		Color(1.0, 0.78, 0.34),
		40,
		1.25,
		1.05
	)

	if obj_res.will_destroy:
		await _hex_grid_renderer.animate_destruction(target_coord, obj_res.destroy_effect_kind, obj_res.strike_direction)
		FloatingText3D.spawn(
			_fx_root,
			target_world + Vector3(0.0, 2.35, 0.0),
			"★ %s 破坏！" % obj_res.target_name,
			Color(1.0, 0.56, 0.20),
			44,
			1.4,
			1.2
		)

		for eff: Dictionary in obj_res.affected_units:
			var eff_u: UnitData = eff["unit"] as UnitData
			var eff_vis: UnitVisual = _unit_visuals.get(eff_u.id, null) as UnitVisual
			var eff_tile: HexTileData = _map_data.get_tile(eff_u.coord)
			var eff_world: Vector3 = eff_tile.get_world_center() if eff_tile != null else target_world
			if eff_vis != null:
				eff_vis.snap_to_unit_state(_map_data)
			var stun_tag: String = " · 眩晕!" if int(eff["stun_turns"]) > 0 else ""
			FloatingText3D.spawn(
				_fx_root,
				eff_world + Vector3(0.0, 2.25, 0.0),
				"%s -%d%s" % [String(eff["reason"]), int(eff["damage"]), stun_tag],
				Color(1.0, 0.44, 0.18),
				46,
				1.45,
				1.25
			)
			if eff_vis != null:
				await eff_vis.animate_hit_reaction(int(eff["stun_turns"]) > 0, bool(eff["is_lethal"]))
	else:
		if obj_res.target_kind == ObjectAttackResult.TARGET_KIND_PROP:
			_hex_grid_renderer.refresh_prop_visual(target_coord)

	_is_busy = false
	_refresh_ctb_bar()

	if _check_battle_over():
		return

	if _can_player_control_active_unit():
		_handle_post_attack_phase()


func _handle_post_attack_phase() -> void:
	if _active_unit == null:
		return
	var refund: int = _active_unit.active_modifiers.post_attack_move_refund if _active_unit.active_modifiers != null else 0
	if refund > 0:
		_active_unit.remaining_move = maxi(_active_unit.remaining_move, refund)
		_phase = TurnPhase.ACTION
		var tile: HexTileData = _map_data.get_tile(_active_unit.coord)
		var world_pos: Vector3 = tile.get_world_center() if tile != null else Vector3.ZERO
		FloatingText3D.spawn(
			_fx_root,
			world_pos + Vector3(0.0, 2.30, 0.0),
			"★ 踏雪无痕！返还 %d 移动力" % refund,
			Color(0.38, 0.88, 1.0),
			42,
			1.45,
			1.15
		)
		_refresh_action_overlays()
		_refresh_active_unit_panel()
		_refresh_tile_info_panel()
		return

	_enter_facing_select_phase()


func _spawn_primary_hit_texts(target_world_pos: Vector3, res: AttackResult) -> void:
	var main_text: String = "%s -%d" % [res.aspect_label, res.final_damage]
	var font_px: int = 50 if res.aspect_key == CombatResolver.ASPECT_BACK else (44 if res.aspect_key == CombatResolver.ASPECT_FLANK else 38)
	FloatingText3D.spawn(_fx_root, target_world_pos + Vector3(0.0, 2.05, 0.0), main_text, res.aspect_color, font_px, 1.35, 1.25)

	if res.triggers_guard_break:
		FloatingText3D.spawn(
			_fx_root,
			target_world_pos + Vector3(0.0, 2.55, 0.0),
			"★ 破防！行动延迟 -%d" % int(roundf(res.ct_delay_applied)),
			Color(1.0, 0.86, 0.25),
			44,
			1.50,
			1.35
		)
	elif res.height_diff != 0:
		var elev_color: Color = Color(0.55, 0.94, 0.72) if res.height_diff > 0 else Color(0.75, 0.78, 0.84)
		FloatingText3D.spawn(
			_fx_root,
			target_world_pos + Vector3(0.0, 2.48, 0.0),
			res.elevation_label,
			elev_color,
			30,
			1.15,
			0.95
		)


func _spawn_displacement_texts(world_pos: Vector3, disp: DisplacementResult) -> void:
	var y_cursor: float = 2.15
	if disp.hit_prop != null:
		FloatingText3D.spawn(
			_fx_root,
			world_pos + Vector3(0.0, y_cursor, 0.0),
			"撞击%s -%d！" % [disp.hit_prop.get_display_name(), disp.collision_damage],
			Color(1.0, 0.54, 0.16),
			46,
			1.45,
			1.25
		)
		y_cursor += 0.48
	elif disp.hit_wall:
		var wall_label: String = "撞击岩壁" if disp.hit_steep_ledge else "撞击巨岩"
		FloatingText3D.spawn(
			_fx_root,
			world_pos + Vector3(0.0, y_cursor, 0.0),
			"%s -%d！" % [wall_label, disp.collision_damage],
			Color(1.0, 0.56, 0.18),
			46,
			1.45,
			1.25
		)
		y_cursor += 0.48
	elif disp.hit_unit != null:
		FloatingText3D.spawn(
			_fx_root,
			world_pos + Vector3(0.0, y_cursor, 0.0),
			"碰撞%s -%d！" % [disp.hit_unit.display_name, disp.collision_damage],
			Color(1.0, 0.58, 0.20),
			44,
			1.45,
			1.25
		)
		y_cursor += 0.48

	if disp.hit_cliff:
		FloatingText3D.spawn(
			_fx_root,
			world_pos + Vector3(0.0, y_cursor, 0.0),
			"坠入急涧 -%d！" % disp.fall_damage,
			Color(1.0, 0.30, 0.24),
			50,
			1.55,
			1.35
		)
		y_cursor += 0.50
	elif disp.fall_damage > 0:
		FloatingText3D.spawn(
			_fx_root,
			world_pos + Vector3(0.0, y_cursor, 0.0),
			"高岗跌落(ΔH%d) -%d！" % [disp.fall_height_diff, disp.fall_damage],
			Color(1.0, 0.46, 0.22),
			46,
			1.45,
			1.25
		)
		y_cursor += 0.48

	if disp.applied_stun_turns > 0:
		FloatingText3D.spawn(
			_fx_root,
			world_pos + Vector3(0.0, y_cursor, 0.0),
			"★ 眩晕（%d 回合）" % disp.applied_stun_turns,
			Color(1.0, 0.88, 0.26),
			42,
			1.50,
			1.20
		)


func _enter_facing_select_phase() -> void:
	if _active_unit == null:
		return
	_phase = TurnPhase.FACING_SELECT
	_preview_facing = _active_unit.facing
	_hide_forecast()
	_refresh_action_overlays()
	_refresh_active_unit_panel()
	_refresh_tile_info_panel()


func _cancel_facing_select() -> void:
	_phase = TurnPhase.ACTION
	if _active_unit != null:
		var vis: UnitVisual = _unit_visuals.get(_active_unit.id, null) as UnitVisual
		if vis != null:
			vis.set_facing_preview(_active_unit.facing)
	_refresh_action_overlays()
	_refresh_active_unit_panel()


func _set_preview_facing(dir_index: int) -> void:
	var wrapped: int = posmod(dir_index, 6)
	_preview_facing = wrapped
	if _active_unit == null:
		return
	var vis: UnitVisual = _unit_visuals.get(_active_unit.id, null) as UnitVisual
	if vis != null:
		vis.set_facing_preview(wrapped)
	var tile: HexTileData = _map_data.get_tile(_active_unit.coord)
	if tile != null:
		_hex_grid_renderer.show_facing_compass(tile.get_world_center(), wrapped)
	_refresh_active_unit_panel()


func _update_facing_from_mouse() -> void:
	if _active_unit == null:
		return
	var cam: Camera3D = _tactical_camera.get_camera()
	var unit_tile: HexTileData = _map_data.get_tile(_active_unit.coord)
	if cam == null or unit_tile == null:
		return

	var center: Vector3 = unit_tile.get_world_center()
	var mouse_pos: Vector2 = get_viewport().get_mouse_position()
	var ray_origin: Vector3 = cam.project_ray_origin(mouse_pos)
	var ray_dir: Vector3 = cam.project_ray_normal(mouse_pos)
	var plane: Plane = Plane(Vector3.UP, center.y)
	var hit_variant: Variant = plane.intersects_ray(ray_origin, ray_dir)
	if hit_variant == null:
		return

	var hit_pos: Vector3 = hit_variant as Vector3
	var flat_vec: Vector2 = Vector2(hit_pos.x - center.x, hit_pos.z - center.z)
	if flat_vec.length_squared() < 0.04:
		return
	flat_vec = flat_vec.normalized()

	var best_dir: int = _preview_facing
	var best_dot: float = -2.0
	for i: int in range(6):
		var d3: Vector3 = HexMath.axial_to_world(HexMath.DIRECTIONS[i], 0)
		var d2: Vector2 = Vector2(d3.x, d3.z).normalized()
		var dot_val: float = flat_vec.dot(d2)
		if dot_val > best_dot:
			best_dot = dot_val
			best_dir = i

	if best_dir != _preview_facing:
		_set_preview_facing(best_dir)


func _confirm_facing_and_end_turn(chosen_dir: int) -> void:
	if _active_unit == null or _is_busy:
		return
	_active_unit.facing = posmod(chosen_dir, 6)
	var vis: UnitVisual = _unit_visuals.get(_active_unit.id, null) as UnitVisual
	if vis != null:
		vis.set_facing_preview(_active_unit.facing)

	_hex_grid_renderer.clear_facing_compass()
	_ctb.complete_active_turn()
	_begin_next_turn()


func _run_enemy_ai_turn(token: int) -> void:
	if _active_unit == null:
		return
	var acting_unit: UnitData = _active_unit

	await get_tree().create_timer(AI_THINK_DELAY).timeout
	if token != _ai_turn_token or _active_unit != acting_unit or not _auto_enemy_enabled or _phase == TurnPhase.BATTLE_OVER:
		return

	var target_coord: Vector2i = HexPathfinder.choose_ai_move(_map_data, acting_unit, _units, _reachable_entries, _skills, _combat_rules)
	if target_coord != acting_unit.coord and _reachable_entries.has(target_coord):
		var steps: Array[MoveStep] = HexPathfinder.reconstruct_path(_reachable_entries, target_coord)
		if not steps.is_empty():
			_hex_grid_renderer.show_path_preview(steps, _map_data)
			await get_tree().create_timer(0.26).timeout
			if token != _ai_turn_token or _active_unit != acting_unit or not _auto_enemy_enabled:
				_hex_grid_renderer.clear_path_preview()
				return
			await _execute_move_to(target_coord)

	if token != _ai_turn_token or _active_unit != acting_unit or not _auto_enemy_enabled or _phase == TurnPhase.BATTLE_OVER:
		return

	var best_skill: SkillData = null
	var best_target: UnitData = null
	var best_score: float = -INF

	for s_id: String in acting_unit.skill_ids:
		if not _skills.has(s_id):
			continue
		var cand_skill: SkillData = _skills[s_id] as SkillData
		var attackable: Array[UnitData] = CombatResolver.get_attackable_targets(_map_data, acting_unit, cand_skill, _units)
		for cand_target: UnitData in attackable:
			var preview: AttackResult = CombatResolver.preview_attack(_map_data, acting_unit, cand_target, cand_skill, _combat_rules, _units)
			var score: float = float(preview.total_damage)
			if preview.triggers_guard_break:
				score += 18.0
			if preview.displacement != null and preview.displacement.triggered:
				if preview.displacement.applied_stun_turns > 0:
					score += 24.0
				if preview.displacement.fall_damage > 0:
					score += 20.0
				if preview.displacement.hit_unit != null or preview.displacement.prop_broken:
					score += 16.0
			if preview.is_lethal:
				score += 60.0
			if score > best_score:
				best_score = score
				best_skill = cand_skill
				best_target = cand_target

	if best_skill != null and best_target != null:
		await get_tree().create_timer(0.24).timeout
		if token != _ai_turn_token or _active_unit != acting_unit or not _auto_enemy_enabled:
			return
		await _execute_attack(best_target, best_skill)

	if token != _ai_turn_token or _active_unit != acting_unit or not _auto_enemy_enabled or _phase == TurnPhase.BATTLE_OVER:
		return

	var best_facing: int = HexPathfinder.choose_ai_facing(acting_unit, _units)
	acting_unit.facing = best_facing
	var vis: UnitVisual = _unit_visuals.get(acting_unit.id, null) as UnitVisual
	if vis != null:
		vis.set_facing_preview(best_facing)

	await get_tree().create_timer(AI_POST_ACTION_DELAY).timeout
	if token != _ai_turn_token or _active_unit != acting_unit or not _auto_enemy_enabled or _phase == TurnPhase.BATTLE_OVER:
		return

	_ctb.complete_active_turn()
	_begin_next_turn()


func _check_battle_over() -> bool:
	var player_alive: int = 0
	var enemy_alive: int = 0
	for u: UnitData in _units:
		if not u.is_alive:
			continue
		if u.is_player():
			player_alive += 1
		else:
			enemy_alive += 1

	if player_alive == 0 or enemy_alive == 0:
		_phase = TurnPhase.BATTLE_OVER
		_battle_result_text = "【清溪破阵·大捷】敌军尽数击溃！" if enemy_alive == 0 else "【失利】请重整旗鼓再战！"
		_clear_turn_overlays()
		_hide_forecast()
		_refresh_ctb_bar()
		_refresh_active_unit_panel()
		_refresh_tile_info_panel()
		return true
	return false


# ==================== 顶层菜单中枢联动（角色 / 内功 / 任务 / 地图） ====================

func _toggle_menu_hub(tab_index: int) -> void:
	if _is_busy or _units.is_empty() or _menu_hub == null:
		return
	if _menu_hub.visible and _menu_hub.get_current_tab() == tab_index:
		_menu_hub.close_menu()
		return
	_menu_hub.open_tab(tab_index, _active_unit)


func _on_unit_loadout_changed(unit: UnitData) -> void:
	var vis: UnitVisual = _unit_visuals.get(unit.id, null) as UnitVisual
	if vis != null:
		vis.refresh_status_display()

	_refresh_ctb_bar()
	_refresh_active_unit_panel()
	_refresh_tile_info_panel()
	if _active_unit != null and unit.id == _active_unit.id:
		_refresh_action_overlays()


# ==================== 按钮与悬停交互 ====================

func _on_skill_button_pressed(skill_idx: int) -> void:
	if _is_busy or not _can_player_control_active_unit() or _active_unit == null or _active_unit.has_acted_this_turn:
		return
	if _phase == TurnPhase.FACING_SELECT:
		return
	if skill_idx >= _active_unit.skill_ids.size():
		return

	if _phase == TurnPhase.ATTACK_SELECT and _selected_skill_index == skill_idx:
		_phase = TurnPhase.ACTION
	else:
		_selected_skill_index = skill_idx
		_phase = TurnPhase.ATTACK_SELECT

	_refresh_action_overlays()
	_refresh_active_unit_panel()


func _on_end_turn_pressed() -> void:
	if _is_busy or not _can_player_control_active_unit() or _active_unit == null:
		return
	if _phase == TurnPhase.FACING_SELECT:
		_confirm_facing_and_end_turn(_preview_facing)
	else:
		_enter_facing_select_phase()


func _on_undo_move_pressed() -> void:
	if _is_busy or _active_unit == null or not _active_unit.has_moved_this_turn or _active_unit.has_acted_this_turn:
		return
	if not _can_player_control_active_unit():
		return

	_active_unit.coord = _turn_start_coord
	_active_unit.facing = _turn_start_facing
	_active_unit.has_moved_this_turn = false
	_active_unit.remaining_move = _active_unit.move_range
	_phase = TurnPhase.ACTION

	var vis: UnitVisual = _unit_visuals.get(_active_unit.id, null) as UnitVisual
	if vis != null:
		vis.snap_to_unit_state(_map_data)

	_refresh_action_overlays()
	_refresh_active_unit_panel()
	_refresh_tile_info_panel()


func _on_focus_unit_pressed() -> void:
	if _active_unit == null or _map_data == null:
		return
	var tile: HexTileData = _map_data.get_tile(_active_unit.coord)
	if tile != null:
		_tactical_camera.focus_on_point(tile.get_world_center())


func _on_restart_pressed() -> void:
	if _is_busy:
		return
	_restart_battle_state(false)


func _on_auto_enemy_btn_pressed() -> void:
	_auto_enemy_enabled = not _auto_enemy_enabled
	_hud.set_auto_ai(_auto_enemy_enabled)
	if _active_unit == null or _active_unit.is_player() or _phase == TurnPhase.BATTLE_OVER:
		return
	if _auto_enemy_enabled and not _is_busy:
		_ai_turn_token += 1
		_run_enemy_ai_turn(_ai_turn_token)
	elif not _auto_enemy_enabled:
		_ai_turn_token += 1
		_refresh_action_overlays()
		_refresh_active_unit_panel()


func _update_mouse_hover() -> void:
	var cam: Camera3D = _tactical_camera.get_camera()
	if cam == null:
		return

	var mouse_pos: Vector2 = get_viewport().get_mouse_position()
	var ray_origin: Vector3 = cam.project_ray_origin(mouse_pos)
	var ray_end: Vector3 = ray_origin + cam.project_ray_normal(mouse_pos) * RAY_LENGTH

	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ray_origin, ray_end)
	query.collision_mask = 1
	query.collide_with_areas = false
	query.collide_with_bodies = true

	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var result: Dictionary = space_state.intersect_ray(query)

	var next_tile: HexTileData = null
	if not result.is_empty():
		var collider_variant: Variant = result.get("collider", null)
		if collider_variant is Node:
			var collider_node: Node = collider_variant as Node
			if collider_node.has_meta(HexGridRenderer.META_HEX_COORD):
				var coord: Vector2i = collider_node.get_meta(HexGridRenderer.META_HEX_COORD) as Vector2i
				next_tile = _map_data.get_tile(coord)

	if next_tile == _hovered_tile:
		return

	_hovered_tile = next_tile
	if _hovered_tile != null:
		_hex_grid_renderer.set_hovered_coord(_hovered_tile.coord)
	else:
		_hex_grid_renderer.clear_hover()

	_update_hover_feedback()
	_refresh_tile_info_panel()


func _update_hover_feedback() -> void:
	_hex_grid_renderer.clear_path_preview()
	_hex_grid_renderer.clear_displacement_preview()
	_hide_forecast()

	if _is_busy or not _can_player_control_active_unit() or _active_unit == null or _hovered_tile == null:
		return

	var skill: SkillData = _get_active_skill(_active_unit)

	if not _active_unit.has_acted_this_turn:
		var target_unit: UnitData = _find_attackable_target_at(_hovered_tile.coord)
		if target_unit != null:
			var preview: AttackResult = CombatResolver.preview_attack(_map_data, _active_unit, target_unit, skill, _combat_rules, _units)
			_show_forecast_panel(target_unit, preview)
			if preview.displacement != null and preview.displacement.triggered:
				_hex_grid_renderer.show_displacement_preview(preview.displacement, _map_data)
			return

	var show_obj_preview: bool = false
	if not _active_unit.has_acted_this_turn and _destructible_coords.has(_hovered_tile.coord):
		if _phase == TurnPhase.ATTACK_SELECT or _map_data.get_prop_at(_hovered_tile.coord) != null:
			show_obj_preview = true

	if show_obj_preview:
		var obj_res: ObjectAttackResult = CombatResolver.preview_object_attack(
			_map_data,
			_active_unit,
			_hovered_tile.coord,
			skill,
			_units,
			_combat_rules
		)
		_show_object_forecast_panel(obj_res)
		if obj_res.will_destroy and not obj_res.effect_coords.is_empty():
			_hex_grid_renderer.show_effect_area_preview(obj_res.effect_coords, _map_data)
		return

	if _phase == TurnPhase.ACTION and _active_unit.remaining_move > 0:
		if _reachable_entries.has(_hovered_tile.coord):
			var entry: ReachableTileEntry = _reachable_entries[_hovered_tile.coord] as ReachableTileEntry
			if entry != null and entry.can_stop:
				var steps: Array[MoveStep] = HexPathfinder.reconstruct_path(_reachable_entries, _hovered_tile.coord)
				_hex_grid_renderer.show_path_preview(steps, _map_data)


func _show_forecast_panel(defender: UnitData, res: AttackResult) -> void:
	_forecast_active = true
	var lethal_tag: String = "  [color=#ff6e5e]致命[/color]" if res.is_lethal else ""
	var break_tag: String = "  [color=#f5d26a]破防[/color]" if res.triggers_guard_break else ""
	var disp_line: String = ""
	if res.displacement != null and res.displacement.triggered:
		disp_line = "\n[color=#ffbf73]%s[/color]" % ("、".join(res.displacement.summary_tags) if not res.displacement.summary_tags.is_empty() else "受阻无法位移")
	var dmg_text: String = "-%d" % res.total_damage
	if res.displacement != null and res.displacement.get_extra_damage() > 0:
		dmg_text = "-%d（招式 %d + 地形 %d）" % [res.total_damage, res.final_damage, res.displacement.get_extra_damage()]

	var bb: String = "[color=#ffd984]%s[/color] · %s%s%s\n气血 [color=#ff8a76]%s[/color]   护体 [color=#86dcef]-%d[/color]%s" % [
		res.aspect_label,
		res.elevation_label,
		break_tag,
		lethal_tag,
		dmg_text,
		res.guard_damage,
		disp_line,
	]
	_hud.show_target(defender, {
		"hp_after": maxi(0, defender.hp - res.total_damage),
		"guard_after": res.guard_after,
		"title": "%s  ▶  左键出招" % res.skill_name,
		"title_color": res.aspect_color,
		"bbcode": bb,
	})


func _show_object_forecast_panel(obj_res: ObjectAttackResult) -> void:
	_forecast_active = true
	var state_tag: String = "[color=#ffd268]一击破坏[/color]" if obj_res.will_destroy else "削减耐久"
	var splash_names: PackedStringArray = PackedStringArray()
	for eff: Dictionary in obj_res.affected_units:
		var u: UnitData = eff["unit"] as UnitData
		splash_names.append("%s -%d" % [u.display_name, int(eff["damage"])])
	var splash_line: String = "\n波及：%s" % "、".join(splash_names) if not splash_names.is_empty() else ""
	var bb: String = "耐久 %d → %d   %s\n%s%s" % [obj_res.hp_before, obj_res.hp_after, state_tag, obj_res.destroy_summary, splash_line]
	_hud.show_object_forecast("%s  ▶  左键破坏" % obj_res.skill_name, obj_res.target_name, bb)


func _get_unit_at_coord(coord: Vector2i) -> UnitData:
	for unit: UnitData in _units:
		if unit.is_alive and unit.coord == coord:
			return unit
	return null


func _refresh_ctb_bar() -> void:
	_hud.set_stage(_map_data.display_name if _map_data != null else "", _build_map_summary_text())
	var order: Array[Dictionary] = _ctb.preview_turn_order(8)
	var entries: Array[Dictionary] = []
	for i: int in range(order.size()):
		var item: Dictionary = order[i]
		entries.append({
			"unit": item["unit"],
			"is_active": (i == 0) and bool(item["is_active"]) and _phase != TurnPhase.BATTLE_OVER,
		})
	_hud.set_turn_order(entries)


func _refresh_active_unit_panel() -> void:
	if _phase == TurnPhase.BATTLE_OVER:
		_hud.set_phase_hint(_battle_result_text, Color(1.0, 0.88, 0.50))
		_hud.set_commands({"controllable": false, "enemy_text": "点击右上「重开」再战"})
		return
	if _active_unit == null:
		return

	var tile: HexTileData = _map_data.get_tile(_active_unit.coord)
	var h_val: int = tile.height if tile != null else 0
	var main_art: InnerArtData = _inner_arts.get(_active_unit.main_inner_art_id, null) as InnerArtData
	var main_art_name: String = main_art.display_name if main_art != null else "无内功"
	var meta: String = "攻 %d  防 %d  速 %d  ·  高度 H%d  ·  朝%s" % [
		_active_unit.atk, _active_unit.def, _active_unit.speed, h_val, _active_unit.get_facing_name(),
	]
	_hud.set_active_unit(_active_unit, meta, main_art_name)

	var controllable: bool = _can_player_control_active_unit() and not _is_busy and not _active_unit.is_stunned()
	var active_skill: SkillData = _get_active_skill(_active_unit)
	var end_text: String = "定向待命"
	if _active_unit.is_stunned():
		_hud.set_phase_hint("%s 眩晕受创，跳过本回合" % _active_unit.display_name, Color(1.0, 0.86, 0.36))
	elif not _active_unit.is_player() and _auto_enemy_enabled:
		_hud.set_phase_hint("敌方回合 · %s 伺机出招" % _active_unit.display_name, Color(1.0, 0.74, 0.66))
	elif _phase == TurnPhase.FACING_SELECT:
		var dname: String = HexMath.DIRECTION_NAMES[posmod(_preview_facing, 6)]
		_hud.set_phase_hint("选择朝向：%s  （移动鼠标选向，左键或 Enter 确认）" % dname, Color(1.0, 0.90, 0.50))
		end_text = "确认朝向 · %s" % dname
	elif _phase == TurnPhase.ATTACK_SELECT:
		_hud.set_phase_hint("施展「%s」：点击红格攻敌，琥珀格拆景" % active_skill.display_name, Color(1.0, 0.78, 0.48))
	elif _active_unit.has_acted_this_turn and _active_unit.remaining_move > 0:
		_hud.set_phase_hint("踏雪无痕：还可游击走位 %d 格" % _active_unit.remaining_move, Color(0.62, 0.94, 0.96))
	else:
		_hud.set_phase_hint("%s 行动中 · 左键走位，[1][2] 出招，右键拖拽旋转视角" % _active_unit.display_name, Color(0.97, 0.93, 0.84))

	var skills: Array = []
	for i: int in range(mini(2, _active_unit.skill_ids.size())):
		skills.append(_get_unit_skill_by_index(_active_unit, i))
	var can_attack: bool = controllable and not _active_unit.has_acted_this_turn and _phase != TurnPhase.FACING_SELECT
	_hud.set_commands({
		"controllable": controllable,
		"enemy_text": "敌方行动中…" if not _active_unit.is_player() else "眩晕中…",
		"skills": skills,
		"selected": _selected_skill_index if _phase == TurnPhase.ATTACK_SELECT else -1,
		"can_attack": can_attack,
		"can_undo": controllable and _active_unit.has_moved_this_turn and not _active_unit.has_acted_this_turn,
		"can_end": controllable,
		"end_text": end_text,
		"move_text": "◈ 机动  %d / %d" % [_active_unit.remaining_move, _active_unit.move_range],
	})
	_hud.set_menus_enabled(not _is_busy)


func _build_map_summary_text() -> String:
	var alive_allies: int = 0
	var alive_enemies: int = 0
	for u: UnitData in _units:
		if not u.is_alive:
			continue
		if u.is_player():
			alive_allies += 1
		else:
			alive_enemies += 1
	if _units.is_empty():
		return ""
	return "第 %d 合  ·  我方 %d  敌方 %d" % [_ctb.get_turn_counter(), alive_allies, alive_enemies]


func _refresh_tile_info_panel() -> void:
	var active_tile: HexTileData = _hovered_tile if _hovered_tile != null else _selected_tile
	if active_tile == null:
		_hud.set_tile_info("")
		if not _forecast_active:
			_hud.hide_target()
		return

	var parts: PackedStringArray = PackedStringArray()
	parts.append("%s · H%d" % [active_tile.get_display_name(), active_tile.height])
	if active_tile.is_destructible():
		parts.append("耐久 %d/%d" % [active_tile.hp, active_tile.max_hp])
	var prop: MapPropData = _map_data.get_prop_at(active_tile.coord)
	if prop != null:
		parts.append("%s 耐久 %d/%d" % [prop.get_display_name(), prop.hp, prop.max_hp])

	if _hovered_tile != null and _phase == TurnPhase.ACTION and _can_player_control_active_unit() and _active_unit != null and _active_unit.remaining_move > 0:
		if _reachable_entries.has(_hovered_tile.coord):
			var entry: ReachableTileEntry = _reachable_entries[_hovered_tile.coord] as ReachableTileEntry
			if entry != null and entry.can_stop:
				var steps: Array[MoveStep] = HexPathfinder.reconstruct_path(_reachable_entries, _hovered_tile.coord)
				var qg: bool = false
				for s: MoveStep in steps:
					if s.is_qinggong_leap:
						qg = true
				parts.append("移动消耗 %d%s" % [entry.cost, " · 轻功" if qg else ""])
	_hud.set_tile_info("  ·  ".join(parts))

	if not _forecast_active:
		var standing_unit: UnitData = _get_unit_at_coord(active_tile.coord)
		if standing_unit != null and (_active_unit == null or standing_unit.id != _active_unit.id):
			_hud.show_target(standing_unit, {})
		else:
			_hud.hide_target()
