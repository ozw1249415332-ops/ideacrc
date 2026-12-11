class_name HexTileMeshBuilder
extends RefCounted

## 程序化生成《三角战略》式立体沙盘六边形地形网格（连续世界 UV、边缘高低差自然倒角、岩壁肌理、碰撞体与战术高亮环）。


static func build_diorama_hex_mesh(
	world_xz: Vector2,
	radius: float,
	top_y: float,
	bottom_y: float,
	uv_scale: float,
	edge_has_drop: PackedByteArray,
	top_material: Material,
	side_material: Material
) -> ArrayMesh:
	var outer_corners: PackedVector3Array = HexMath.get_hex_corners_xz(radius)
	var inner_radius: float = radius * 0.89
	var inner_corners: PackedVector3Array = HexMath.get_hex_corners_xz(inner_radius)
	var mesh: ArrayMesh = ArrayMesh.new()

	# 计算外圈每个顶点的倒角下沉量：仅当相邻边存在落差时才柔和倒角，平缓相连处完全无缝齐平
	var corner_drop: PackedFloat32Array = PackedFloat32Array()
	corner_drop.resize(6)
	for i: int in range(6):
		var prev_edge: int = posmod(i - 1, 6)
		var curr_edge: int = i
		var drop_a: bool = (edge_has_drop.size() == 6 and edge_has_drop[prev_edge] > 0)
		var drop_b: bool = (edge_has_drop.size() == 6 and edge_has_drop[curr_edge] > 0)
		if drop_a and drop_b:
			corner_drop[i] = 0.048
		elif drop_a or drop_b:
			corner_drop[i] = 0.026
		else:
			corner_drop[i] = 0.0

	# Surface 0: 顶面内核 + 边缘自然倒角裙边（连续世界空间 UV，彻底消除地块贴图接缝）
	var top_st: SurfaceTool = SurfaceTool.new()
	top_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	top_st.set_material(top_material)

	var top_center: Vector3 = Vector3(0.0, top_y, 0.0)
	var center_uv: Vector2 = world_xz * uv_scale

	for i: int in range(6):
		var next_i: int = (i + 1) % 6
		var ic0: Vector3 = Vector3(inner_corners[i].x, top_y, inner_corners[i].z)
		var ic1: Vector3 = Vector3(inner_corners[next_i].x, top_y, inner_corners[next_i].z)
		var oc0: Vector3 = Vector3(outer_corners[i].x, top_y - corner_drop[i], outer_corners[i].z)
		var oc1: Vector3 = Vector3(outer_corners[next_i].x, top_y - corner_drop[next_i], outer_corners[next_i].z)

		var uv_ic0: Vector2 = (world_xz + Vector2(ic0.x, ic0.z)) * uv_scale
		var uv_ic1: Vector2 = (world_xz + Vector2(ic1.x, ic1.z)) * uv_scale
		var uv_oc0: Vector2 = (world_xz + Vector2(oc0.x, oc0.z)) * uv_scale
		var uv_oc1: Vector2 = (world_xz + Vector2(oc1.x, oc1.z)) * uv_scale

		# 内核扇形三角形
		top_st.set_normal(Vector3.UP)
		top_st.set_uv(center_uv)
		top_st.add_vertex(top_center)

		top_st.set_normal(Vector3.UP)
		top_st.set_uv(uv_ic0)
		top_st.add_vertex(ic0)

		top_st.set_normal(Vector3.UP)
		top_st.set_uv(uv_ic1)
		top_st.add_vertex(ic1)

		# 边缘过渡倒角带（两个三角形）
		var has_drop: bool = (edge_has_drop.size() == 6 and edge_has_drop[i] > 0)
		var out_dir: Vector3 = Vector3(outer_corners[i].x + outer_corners[next_i].x, 0.0, outer_corners[i].z + outer_corners[next_i].z).normalized()
		var bevel_n: Vector3 = (Vector3.UP * 0.86 + out_dir * (0.50 if has_drop else 0.05)).normalized()

		top_st.set_normal(bevel_n)
		top_st.set_uv(uv_ic0)
		top_st.add_vertex(ic0)

		top_st.set_normal(bevel_n)
		top_st.set_uv(uv_oc0)
		top_st.add_vertex(oc0)

		top_st.set_normal(bevel_n)
		top_st.set_uv(uv_oc1)
		top_st.add_vertex(oc1)

		top_st.set_normal(bevel_n)
		top_st.set_uv(uv_ic0)
		top_st.add_vertex(ic0)

		top_st.set_normal(bevel_n)
		top_st.set_uv(uv_oc1)
		top_st.add_vertex(oc1)

		top_st.set_normal(bevel_n)
		top_st.set_uv(uv_ic1)
		top_st.add_vertex(ic1)

	top_st.commit(mesh)

	# Surface 1: 六个岩石断崖侧面（按世界高度映射 UV，避免高崖贴图拉伸）
	var side_st: SurfaceTool = SurfaceTool.new()
	side_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	side_st.set_material(side_material)

	var rock_uv_scale: float = 0.34
	for i: int in range(6):
		var next_i: int = (i + 1) % 6
		var c0: Vector3 = outer_corners[i]
		var c1: Vector3 = outer_corners[next_i]
		var t0: Vector3 = Vector3(c0.x, top_y - corner_drop[i], c0.z)
		var t1: Vector3 = Vector3(c1.x, top_y - corner_drop[next_i], c1.z)
		var b0: Vector3 = Vector3(c0.x, bottom_y, c0.z)
		var b1: Vector3 = Vector3(c1.x, bottom_y, c1.z)

		var outward_normal: Vector3 = Vector3(c0.x + c1.x, 0.0, c0.z + c1.z).normalized()
		var edge_len: float = c0.distance_to(c1) * rock_uv_scale
		var u_offset: float = float(i) * 0.37
		var v_top0: float = -t0.y * rock_uv_scale
		var v_top1: float = -t1.y * rock_uv_scale
		var v_bot: float = -bottom_y * rock_uv_scale

		side_st.set_normal(outward_normal)
		side_st.set_uv(Vector2(u_offset, v_top1))
		side_st.add_vertex(t1)

		side_st.set_normal(outward_normal)
		side_st.set_uv(Vector2(u_offset + edge_len, v_top0))
		side_st.add_vertex(t0)

		side_st.set_normal(outward_normal)
		side_st.set_uv(Vector2(u_offset + edge_len, v_bot))
		side_st.add_vertex(b0)

		side_st.set_normal(outward_normal)
		side_st.set_uv(Vector2(u_offset, v_top1))
		side_st.add_vertex(t1)

		side_st.set_normal(outward_normal)
		side_st.set_uv(Vector2(u_offset + edge_len, v_bot))
		side_st.add_vertex(b0)

		side_st.set_normal(outward_normal)
		side_st.set_uv(Vector2(u_offset, v_bot))
		side_st.add_vertex(b1)

	side_st.commit(mesh)
	return mesh


