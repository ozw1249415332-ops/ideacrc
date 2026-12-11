class_name TerrainFieldBuilder
extends RefCounted

## 连续起伏地表构建器（表现层）。
## 将六边形逻辑格（高度 / 地形）转换为一整张连续 3D 地形网格 + 一整张连续河面网格：
## - 同类相邻且高差 ≤ 1 级的格子之间自然过渡为缓坡（草坡、河岸、跌水），高差大或岩墙处保持陡峭断崖；
## - 每格中心区域严格保持逻辑高度，保证角色站位、寻路与高低差判定零偏差；
## - 地图外围自动延伸出山林地貌（上游抬升、下游渐低），河流顺势从山上流入、流出棋盘。

const CLASS_LAND: int = 0
const CLASS_WATER: int = 1
const CLASS_ROCK: int = 2

const STEP: float = 0.22
const MARGIN: float = 5.5
const WATER_SURFACE_DROP: float = 0.06
const SKIRT_Y: float = -1.7
const SQRT3: float = 1.7320508075688772

var _map: HexMapData = null
var _hex_bed: Dictionary = {}
var _hex_water: Dictionary = {}
var _hex_class: Dictionary = {}
var _hex_dirt: Dictionary = {}
var _hex_rock: Dictionary = {}
var _hex_outside: Dictionary = {}

var _noise: FastNoiseLite = null
var _detail_noise: FastNoiseLite = null
var _warp_noise: FastNoiseLite = null
var _offsets: PackedVector2Array = PackedVector2Array()
var _water_offsets: PackedVector2Array = PackedVector2Array()

var _x0: float = 0.0
var _z0: float = 0.0
var _nx: int = 0
var _nz: int = 0
var _bounds_min: Vector2 = Vector2.ZERO
var _bounds_max: Vector2 = Vector2.ZERO
var _map_top_z: float = 0.0

var _heights: PackedFloat32Array = PackedFloat32Array()
var _water_heights: PackedFloat32Array = PackedFloat32Array()
var _water_flag: PackedByteArray = PackedByteArray()
var _own_class: PackedByteArray = PackedByteArray()
var _own_outside: PackedByteArray = PackedByteArray()
var _dirt_w: PackedFloat32Array = PackedFloat32Array()
var _rock_w: PackedFloat32Array = PackedFloat32Array()
var _fade_w: PackedFloat32Array = PackedFloat32Array()


func build(map_data: HexMapData) -> void:
	_map = map_data
	_hex_bed.clear()
	_hex_water.clear()
	_hex_class.clear()
	_hex_dirt.clear()
	_hex_rock.clear()
	_hex_outside.clear()

	_noise = FastNoiseLite.new()
	_noise.seed = 1337
	_noise.frequency = 0.32
	_detail_noise = FastNoiseLite.new()
	_detail_noise.seed = 4242
	_detail_noise.frequency = 1.4
	_warp_noise = FastNoiseLite.new()
	_warp_noise.seed = 9091
	_warp_noise.frequency = 0.85

	for tile: HexTileData in map_data.get_all_tiles():
		_register_map_tile(tile)

	var b: AABB = map_data.get_world_bounds()
	_bounds_min = Vector2(b.position.x, b.position.z)
	_bounds_max = Vector2(b.end.x, b.end.z)
	_map_top_z = b.position.z + HexMath.HEX_RADIUS * 0.9
	_x0 = _bounds_min.x - MARGIN
	_z0 = _bounds_min.y - MARGIN
	_nx = int(ceil((b.size.x + MARGIN * 2.0) / STEP)) + 1
	_nz = int(ceil((b.size.z + MARGIN * 2.0) / STEP)) + 1

	_offsets = PackedVector2Array()
	_offsets.append(Vector2.ZERO)
	for k: int in range(6):
		var a_out: float = deg_to_rad(60.0 * float(k))
		_offsets.append(Vector2(cos(a_out), sin(a_out)) * 0.42)
		var a_in: float = deg_to_rad(60.0 * float(k) + 30.0)
		_offsets.append(Vector2(cos(a_in), sin(a_in)) * 0.22)

	# 水面采样半径更大：河面先铺满到岸边外侧，再由地形自然遮挡出弯曲的水岸线
	_water_offsets = _offsets.duplicate()
	for k2: int in range(8):
		var a2: float = TAU * float(k2) / 8.0
		_water_offsets.append(Vector2(cos(a2), sin(a2)) * 0.80)
		_water_offsets.append(Vector2(cos(a2 + 0.39), sin(a2 + 0.39)) * 1.15)

	_sample_all()


