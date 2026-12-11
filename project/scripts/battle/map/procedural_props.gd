class_name ProceduralProps
extends RefCounted

## 程序化真 3D 景物生成（表现层）：多面体山石、带枝干的立体古树（体积叶簇）、布料飘动的战旗、实例化草叶。
## 所有几何体固定在世界空间中，镜头任意环绕都是真实立体，不会像贴片一样跟着转。


static func build_rock_mesh(rng: RandomNumberGenerator, radius: float, squash: float) -> ArrayMesh:
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 11
	sphere.rings = 7
	var arrays: Array = sphere.get_mesh_arrays()
	var src_verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var src_idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] as PackedInt32Array

	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.9
	var stretch: Vector3 = Vector3(rng.randf_range(0.85, 1.25), squash, rng.randf_range(0.8, 1.15))

	var displaced: PackedVector3Array = PackedVector3Array()
	displaced.resize(src_verts.size())
	for vi: int in range(src_verts.size()):
		var v: Vector3 = src_verts[vi]
		var d: float = 1.0 + noise.get_noise_3d(v.x * 1.7, v.y * 1.7, v.z * 1.7) * 0.38
		var p: Vector3 = v * d * stretch
		if p.y < -0.32 * squash:
			p.y = -0.32 * squash + (p.y + 0.32 * squash) * 0.15
		p.y += 0.30 * squash
		displaced[vi] = p * radius

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for k: int in range(src_idx.size()):
		st.add_vertex(displaced[src_idx[k]])
	st.generate_normals()
	return st.commit()


static func build_rock_cluster(rng: RandomNumberGenerator, size: float, rock_mat: Material) -> Node3D:
	var root: Node3D = Node3D.new()
	var count: int = rng.randi_range(2, 4)
	for i: int in range(count):
		var mi: MeshInstance3D = MeshInstance3D.new()
		var r: float = size * (1.0 if i == 0 else rng.randf_range(0.38, 0.62))
		mi.mesh = build_rock_mesh(rng, r, rng.randf_range(0.65, 0.95))
		mi.material_override = rock_mat
		var ang: float = rng.randf() * TAU
		var dist: float = 0.0 if i == 0 else size * rng.randf_range(0.55, 0.9)
		mi.position = Vector3(cos(ang) * dist, -0.02, sin(ang) * dist)
		mi.rotation.y = rng.randf() * TAU
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(mi)
	return root


static func _add_tube(st: SurfaceTool, points: PackedVector3Array, radii: PackedFloat32Array, sides: int) -> void:
	var rings: Array[PackedVector3Array] = []
	var ring_normals: Array[PackedVector3Array] = []
	for pi: int in range(points.size()):
		var dir: Vector3 = Vector3.UP
		if pi < points.size() - 1:
			dir = (points[pi + 1] - points[pi]).normalized()
		elif pi > 0:
			dir = (points[pi] - points[pi - 1]).normalized()
		var side_a: Vector3 = dir.cross(Vector3.FORWARD)
		if side_a.length() < 0.01:
			side_a = dir.cross(Vector3.RIGHT)
		side_a = side_a.normalized()
		var side_b: Vector3 = dir.cross(side_a).normalized()
		var ring: PackedVector3Array = PackedVector3Array()
		var rnorm: PackedVector3Array = PackedVector3Array()
		for s: int in range(sides + 1):
			var a: float = TAU * float(s) / float(sides)
			var n: Vector3 = (side_a * cos(a) + side_b * sin(a)).normalized()
			ring.append(points[pi] + n * radii[pi])
			rnorm.append(n)
		rings.append(ring)
		ring_normals.append(rnorm)

	for pi: int in range(points.size() - 1):
		var r0: PackedVector3Array = rings[pi]
		var r1: PackedVector3Array = rings[pi + 1]
		var n0: PackedVector3Array = ring_normals[pi]
		var n1: PackedVector3Array = ring_normals[pi + 1]
		for s: int in range(sides):
			var u0: float = float(s) / float(sides)
			var u1: float = float(s + 1) / float(sides)
			var v0: float = float(pi) * 0.5
			var v1: float = float(pi + 1) * 0.5
			# 三角形 1
			st.set_normal(n0[s])
			st.set_uv(Vector2(u0, v0))
			st.add_vertex(r0[s])
			st.set_normal(n1[s])
			st.set_uv(Vector2(u0, v1))
			st.add_vertex(r1[s])
			st.set_normal(n0[s + 1])
			st.set_uv(Vector2(u1, v0))
			st.add_vertex(r0[s + 1])
			# 三角形 2
			st.set_normal(n0[s + 1])
			st.set_uv(Vector2(u1, v0))
			st.add_vertex(r0[s + 1])
			st.set_normal(n1[s])
			st.set_uv(Vector2(u0, v1))
			st.add_vertex(r1[s])
			st.set_normal(n1[s + 1])
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(r1[s + 1])


