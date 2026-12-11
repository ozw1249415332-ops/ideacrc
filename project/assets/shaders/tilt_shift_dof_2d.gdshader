shader_type canvas_item;

// 2.5D 微缩江湖移轴景深着色器：
// 屏幕顶部约 11% 与底部约 9% 区域柔和渐变模糊，中间主视野保持 100% 锐利。

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float enabled : hint_range(0.0, 1.0) = 1.0;
uniform float top_band : hint_range(0.0, 0.30) = 0.11;
uniform float bottom_band : hint_range(0.0, 0.30) = 0.09;
uniform float max_blur_px : hint_range(0.0, 8.0) = 3.2;

void fragment() {
	vec2 uv = SCREEN_UV;
	float top_blur = 1.0 - smoothstep(0.0, max(top_band, 0.001), uv.y);
	float bottom_blur = 1.0 - smoothstep(0.0, max(bottom_band, 0.001), 1.0 - uv.y);
	float blur_weight = clamp(max(top_blur, bottom_blur), 0.0, 1.0) * enabled;

	if (blur_weight <= 0.001) {
		COLOR = texture(screen_texture, uv);
	} else {
		float radius = max_blur_px * blur_weight * blur_weight;
		vec2 px = SCREEN_PIXEL_SIZE * radius;

		vec4 acc = texture(screen_texture, uv) * 0.22;
		acc += texture(screen_texture, clamp(uv + vec2(px.x, 0.0), vec2(0.001), vec2(0.999))) * 0.11;
		acc += texture(screen_texture, clamp(uv + vec2(-px.x, 0.0), vec2(0.001), vec2(0.999))) * 0.11;
		acc += texture(screen_texture, clamp(uv + vec2(0.0, px.y), vec2(0.001), vec2(0.999))) * 0.11;
		acc += texture(screen_texture, clamp(uv + vec2(0.0, -px.y), vec2(0.001), vec2(0.999))) * 0.11;

		vec2 diag = px * 0.75;
		acc += texture(screen_texture, clamp(uv + vec2(diag.x, diag.y), vec2(0.001), vec2(0.999))) * 0.085;
		acc += texture(screen_texture, clamp(uv + vec2(-diag.x, diag.y), vec2(0.001), vec2(0.999))) * 0.085;
		acc += texture(screen_texture, clamp(uv + vec2(diag.x, -diag.y), vec2(0.001), vec2(0.999))) * 0.085;
		acc += texture(screen_texture, clamp(uv + vec2(-diag.x, -diag.y), vec2(0.001), vec2(0.999))) * 0.085;

		COLOR = acc;
	}
}
