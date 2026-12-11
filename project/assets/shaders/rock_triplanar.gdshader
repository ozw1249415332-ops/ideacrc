shader_type spatial;
render_mode cull_back, diffuse_burley;

// 岩石 / 树皮：三向投影贴图（任意角度不拉伸）+ 顶部青苔
uniform sampler2D tex_rock : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_moss : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float tex_scale = 0.9;
uniform float moss_amount = 1.0;
instance uniform float occlusion_fade = 0.0;

varying vec3 v_wpos;
varying vec3 v_wnormal;

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	if (occlusion_fade > 0.001) {
		float pattern = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453);
		if (pattern < occlusion_fade) {
			discard;
		}
	}
	vec3 n = normalize(v_wnormal);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 p = v_wpos * tex_scale;
	vec3 rock = (texture(tex_rock, p.zy).rgb * w.x + texture(tex_rock, p.xz).rgb * w.y + texture(tex_rock, p.xy).rgb * w.z) * tint.rgb;
	vec3 moss = texture(tex_moss, v_wpos.xz * 0.7).rgb * 0.92;
	float lum = dot(rock, vec3(0.333));
	float m = smoothstep(0.55, 0.85, n.y + (lum - 0.45) * 0.4) * moss_amount;
	ALBEDO = mix(rock, moss, m);
	ROUGHNESS = 0.94;
	SPECULAR = 0.2;
}
