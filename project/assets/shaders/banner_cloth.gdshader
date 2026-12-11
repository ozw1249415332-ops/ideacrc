shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// 战旗布料：顶边固定于横杆，越往下飘动越明显
uniform sampler2D cloth_tex : source_color, filter_linear_mipmap;

void vertex() {
	float w = UV.y;
	VERTEX.z += sin(TIME * 2.4 + UV.y * 5.0 + UV.x * 2.0) * 0.07 * w;
	VERTEX.x += sin(TIME * 1.8 + UV.y * 3.0) * 0.02 * w;
}

void fragment() {
	vec4 t = texture(cloth_tex, UV);
	ALBEDO = t.rgb;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ROUGHNESS = 0.85;
	BACKLIGHT = vec3(0.35, 0.10, 0.08);
}
