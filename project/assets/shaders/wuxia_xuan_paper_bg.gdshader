shader_type canvas_item;

// 宋韵宣纸远山水墨背景着色器（纯程序化纤维肌理 + 层叠远山 + 云雾留白 + 四角古卷微暗晕影）
uniform vec4 paper_light : source_color = vec4(0.945, 0.918, 0.858, 1.0);
uniform vec4 paper_warm : source_color = vec4(0.895, 0.855, 0.778, 1.0);
uniform vec4 ink_far : source_color = vec4(0.36, 0.41, 0.44, 1.0);
uniform vec4 ink_near : source_color = vec4(0.22, 0.25, 0.27, 1.0);
uniform vec4 vignette_tint : source_color = vec4(0.24, 0.19, 0.14, 1.0);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += amp * noise(p);
		p *= 2.03;
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV;

	// 1. 宣纸底色与双频纤维肌理
	float paper_cloud = fbm(uv * vec2(4.2, 3.0));
	vec3 col = mix(paper_warm.rgb, paper_light.rgb, smoothstep(0.25, 0.78, paper_cloud));

	// 细微纵向与横向宣纸纤维丝
	float fiber_h = noise(vec2(uv.x * 45.0, uv.y * 280.0));
	float fiber_v = noise(vec2(uv.x * 260.0, uv.y * 40.0));
	float grain = (fiber_h * 0.55 + fiber_v * 0.45 - 0.5) * 0.042;
	col += vec3(grain, grain * 0.92, grain * 0.78);

	// 2. 远处第一层淡墨山峦（偏高、极淡、留白云雾）
	float ridge_far = 0.68
		+ sin(uv.x * 5.2 + 0.6) * 0.055
		+ sin(uv.x * 11.5 - 1.2) * 0.022
		+ (fbm(vec2(uv.x * 6.0, 1.7)) - 0.5) * 0.07;
	float mask_far = smoothstep(ridge_far - 0.012, ridge_far + 0.025, uv.y);
	// 山脚渐隐入云雾
	float mist_far = 1.0 - smoothstep(ridge_far + 0.02, ridge_far + 0.24, uv.y);
	// 中间留白托出立绘，山峦集中在左右两侧与底部
	float side_weight = smoothstep(0.10, 0.46, abs(uv.x - 0.5));
	col = mix(col, ink_far.rgb, mask_far * mist_far * (0.11 + side_weight * 0.14));

	// 3. 近处第二层青墨山影（靠下、略浓、层次更稳）
	float ridge_near = 0.80
		+ sin(uv.x * 4.0 - 0.8) * 0.045
		+ cos(uv.x * 9.0 + 0.5) * 0.018
		+ (fbm(vec2(uv.x * 8.5, 4.3)) - 0.5) * 0.05;
	float mask_near = smoothstep(ridge_near - 0.008, ridge_near + 0.018, uv.y);
	float mist_near = 1.0 - smoothstep(ridge_near + 0.01, 1.05, uv.y) * 0.55;
	col = mix(col, ink_near.rgb, mask_near * mist_near * (0.09 + side_weight * 0.13));

	// 4. 漂浮的柔和云气带
	float cloud = fbm(vec2(uv.x * 3.5 + TIME * 0.006, uv.y * 5.0));
	float cloud_band = smoothstep(0.55, 0.85, uv.y) * (1.0 - smoothstep(0.85, 1.0, uv.y));
	col = mix(col, paper_light.rgb, cloud * cloud_band * 0.26);

	// 5. 四周古卷温润暗角（让中央人物视觉自然聚焦）
	vec2 centered = (uv - 0.5) * vec2(1.12, 1.0);
	float dist = length(centered);
	float vig = smoothstep(0.42, 0.92, dist);
	col = mix(col, vignette_tint.rgb, vig * 0.22);

	COLOR = vec4(col, 1.0);
}
