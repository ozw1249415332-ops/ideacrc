class_name HexMath
extends RefCounted

## 纯六边形数学工具类（尖顶六边形 Pointy-Top + 轴向坐标 (q, r)）
## 严格不依赖任何场景节点或渲染对象。

const HEX_RADIUS: float = 1.0
const HEIGHT_STEP: float = 0.45
const SQRT3: float = 1.7320508075688772

## 六个标准朝向（俯视 XZ 平面顺时针：0=东, 1=东南, 2=西南, 3=西, 4=西北, 5=东北）
const DIRECTIONS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(0, 1),
	Vector2i(-1, 1),
	Vector2i(-1, 0),
	Vector2i(0, -1),
	Vector2i(1, -1),
]

const DIRECTION_NAMES: Array[String] = [
	"东",
	"东南",
	"西南",
	"西",
	"西北",
	"东北",
]


static func axial_to_cube(axial: Vector2i) -> Vector3i:
	var s: int = -axial.x - axial.y
	return Vector3i(axial.x, axial.y, s)


static func cube_to_axial(cube: Vector3i) -> Vector2i:
	return Vector2i(cube.x, cube.y)


static func distance(a: Vector2i, b: Vector2i) -> int:
	var ca: Vector3i = axial_to_cube(a)
	var cb: Vector3i = axial_to_cube(b)
	var diff: Vector3i = ca - cb
	return maxi(maxi(absi(diff.x), absi(diff.y)), absi(diff.z))


static func get_neighbor(coord: Vector2i, dir_index: int) -> Vector2i:
	var wrapped_index: int = posmod(dir_index, 6)
	return coord + DIRECTIONS[wrapped_index]


static func get_neighbors(coord: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for dir_vec: Vector2i in DIRECTIONS:
		result.append(coord + dir_vec)
	return result


static func height_to_world_y(height: int) -> float:
	return float(height) * HEIGHT_STEP


static func axial_to_world(coord: Vector2i, height: int = 0) -> Vector3:
	var world_x: float = HEX_RADIUS * SQRT3 * (float(coord.x) + float(coord.y) * 0.5)
	var world_y: float = height_to_world_y(height)
	var world_z: float = HEX_RADIUS * 1.5 * float(coord.y)
	return Vector3(world_x, world_y, world_z)


static func world_to_axial(world_pos: Vector3) -> Vector2i:
	var frac_q: float = (SQRT3 / 3.0 * world_pos.x - 1.0 / 3.0 * world_pos.z) / HEX_RADIUS
	var frac_r: float = (2.0 / 3.0 * world_pos.z) / HEX_RADIUS
	return cube_round(frac_q, frac_r)


static func cube_round(frac_q: float, frac_r: float) -> Vector2i:
	var frac_s: float = -frac_q - frac_r
	var rq: float = roundf(frac_q)
	var rr: float = roundf(frac_r)
	var rs: float = roundf(frac_s)

	var q_diff: float = absf(rq - frac_q)
	var r_diff: float = absf(rr - frac_r)
	var s_diff: float = absf(rs - frac_s)

	if q_diff > r_diff and q_diff > s_diff:
		rq = -rr - rs
	elif r_diff > s_diff:
		rr = -rq - rs
	else:
		rs = -rq - rr

	return Vector2i(int(rq), int(rr))


## 返回尖顶六边形在 XZ 平面上按顺时针排列的 6 个顶点（俯视 +Y 向下看）
static func get_hex_corners_xz(radius: float = HEX_RADIUS) -> PackedVector3Array:
	var corners: PackedVector3Array = PackedVector3Array()
	corners.resize(6)
	for i: int in range(6):
		var angle_rad: float = deg_to_rad(30.0 + 60.0 * float(i))
		corners[i] = Vector3(cos(angle_rad) * radius, 0.0, sin(angle_rad) * radius)
	return corners


static func direction_to_yaw(dir_index: int) -> float:
	var wrapped_index: int = posmod(dir_index, 6)
	var neighbor_offset: Vector3 = axial_to_world(DIRECTIONS[wrapped_index], 0)
	return atan2(neighbor_offset.x, neighbor_offset.z)


static func get_direction_index(from_coord: Vector2i, to_coord: Vector2i) -> int:
	var delta: Vector2i = to_coord - from_coord
	if delta == Vector2i.ZERO:
		return 0

	var from_world: Vector3 = axial_to_world(from_coord, 0)
	var to_world: Vector3 = axial_to_world(to_coord, 0)
	var move_vec: Vector2 = Vector2(to_world.x - from_world.x, to_world.z - from_world.z).normalized()

	var best_dir: int = 0
	var best_dot: float = -2.0
	for i: int in range(6):
		var d_world: Vector3 = axial_to_world(DIRECTIONS[i], 0)
		var d_vec: Vector2 = Vector2(d_world.x, d_world.z).normalized()
		var dot_val: float = move_vec.dot(d_vec)
		if dot_val > best_dot:
			best_dot = dot_val
			best_dir = i
	return best_dir