func get_grid_origin() -> Vector2:
	return Vector2(_x0, _z0)


func _register_map_tile(tile: HexTileData) -> void:
	var c: Vector2i = tile.coord
	var surf: float = tile.get_surface_y()
	var td: TerrainDefinition = tile.terrain_def
	var cls: int = CLASS_LAND
	if td != null and td.is_water:
		cls = CLASS_WATER
	elif not tile.is_walkable():
		cls = CLASS_ROCK

	_hex_class[c] = cls
	if cls == CLASS_WATER:
		var depth: float = maxf(0.15, td.water_depth)
		_hex_water[c] = surf - WATER_SURFACE_DROP
		_hex_bed[c] = surf - depth - 0.32
	else:
		_hex_bed[c] = surf

	_hex_dirt[c] = 1.0 if tile.terrain_type == "dirt_trail" else 0.0
	var rock: float = 0.0
	if cls == CLASS_ROCK:
		rock = 1.0
	elif tile.terrain_type == "rubble":
		rock = 0.85
	elif cls == CLASS_WATER:
		rock = 0.7
	_hex_rock[c] = rock
	_hex_outside[c] = 0


func _axial_of(x: float, z: float) -> Vector2i:
	var fq: float = SQRT3 / 3.0 * x - z / 3.0
	var fr: float = 2.0 / 3.0 * z
	var fs: float = -fq - fr
	var rq: float = roundf(fq)
	var rr: float = roundf(fr)
	var rs: float = roundf(fs)
	var dq: float = absf(rq - fq)
	var dr: float = absf(rr - fr)
	var ds: float = absf(rs - fs)
	if dq > dr and dq > ds:
		rq = -rr - rs
	elif dr > ds:
		rr = -rq - rs
	return Vector2i(int(rq), int(rr))


func _axial_center(c: Vector2i) -> Vector2:
	return Vector2(SQRT3 * (float(c.x) + float(c.y) * 0.5), 1.5 * float(c.y))


func _ring(c: Vector2i, k: int) -> Array[Vector2i]:
	var res: Array[Vector2i] = []
	var h: Vector2i = c + HexMath.DIRECTIONS[4] * k
	for i: int in range(6):
		for _j: int in range(k):
			res.append(h)
			h = h + HexMath.DIRECTIONS[i]
	return res


func _ensure_hex(c: Vector2i) -> void:
	if _hex_class.has(c):
		return
	var best: HexTileData = null
	var best_k: int = 0
	for k: int in range(1, 10):
		for rc: Vector2i in _ring(c, k):
			var t: HexTileData = _map.get_tile(rc)
			if t != null:
				best = t
				break
		if best != null:
			best_k = k
			break

	if best == null:
		_hex_class[c] = CLASS_LAND
		_hex_bed[c] = SKIRT_Y
		_hex_dirt[c] = 0.0
		_hex_rock[c] = 0.0
		_hex_outside[c] = 9
		return

	var base_c: Vector2i = best.coord
	var cls_b: int = int(_hex_class[base_c])
	var center: Vector2 = _axial_center(c)
	var rise: float = 0.30 * float(best_k) if center.y < _map_top_z else -0.22 * float(best_k)
	var off: float = rise + _noise.get_noise_2d(center.x, center.y) * 0.35

	if cls_b == CLASS_WATER:
		_hex_class[c] = CLASS_WATER
		_hex_water[c] = float(_hex_water[base_c]) + off
		_hex_bed[c] = float(_hex_bed[base_c]) + off
		_hex_rock[c] = 0.7
	else:
		_hex_class[c] = CLASS_LAND
		_hex_bed[c] = float(_hex_bed[base_c]) + off + (0.25 if cls_b == CLASS_ROCK else 0.0)
		_hex_rock[c] = 0.55 if cls_b == CLASS_ROCK else 0.0
	_hex_dirt[c] = float(_hex_dirt[base_c]) * maxf(0.0, 1.0 - 0.3 * float(best_k))
	_hex_outside[c] = best_k