static func build_tree(
	rng: RandomNumberGenerator,
	trunk_h: float,
	crown_r: float,
	bark_mat: Material,
	leaf_mat: Material,
	clump_count: int,
	cards_per_clump: int
) -> Node3D:
	var root: Node3D = Node3D.new()

	# 1. 弯曲主干 + 侧枝
	var bark_st: SurfaceTool = SurfaceTool.new()
	bark_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lean: Vector3 = Vector3(rng.randf_range(-0.18, 0.18), 0.0, rng.randf_range(-0.18, 0.18)) * trunk_h
	var base_r: float = trunk_h * 0.085
	var trunk_pts: PackedVector3Array = PackedVector3Array()
	var trunk_rad: PackedFloat32Array = PackedFloat32Array()
	var segs: int = 6
	for s: int in range(segs + 1):
		var t: float = float(s) / float(segs)
		var wobble: Vector3 = Vector3(sin(t * 5.0 + rng.randf()) * 0.04, 0.0, cos(t * 4.0) * 0.04) * trunk_h
		trunk_pts.append(Vector3(0.0, t * trunk_h, 0.0) + lean * (t * t) + wobble * t)
		var flare: float = 1.0 + maxf(0.0, 0.25 - t) * 2.2
		trunk_rad.append(base_r * lerpf(1.0, 0.42, t) * flare)
	_add_tube(bark_st, trunk_pts, trunk_rad, 8)

	var clump_centers: Array[Vector3] = []
	var top: Vector3 = trunk_pts[segs]
	clump_centers.append(top + Vector3(0.0, crown_r * 0.25, 0.0))

	var branch_count: int = rng.randi_range(3, 5)
	for b: int in range(branch_count):
		var t0: float = rng.randf_range(0.55, 0.85)
		var start_i: int = int(roundf(t0 * float(segs)))
		var start: Vector3 = trunk_pts[clampi(start_i, 1, segs)]
		var ang: float = TAU * float(b) / float(branch_count) + rng.randf_range(-0.4, 0.4)
		var out_dir: Vector3 = Vector3(cos(ang), rng.randf_range(0.55, 0.95), sin(ang)).normalized()
		var length: float = crown_r * rng.randf_range(0.7, 1.0)
		var b_pts: PackedVector3Array = PackedVector3Array()
		var b_rad: PackedFloat32Array = PackedFloat32Array()
		for k: int in range(4):
			var bt: float = float(k) / 3.0
			b_pts.append(start + out_dir * length * bt + Vector3(0.0, bt * bt * length * 0.2, 0.0))
			b_rad.append(base_r * 0.42 * lerpf(1.0, 0.35, bt))
		_add_tube(bark_st, b_pts, b_rad, 6)
		clump_centers.append(b_pts[3])

	while clump_centers.size() < clump_count:
		var rp: Vector3 = Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.35, 0.6), rng.randf_range(-1.0, 1.0))
		clump_centers.append(top + Vector3(rp.x * crown_r * 0.75, rp.y * crown_r + crown_r * 0.1, rp.z * crown_r * 0.75))

	bark_st.generate_tangents()
	var bark_mi: MeshInstance3D = MeshInstance3D.new()
	bark_mi.name = "Bark"
	bark_mi.mesh = bark_st.commit()
	bark_mi.material_override = bark_mat
	bark_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(bark_mi)

	# 2. 体积叶簇：每簇若干随机朝向叶卡，法线由簇中心向外发散
	var leaf_st: SurfaceTool = SurfaceTool.new()
	leaf_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crown_bottom: float = top.y - crown_r * 0.4
	var crown_top: float = top.y + crown_r * 1.2
	for cc: Vector3 in clump_centers:
		var clump_r: float = crown_r * rng.randf_range(0.42, 0.6)
		for _c: int in range(cards_per_clump):
			var dir: Vector3 = Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
			if dir.length() < 0.01:
				dir = Vector3.UP
			var c: Vector3 = cc + dir.normalized() * clump_r * pow(rng.randf(), 0.6) * 0.85
			var nrm: Vector3 = ((c - cc).normalized() + Vector3.UP * 0.35).normalized()
			# 叶卡大致朝向树冠外侧（叠加随机扰动），避免侧对镜头时出现细长条纹
			var face: Vector3 = (nrm + Vector3(rng.randf_range(-0.45, 0.45), rng.randf_range(-0.3, 0.3), rng.randf_range(-0.45, 0.45))).normalized()
			var ref_axis: Vector3 = Vector3.UP if absf(face.y) < 0.9 else Vector3.RIGHT
			var right0: Vector3 = ref_axis.cross(face).normalized()
			var up0: Vector3 = face.cross(right0).normalized()
			var roll: float = rng.randf() * TAU
			var right: Vector3 = right0 * cos(roll) + up0 * sin(roll)
			var upv: Vector3 = face.cross(right).normalized()
			var half: float = clump_r * rng.randf_range(0.26, 0.40)
			var hgt: float = clampf((c.y - crown_bottom) / maxf(0.01, crown_top - crown_bottom), 0.0, 1.0)
			var outer: float = clampf((c - cc).length() / clump_r, 0.0, 1.0)
			var shade: float = lerpf(0.55, 1.0, hgt * 0.6 + outer * 0.4)
			var col: Color = Color(shade, shade, shade * 0.96, clampf(hgt + 0.2, 0.0, 1.0))
			var p0: Vector3 = c - right * half - upv * half
			var p1: Vector3 = c + right * half - upv * half
			var p2: Vector3 = c + right * half + upv * half
			var p3: Vector3 = c - right * half + upv * half
			var quad: Array[Vector3] = [p0, p1, p2, p0, p2, p3]
			var uvs: Array[Vector2] = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(0, 0)]
			for q: int in range(6):
				leaf_st.set_normal(nrm)
				leaf_st.set_color(col)
				leaf_st.set_uv(uvs[q])
				leaf_st.add_vertex(quad[q])

	var leaf_mi: MeshInstance3D = MeshInstance3D.new()
	leaf_mi.name = "Foliage"
	leaf_mi.mesh = leaf_st.commit()
	leaf_mi.material_override = leaf_mat
	leaf_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(leaf_mi)
	return root


