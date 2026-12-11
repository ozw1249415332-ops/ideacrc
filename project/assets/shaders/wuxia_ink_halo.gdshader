shader_type canvas_item;

// 立绘背后的水墨月洞晕染 + 古铜细金圆环
uniform vec4 ink_wash_color : source_color = vec4(0.24, 0.27, 0.28, 1.0);
uniform vec4 ring_gold_color : source_color = vec4(0.66, 0.54, 0.34, 1.0);
uniform vec4 paper_glow_color : source_color = vec4(0.985, 0.972, 0.935, 1.0);

float hash(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void fragment() {
	// 按视觉中心偏上放置一轮雅致的水墨圆月
	vec2 p = UV - vec2(0.5, 0.45);
	p.x *= 0.86;
	float r = length(p);
	float angle = atan(p.y, p.x);

	// 有机毛笔飞白扰动
	float brush = noise(vec2(cos(angle) * 3.5 + 2.0, sin(angle) * 3.5 + 2.0)) * 0.028
		+ noise(vec2(cos(angle) * 9.0, sin(angle) * 9.0)) * 0.010;

	// 圆内温润提亮宣纸底
	float inner_disc = 1.0 - smoothstep(0.32 + brush, 0.42 + brush, r);

	// 圆周淡墨飞白晕染
	float ink_ring = exp(-pow((r - (0.375 + brush)) / 0.042, 2.0)) * 0.22;

	// 外侧极细古铜双圆环（有轻微呼吸起伏）
	float outer_line = exp(-pow((r - 0.415) / 0.0028, 2.0)) * 0.48;
	float inner_line = exp(-pow((r - 0.402) / 0.0018, 2.0)) * 0.22;

	vec3 col = paper_glow_color.rgb;
	float alpha = inner_disc * 0.55;

	col = mix(col, ink_wash_color.rgb, clamp(ink_ring * 2.2, 0.0, 1.0));
	alpha = max(alpha, ink_ring);

	float gold_mask = clamp(outer_line + inner_line, 0.0, 1.0);
	col = mix(col, ring_gold_color.rgb, gold_mask);
	alpha = max(alpha, gold_mask);

	COLOR = vec4(col, clamp(alpha, 0.0, 0.85));
}