## 兼容旧接口
static func build_hex_prism_mesh(
	radius: float,
	top_y: float,
	bottom_y: float,
	top_material: Material,
	side_material: Material
) -> ArrayMesh:
	var no_drops: PackedByteArray = PackedByteArray([0, 0, 0, 0, 0, 0])
	return build_diorama_hex_mesh(Vector2.ZERO, radius, top_y, bottom_y, 0.25, no_drops, top_material, side_material)


static func build_hex_collider_shape(radius: float, top_y: float, bottom_y: float) -> ConvexPolygonShape3D:
	var corners: PackedVector3Array = HexMath.get_hex_corners_xz(radius)
	var points: PackedVector3Array = PackedVector3Array()
	points.resize(12)
	for i: int in range(6):
		points[i] = Vector3(corners[i].x, top_y, corners[i].z)
		points[i + 6] = Vector3(corners[i].x, bottom_y, corners[i].z)

	var shape: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	shape.points = points
	return shape


static func build_hex_ring_mesh(
	inner_radius: float,
	outer_radius: float,
	y_offset: float,
	material: Material
) -> ArrayMesh:
	var inner_corners: PackedVector3Array = HexMath.get_hex_corners_xz(inner_radius)
	var outer_corners: PackedVector3Array = HexMath.get_hex_corners_xz(outer_radius)

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)

	for i: int in range(6):
		var next_i: int = (i + 1) % 6
		var in0: Vector3 = Vector3(inner_corners[i].x, y_offset, inner_corners[i].z)
		var in1: Vector3 = Vector3(inner_corners[next_i].x, y_offset, inner_corners[next_i].z)
		var out0: Vector3 = Vector3(outer_corners[i].x, y_offset, outer_corners[i].z)
		var out1: Vector3 = Vector3(outer_corners[next_i].x, y_offset, outer_corners[next_i].z)

		st.set_normal(Vector3.UP)
		st.add_vertex(in0)
		st.set_normal(Vector3.UP)
		st.add_vertex(out0)
		st.set_normal(Vector3.UP)
		st.add_vertex(out1)

		st.set_normal(Vector3.UP)
		st.add_vertex(in0)
		st.set_normal(Vector3.UP)
		st.add_vertex(out1)
		st.set_normal(Vector3.UP)
		st.add_vertex(in1)

	return st.commit()


static func build_hex_cap_mesh(radius: float, y_offset: float, material: Material) -> ArrayMesh:
	var corners: PackedVector3Array = HexMath.get_hex_corners_xz(radius)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)

	var center: Vector3 = Vector3(0.0, y_offset, 0.0)
	for i: int in range(6):
		var next_i: int = (i + 1) % 6
		var v0: Vector3 = Vector3(corners[i].x, y_offset, corners[i].z)
		var v1: Vector3 = Vector3(corners[next_i].x, y_offset, corners[next_i].z)

		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.5, 0.5))
		st.add_vertex(center)

		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.5 + corners[i].x / (2.0 * radius), 0.5 + corners[i].z / (2.0 * radius)))
		st.add_vertex(v0)

		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.5 + corners[next_i].x / (2.0 * radius), 0.5 + corners[next_i].z / (2.0 * radius)))
		st.add_vertex(v1)

	return st.commit()
