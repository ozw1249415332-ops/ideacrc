shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// 立体草叶（MultiMesh 实例化），随风轻摆
uniform vec4 base_color : source_color = vec4(0.22, 0.40, 0.13, 1.0);
uniform vec4 tip_color : source_color = vec4(0.74, 0.86, 0.38, 1.0);

void vertex() {
	float h = UV.y;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.x += sin(TIME * 2.0 + w.x * 1.3 + w.z) * 0.035 * h;
	VERTEX.z += cos(TIME * 1.7 + w.z * 1.1) * 0.025 * h;
}

void fragment() {
	ALBEDO = mix(base_color.rgb, tip_color.rgb, UV.y) * COLOR.rgb;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
	BACKLIGHT = vec3(0.28, 0.38, 0.12);
}
