shader_type canvas_item;

// 立绘柔和羽化融合着色器：消除矩形照片硬边，让角色自然融入宣纸画卷与水墨月晕
uniform float side_feather : hint_range(0.0, 0.25) = 0.06;
uniform float top_feather : hint_range(0.0, 0.25) = 0.05;
uniform float bottom_feather : hint_range(0.0, 0.35) = 0.14;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float left_a = smoothstep(0.0, side_feather, UV.x);
	float right_a = smoothstep(0.0, side_feather, 1.0 - UV.x);
	float top_a = smoothstep(0.0, top_feather, UV.y);
	float bottom_a = smoothstep(0.0, bottom_feather, 1.0 - UV.y);
	float mask = left_a * right_a * top_a * bottom_a;
	COLOR = vec4(tex.rgb, tex.a * mask);
}
