class_name CtbTimeline
extends RefCounted

## 基于个人速度的行动条（Charge Time Battle，CTB）纯逻辑控制器。
## 行动值达到 ACTION_THRESHOLD（100.0）时立即获得出手权。

const ACTION_THRESHOLD: float = 100.0

var _units: Array[UnitData] = []
var _active_unit: UnitData = null
var _turn_counter: int = 0


func initialize(units: Array[UnitData]) -> void:
	_units = units.duplicate()
	_active_unit = null
	_turn_counter = 0
	for unit: UnitData in _units:
		unit.ct_value = 0.0
		unit.has_moved_this_turn = false
		unit.has_acted_this_turn = false
		unit.remaining_move = unit.move_range


func get_active_unit() -> UnitData:
	return _active_unit


func get_turn_counter() -> int:
	return _turn_counter


func advance_to_next_actor() -> UnitData:
	var alive_units: Array[UnitData] = _get_alive_units()
	if alive_units.is_empty():
		_active_unit = null
		return null

	var min_dt: float = INF
	for unit: UnitData in alive_units:
		var remaining: float = maxf(0.0, ACTION_THRESHOLD - unit.ct_value)
		var dt: float = remaining / float(maxi(1, unit.speed))
		if dt < min_dt:
			min_dt = dt

	for unit: UnitData in alive_units:
		unit.ct_value += min_dt * float(maxi(1, unit.speed))

	var winner: UnitData = _pick_ready_unit(alive_units)
	if winner != null:
		winner.ct_value = maxf(winner.ct_value, ACTION_THRESHOLD)
		winner.has_moved_this_turn = false
		winner.has_acted_this_turn = false
		winner.remaining_move = winner.move_range
		_turn_counter += 1
	_active_unit = winner
	return winner


func complete_active_turn(ct_cost: float = ACTION_THRESHOLD) -> void:
	if _active_unit == null:
		return
	_active_unit.ct_value = maxf(0.0, _active_unit.ct_value - ct_cost)
	_active_unit.has_moved_this_turn = false
	_active_unit.has_acted_this_turn = false
	_active_unit.remaining_move = _active_unit.move_range
	_active_unit = null


## 无副作用地推演未来 count 个出手顺位，用于 HUD 行动条预览。
func preview_turn_order(count: int = 8) -> Array[Dictionary]:
	var preview: Array[Dictionary] = []
	var alive_units: Array[UnitData] = _get_alive_units()
	if alive_units.is_empty() or count <= 0:
		return preview

	var sim_ct: Dictionary = {}
	for unit: UnitData in alive_units:
		sim_ct[unit.id] = unit.ct_value

	# 如果当前已有正在行动的单位，将其排在第一位，随后推演扣除本次 CT 后的后续顺位
	if _active_unit != null and _active_unit.is_alive:
		preview.append({
			"unit": _active_unit,
			"is_active": true,
			"ct_percent": 100,
		})
		sim_ct[_active_unit.id] = maxf(0.0, float(sim_ct[_active_unit.id]) - ACTION_THRESHOLD)

	while preview.size() < count:
		var min_dt: float = INF
		for unit: UnitData in alive_units:
			var cur_ct: float = float(sim_ct[unit.id])
			var dt: float = maxf(0.0, ACTION_THRESHOLD - cur_ct) / float(maxi(1, unit.speed))
			if dt < min_dt:
				min_dt = dt

		for unit: UnitData in alive_units:
			sim_ct[unit.id] = float(sim_ct[unit.id]) + min_dt * float(maxi(1, unit.speed))

		var chosen: UnitData = _pick_ready_unit_from_sim(alive_units, sim_ct)
		if chosen == null:
			break

		preview.append({
			"unit": chosen,
			"is_active": false,
			"ct_percent": mini(100, int(roundf(chosen.ct_value))),
		})
		sim_ct[chosen.id] = maxf(0.0, float(sim_ct[chosen.id]) - ACTION_THRESHOLD)

	return preview


func _get_alive_units() -> Array[UnitData]:
	var alive: Array[UnitData] = []
	for unit: UnitData in _units:
		if unit.is_alive:
			alive.append(unit)
	return alive


func _pick_ready_unit(alive_units: Array[UnitData]) -> UnitData:
	var best: UnitData = null
	for unit: UnitData in alive_units:
		if best == null or _is_higher_priority(unit, unit.ct_value, best, best.ct_value):
			best = unit
	return best


func _pick_ready_unit_from_sim(alive_units: Array[UnitData], sim_ct: Dictionary) -> UnitData:
	var best: UnitData = null
	var best_ct: float = -1.0
	for unit: UnitData in alive_units:
		var u_ct: float = float(sim_ct[unit.id])
		if best == null or _is_higher_priority(unit, u_ct, best, best_ct):
			best = unit
			best_ct = u_ct
	return best


func _is_higher_priority(a: UnitData, a_ct: float, b: UnitData, b_ct: float) -> bool:
	if not is_equal_approx(a_ct, b_ct):
		return a_ct > b_ct
	if a.speed != b.speed:
		return a.speed > b.speed
	if a.is_player() != b.is_player():
		return a.is_player()
	return a.id < b.id
