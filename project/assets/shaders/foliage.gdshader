shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// 体积感树叶簇：每片叶卡带指向树冠中心外侧的法线，形成蓬松柔和的立体光影；固定在世界中，不会随镜头旋转。
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform float wind_strength = 0.045;
instance uniform float occlusion_fade = 0.0;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = sin(TIME * 1.7 + w.x * 0.8 + w.z * 0.6) * wind_strength * COLOR.a;
	VERTEX.x += sway;
	VERTEX.z += sway * 0.6;
}

void fragment() {
	if (occlusion_fade > 0.001) {
		float pattern = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453);
		if (pattern < occlusion_fade) {
			discard;
		}
	}
	vec4 t = texture(leaf_tex, UV);
	ALBEDO = t.rgb * tint.rgb * COLOR.rgb;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
	BACKLIGHT = vec3(0.32, 0.40, 0.16);
}
