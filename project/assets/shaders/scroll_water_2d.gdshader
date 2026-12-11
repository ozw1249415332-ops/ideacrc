shader_type canvas_item;

// 国风手绘 2.5D 长卷溪流水波着色器：
// 对水域多边形采样的底图纹理施加微幅水波位移，并叠加克制的暖白/碧色流光细纹，
// 保留原画厚涂笔触的同时赋予溪水灵动流动感。

uniform float wave_speed : hint_range(0.2, 6.0) = 2.8;
uniform float wave_amp_x : hint_range(0.0, 0.01) = 0.0022;
uniform float wave_amp_y : hint_range(0.0, 0.006) = 0.0008;
uniform float shimmer_strength : hint_range(0.0, 0.45) = 0.16;
uniform vec4 glint_warm : source_color = vec4(0.96, 0.93, 0.84, 1.0);
uniform vec4 glint_jade : source_color = vec4(0.58, 0.82, 0.78, 1.0);

void fragment() {
	float t = TIME;
	// 双频正弦波纹：横向微幅荡漾 + 顺流缓慢推进
	float w1 = sin(t * wave_speed + UV.y * 65.0 + UV.x * 14.0);
	float w2 = sin(t * (wave_speed * 0.68) - UV.x * 38.0 + UV.y * 105.0);
	float w3 = cos(t * (wave_speed * 1.15) + UV.y * 145.0 - UV.x * 22.0);

	vec2 offset = vec2(
		(w1 * 0.65 + w2 * 0.35) * wave_amp_x,
		(w2 * 0.55 + w3 * 0.45) * wave_amp_y
	);
	vec2 sample_uv = clamp(UV + offset, vec2(0.001), vec2(0.999));
	vec4 base_col = texture(TEXTURE, sample_uv);

	// 柔和流光细纹（顺水流方向轻微漂移）
	float streak_a = sin(UV.y * 185.0 - t * 2.4 + sin(UV.x * 26.0 + t * 0.7) * 2.2);
	float streak_b = sin(UV.y * 115.0 - t * 1.7 - UV.x * 18.0);
	float ridge = smoothstep(0.76, 0.98, streak_a * 0.62 + streak_b * 0.38);

	// 仅在本身偏亮/水色处提亮，避免破坏岸边暗石阴影
	float luma = dot(base_col.rgb, vec3(0.299, 0.587, 0.114));
	float water_mask = smoothstep(0.16, 0.65, luma);
	vec3 glint_tint = mix(glint_jade.rgb, glint_warm.rgb, smoothstep(0.35, 0.78, luma));

	vec3 final_rgb = base_col.rgb + glint_tint * (ridge * shimmer_strength * water_mask);
	COLOR = vec4(final_rgb, base_col.a);
}