func _compat(ca: int, cb: int, ba: float, bb: float) -> bool:
	if ca == CLASS_ROCK or cb == CLASS_ROCK:
		return false
	var dh: float = absf(ba - bb)
	if ca == CLASS_LAND and cb == CLASS_LAND:
		return dh <= 0.5
	if ca == CLASS_WATER and cb == CLASS_WATER:
		return dh <= 1.0
	return dh <= 0.8


func _dist_outside_bounds(x: float, z: float) -> float:
	var dx: float = maxf(maxf(_bounds_min.x - x, 0.0), x - _bounds_max.x)
	var dz: float = maxf(maxf(_bounds_min.y - z, 0.0), z - _bounds_max.y)
	return sqrt(dx * dx + dz * dz)


func _sample_all() -> void:
	var total: int = _nx * _nz
	_heights.resize(total)
	_water_heights.resize(total)
	_water_flag.resize(total)
	_own_class.resize(total)
	_own_outside.resize(total)
	_dirt_w.resize(total)
	_rock_w.resize(total)
	_fade_w.resize(total)

	var n_off: float = float(_offsets.size())
	for j: int in range(_nz):
		var z: float = _z0 + float(j) * STEP
		for i: int in range(_nx):
			var x: float = _x0 + float(i) * STEP
			var idx: int = j * _nx + i

			# 域扭曲：让土路边缘、河岸、崖线不再沿六边形直边，而是自然蝵蜒（幅度小于格心半径，站位不受影响）
			var wx: float = x + _warp_noise.get_noise_2d(x, z) * 0.34
			var wz: float = z + _warp_noise.get_noise_2d(x + 71.3, z - 33.7) * 0.34

			var own: Vector2i = _axial_of(wx, wz)
			_ensure_hex(own)
			var own_cls: int = int(_hex_class[own])
			var own_bed: float = float(_hex_bed[own])
			var own_water: float = float(_hex_water.get(own, own_bed))

			var sum: float = 0.0
			var cnt: float = 0.0
			var dsum: float = 0.0
			var rsum: float = 0.0
			var wsum: float = 0.0
			var wcnt: float = 0.0

			for o: Vector2 in _offsets:
				var hc: Vector2i = _axial_of(wx + o.x, wz + o.y)
				_ensure_hex(hc)
				var hcls: int = int(_hex_class[hc])
				var hb: float = float(_hex_bed[hc])
				dsum += float(_hex_dirt[hc])
				rsum += float(_hex_rock[hc])
				if hc == own or _compat(own_cls, hcls, own_bed, hb):
					sum += hb
					cnt += 1.0

			for wo: Vector2 in _water_offsets:
				var whc: Vector2i = _axial_of(wx + wo.x, wz + wo.y)
				_ensure_hex(whc)
				if int(_hex_class[whc]) == CLASS_WATER:
					var wl: float = float(_hex_water[whc])
					if (own_cls == CLASS_WATER and absf(wl - own_water) <= 1.0) or (own_cls != CLASS_WATER and wl <= own_bed + 0.01):
						var ww: float = 1.0 / (0.3 + wo.length())
						wsum += wl * ww
						wcnt += ww

			var h: float = sum / maxf(1.0, cnt)
			var outside_k: int = int(_hex_outside[own])
			var dist_c: float = Vector2(x, z).distance_to(_axial_center(own))
			var amp: float = 0.0
			if outside_k > 0:
				amp = 0.26
			elif own_cls == CLASS_WATER:
				amp = 0.04
			else:
				amp = 0.05 * smoothstep(0.42, 0.86, dist_c)
			h += _detail_noise.get_noise_2d(x, z) * amp

			var fade: float = smoothstep(MARGIN - 2.4, MARGIN - 0.3, _dist_outside_bounds(x, z))
			h = lerpf(h, SKIRT_Y, fade)
			if i == 0 or j == 0 or i == _nx - 1 or j == _nz - 1:
				h = SKIRT_Y
				fade = 1.0

			_heights[idx] = h
			_fade_w[idx] = fade
			_own_class[idx] = own_cls
			_own_outside[idx] = mini(outside_k, 255)
			_dirt_w[idx] = dsum / n_off
			_rock_w[idx] = rsum / n_off

			if wcnt > 0.0 and fade < 0.98:
				_water_flag[idx] = 1
				_water_heights[idx] = lerpf(wsum / wcnt, SKIRT_Y - 0.3, fade)
			else:
				_water_flag[idx] = 0
				_water_heights[idx] = h - 0.25


