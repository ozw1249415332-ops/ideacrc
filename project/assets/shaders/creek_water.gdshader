shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;

// 河面：参考《三角战略》—— 深沉的靛蓝水体、平静的镜面反光、阳光在细碎涟漪上闪烁的高光，
// 只在岸线与跌水处出现极细的白色水花，避免发白、发灰的“果冻”质感。

#include "res://assets/shaders/hex_overlay.gdshaderinc"

uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform vec4 shallow_color : source_color = vec4(0.06, 0.17, 0.25, 1.0);
uniform vec4 deep_color : source_color = vec4(0.02, 0.055, 0.12, 1.0);
uniform vec4 sky_color : source_color = vec4(0.62, 0.74, 0.86, 1.0);
uniform vec4 foam_color : source_color = vec4(0.90, 0.95, 1.0, 1.0);
uniform vec2 base_flow = vec2(-0.25, 1.0);
uniform float flow_speed = 0.32;
uniform float ripple_strength = 0.55;

varying vec3 v_wpos;
varying vec3 v_wnormal;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

float ripples(vec2 p, vec2 flow, float t) {
	vec2 perp = vec2(-flow.y, flow.x);
	vec2 q = vec2(dot(p, perp), dot(p, flow));
	float a = vnoise(vec2(q.x * 3.2, q.y * 2.2 - t * 1.3));
	float b = vnoise(vec2(q.x * 6.8 + 4.1, q.y * 5.0 - t * 2.1));
	float c = vnoise(vec2(p.x * 11.0 + t * 0.4, p.y * 11.0 - t * 0.7));
	return a * 0.55 + b * 0.30 + c * 0.15;
}

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 base_n = normalize(v_wnormal);
	float slope = 1.0 - base_n.y;

	vec2 main_dir = normalize(base_flow);
	vec2 downhill = length(base_n.xz) > 0.001 ? normalize(base_n.xz) : main_dir;
	vec2 flow = normalize(mix(main_dir, downhill, smoothstep(0.02, 0.14, slope)));
	float t = TIME * flow_speed * (1.0 + slope * 6.0);

	// 涟漪法线（有限差分）：产生阳光下细碎的闪烁高光
	float e = 0.035;
	float h0 = ripples(v_wpos.xz, flow, t);
	float hx = ripples(v_wpos.xz + vec2(e, 0.0), flow, t);
	float hz = ripples(v_wpos.xz + vec2(0.0, e), flow, t);
	vec3 rn = normalize(base_n + vec3((h0 - hx), 0.0, (h0 - hz)) * (ripple_strength / e) * 0.06);
	NORMAL = normalize((VIEW_MATRIX * vec4(rn, 0.0)).xyz);

	// 水深
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	vp.xyz /= vp.w;
	float wdepth = clamp(VERTEX.z - vp.z, 0.0, 6.0);
	float depth_f = smoothstep(0.0, 0.35, wdepth);

	vec3 col = mix(shallow_color.rgb, deep_color.rgb, depth_f);

	// 菲涅尔天光反射
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	col = mix(col, sky_color.rgb * 0.8, fres * 0.65);

	// 细岸线水花 + 跌水白练
	float shore = (1.0 - smoothstep(0.0, 0.10, wdepth)) * smoothstep(0.45, 0.8, h0 + 0.2) * 0.45;
	vec2 perp = vec2(-flow.y, flow.x);
	float streak = vnoise(vec2(dot(v_wpos.xz, perp) * 9.0, dot(v_wpos.xz, flow) * 1.6 - TIME * (1.2 + slope * 8.0)));
	float cascade = smoothstep(0.10, 0.30, slope) * smoothstep(0.45, 0.8, streak);
	float foam = clamp(shore * 0.8 + cascade * 0.9, 0.0, 1.0);
	col = mix(col, foam_color.rgb, foam);

	vec3 emis = vec3(0.0);
	hex_apply_overlay(v_wpos.xz, 1.0 - smoothstep(0.1, 0.25, slope), TIME, col, emis);

	ALBEDO = col;
	EMISSION = emis;
	ALPHA = clamp(mix(0.86, 0.98, depth_f) + foam * 0.2, 0.0, 1.0) * smoothstep(0.0, 0.07, wdepth);
	METALLIC = 0.0;
	ROUGHNESS = mix(0.02, 0.4, foam);
	SPECULAR = 0.85;
}
