shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_disabled, unshaded;

uniform vec4 water_tint : source_color = vec4(0.72, 0.93, 0.95, 0.84);
uniform vec4 foam_tint : source_color = vec4(0.98, 1.0, 1.0, 0.96);
uniform float fall_speed : hint_range(0.5, 5.0) = 2.1;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void fragment() {
	vec2 st = vec2(UV.x * 5.5, UV.y * 2.6 - TIME * fall_speed);
	float streak1 = vnoise(st);
	float streak2 = vnoise(vec2(UV.x * 11.0 + 2.3, UV.y * 4.2 - TIME * fall_speed * 1.35));
	float body = streak1 * 0.6 + streak2 * 0.4;

	// Top crest & bottom splash foam boost
	float crest_splash = smoothstep(0.22, 0.0, UV.y) * 0.55 + smoothstep(0.70, 1.0, UV.y) * 0.85;
	float side_fade = smoothstep(0.0, 0.14, UV.x) * smoothstep(1.0, 0.86, UV.x);
	float foam = clamp(smoothstep(0.42, 0.76, body) + crest_splash, 0.0, 1.0);

	vec3 col = mix(water_tint.rgb, foam_tint.rgb, foam);
	float alpha = clamp((0.52 + foam * 0.46) * side_fade, 0.0, 0.96);

	ALBEDO = col;
	ALPHA = alpha;
}