func _h_at(i: int, j: int) -> float:
	var ci: int = clampi(i, 0, _nx - 1)
	var cj: int = clampi(j, 0, _nz - 1)
	return _heights[cj * _nx + ci]


func _wh_at(i: int, j: int) -> float:
	var ci: int = clampi(i, 0, _nx - 1)
	var cj: int = clampi(j, 0, _nz - 1)
	return _water_heights[cj * _nx + ci]


func sample_height(x: float, z: float) -> float:
	var fx: float = (x - _x0) / STEP
	var fz: float = (z - _z0) / STEP
	var i0: int = int(floor(fx))
	var j0: int = int(floor(fz))
	var tx: float = fx - float(i0)
	var tz: float = fz - float(j0)
	var a: float = lerpf(_h_at(i0, j0), _h_at(i0 + 1, j0), tx)
	var b: float = lerpf(_h_at(i0, j0 + 1), _h_at(i0 + 1, j0 + 1), tx)
	return lerpf(a, b, tz)


func sample_normal(x: float, z: float) -> Vector3:
	var hl: float = sample_height(x - STEP, z)
	var hr: float = sample_height(x + STEP, z)
	var hd: float = sample_height(x, z - STEP)
	var hu: float = sample_height(x, z + STEP)
	return Vector3(hl - hr, 2.0 * STEP, hd - hu).normalized()


func _grid_index_near(x: float, z: float) -> int:
	var i: int = clampi(int(roundf((x - _x0) / STEP)), 0, _nx - 1)
	var j: int = clampi(int(roundf((z - _z0) / STEP)), 0, _nz - 1)
	return j * _nx + i


func is_water_at(x: float, z: float) -> bool:
	return _water_flag[_grid_index_near(x, z)] == 1


func sample_water_height(x: float, z: float) -> float:
	return _water_heights[_grid_index_near(x, z)]


## 探索模式可活动范围：远离外缘裙边的地带。
func is_inside_play_area(x: float, z: float) -> bool:
	if x < _x0 or z < _z0 or x > _x0 + float(_nx - 1) * STEP or z > _z0 + float(_nz - 1) * STEP:
		return false
	return _fade_w[_grid_index_near(x, z)] < 0.12