static func build_banner(cloth_mat: Material, wood_mat: Material) -> Node3D:
	var root: Node3D = Node3D.new()

	var pole: MeshInstance3D = MeshInstance3D.new()
	var pm: CylinderMesh = CylinderMesh.new()
	pm.top_radius = 0.035
	pm.bottom_radius = 0.045
	pm.height = 2.1
	pm.radial_segments = 8
	pole.mesh = pm
	pole.material_override = wood_mat
	pole.position = Vector3(0.0, 1.05, 0.0)
	root.add_child(pole)

	var bar: MeshInstance3D = MeshInstance3D.new()
	var bm: CylinderMesh = CylinderMesh.new()
	bm.top_radius = 0.025
	bm.bottom_radius = 0.025
	bm.height = 0.82
	bm.radial_segments = 6
	bar.mesh = bm
	bar.material_override = wood_mat
	bar.position = Vector3(0.0, 1.88, 0.03)
	bar.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	root.add_child(bar)

	for k: int in range(4):
		var foot: MeshInstance3D = MeshInstance3D.new()
		var fm: BoxMesh = BoxMesh.new()
		fm.size = Vector3(0.06, 0.06, 0.42)
		foot.mesh = fm
		foot.material_override = wood_mat
		foot.rotation.y = float(k) * PI * 0.5
		foot.position = Vector3(sin(foot.rotation.y), 0.0, cos(foot.rotation.y)) * 0.16 + Vector3(0.0, 0.03, 0.0)
		root.add_child(foot)

	var cloth: MeshInstance3D = MeshInstance3D.new()
	var qm: QuadMesh = QuadMesh.new()
	qm.size = Vector2(0.62, 1.38)
	qm.subdivide_width = 6
	qm.subdivide_depth = 12
	cloth.mesh = qm
	cloth.material_override = cloth_mat
	cloth.position = Vector3(0.0, 1.88 - 0.69, 0.06)
	cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(cloth)
	return root


static func build_grass_clump_mesh(rng: RandomNumberGenerator) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for _b: int in range(7):
		var ang: float = rng.randf() * TAU
		var off: Vector3 = Vector3(cos(ang), 0.0, sin(ang)) * rng.randf_range(0.0, 0.07)
		var face: float = rng.randf() * TAU
		var side: Vector3 = Vector3(cos(face), 0.0, sin(face))
		var lean: Vector3 = Vector3(cos(ang), 0.0, sin(ang)) * rng.randf_range(0.02, 0.07)
		var w: float = rng.randf_range(0.022, 0.034)
		var h: float = rng.randf_range(0.09, 0.17)
		var tint: float = rng.randf_range(0.85, 1.1)
		var col: Color = Color(tint, tint, tint * 0.95, 1.0)
		var a: Vector3 = off - side * w
		var b: Vector3 = off + side * w
		var c: Vector3 = off + lean + Vector3(0.0, h, 0.0)
		for vtx: Array in [[a, Vector2(0.0, 0.0)], [b, Vector2(1.0, 0.0)], [c, Vector2(0.5, 1.0)]]:
			st.set_normal(Vector3.UP)
			st.set_color(col)
			st.set_uv(vtx[1] as Vector2)
			st.add_vertex(vtx[0] as Vector3)
	return st.commit()