func build_terrain_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	var indices: PackedInt32Array = PackedInt32Array()
	verts.resize(_nx * _nz)
	normals.resize(_nx * _nz)
	colors.resize(_nx * _nz)

	for j: int in range(_nz):
		for i: int in range(_nx):
			var idx: int = j * _nx + i
			var h: float = _heights[idx]
			verts[idx] = Vector3(_x0 + float(i) * STEP, h, _z0 + float(j) * STEP)
			normals[idx] = Vector3(_h_at(i - 1, j) - _h_at(i + 1, j), 2.0 * STEP, _h_at(i, j - 1) - _h_at(i, j + 1)).normalized()
			var hmax: float = maxf(maxf(_h_at(i - 2, j), _h_at(i + 2, j)), maxf(_h_at(i, j - 2), _h_at(i, j + 2)))
			var cavity: float = clampf((hmax - h - 0.12) / 0.7, 0.0, 1.0)
			colors[idx] = Color(_dirt_w[idx], _rock_w[idx], cavity, 1.0)

	for j: int in range(_nz - 1):
		for i: int in range(_nx - 1):
			var v00: int = j * _nx + i
			var v10: int = v00 + 1
			var v01: int = v00 + _nx
			var v11: int = v01 + 1
			indices.append(v00)
			indices.append(v10)
			indices.append(v01)
			indices.append(v10)
			indices.append(v11)
			indices.append(v01)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func build_water_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var indices: PackedInt32Array = PackedInt32Array()
	verts.resize(_nx * _nz)
	normals.resize(_nx * _nz)

	for j: int in range(_nz):
		for i: int in range(_nx):
			var idx: int = j * _nx + i
			verts[idx] = Vector3(_x0 + float(i) * STEP, _water_heights[idx], _z0 + float(j) * STEP)
			normals[idx] = Vector3(_wh_at(i - 1, j) - _wh_at(i + 1, j), 2.0 * STEP, _wh_at(i, j - 1) - _wh_at(i, j + 1)).normalized()

	for j: int in range(_nz - 1):
		for i: int in range(_nx - 1):
			var v00: int = j * _nx + i
			var v10: int = v00 + 1
			var v01: int = v00 + _nx
			var v11: int = v01 + 1
			if _water_flag[v00] + _water_flag[v10] + _water_flag[v01] + _water_flag[v11] == 0:
				continue
			indices.append(v00)
			indices.append(v10)
			indices.append(v01)
			indices.append(v10)
			indices.append(v11)
			indices.append(v01)

	if indices.is_empty():
		return null

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## 草叶簇实例变换：仅放在平缓草地（含地图外围山坡），避开土路、岩石与水面。
func get_grass_transforms(rng: RandomNumberGenerator, spacing: float) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	var x: float = _x0 + spacing
	while x < _x0 + float(_nx - 1) * STEP - spacing:
		var z: float = _z0 + spacing
		while z < _z0 + float(_nz - 1) * STEP - spacing:
			var px: float = x + rng.randf_range(-0.45, 0.45) * spacing
			var pz: float = z + rng.randf_range(-0.45, 0.45) * spacing
			z += spacing
			if rng.randf() < 0.35:
				continue
			var gi: int = _grid_index_near(px, pz)
			if _water_flag[gi] == 1 or _own_class[gi] != CLASS_LAND:
				continue
			if _dirt_w[gi] > 0.32 or _rock_w[gi] > 0.3 or _fade_w[gi] > 0.45:
				continue
			var nrm: Vector3 = sample_normal(px, pz)
			if nrm.y < 0.86:
				continue
			var basis: Basis = Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.75, 1.3))
			result.append(Transform3D(basis, Vector3(px, sample_height(px, pz) - 0.01, pz)))
		x += spacing
	return result


## 地图外围装饰点（古树 / 山石）：在棋盘之外、远离水面与外缘裙边的位置随机选取。
func get_decor_points(rng: RandomNumberGenerator, count: int, min_out_hex: int) -> Array[Vector3]:
	var result: Array[Vector3] = []
	var attempts: int = 0
	while result.size() < count and attempts < count * 60:
		attempts += 1
		var px: float = rng.randf_range(_x0 + 0.8, _x0 + float(_nx - 1) * STEP - 0.8)
		var pz: float = rng.randf_range(_z0 + 0.8, _z0 + float(_nz - 1) * STEP - 0.8)
		var gi: int = _grid_index_near(px, pz)
		if _own_outside[gi] < min_out_hex or _water_flag[gi] == 1 or _fade_w[gi] > 0.35:
			continue
		var too_close: bool = false
		for p: Vector3 in result:
			if Vector2(p.x, p.z).distance_to(Vector2(px, pz)) < 1.6:
				too_close = true
				break
		if too_close:
			continue
		result.append(Vector3(px, sample_height(px, pz), pz))
	return result
