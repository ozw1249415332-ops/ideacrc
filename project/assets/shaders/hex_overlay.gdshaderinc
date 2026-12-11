// 六边形战术网格叠加（地形与水面共用）：网格细线、移动/攻击高亮、悬停与选中描边。
// 高亮数据由 GDScript 写入 overlay_tex（每个轴向坐标一个像素），完全贴合起伏地表，不会穿插或悬空。

uniform sampler2D overlay_tex : filter_nearest, repeat_disable;
uniform sampler2D mask_tex : filter_nearest, repeat_disable;
uniform vec2 overlay_origin = vec2(0.0);
uniform vec2 overlay_size = vec2(1.0);
uniform vec2 hover_axial = vec2(9999.0);
uniform float hover_on = 0.0;
uniform vec2 selected_axial = vec2(9999.0);
uniform float selected_on = 0.0;
uniform float grid_alpha = 0.16;

vec2 hex_axial_round(vec2 fr) {
	float q = fr.x;
	float r = fr.y;
	float s = -q - r;
	float rq = round(q);
	float rr = round(r);
	float rs = round(s);
	float dq = abs(rq - q);
	float dr = abs(rr - r);
	float ds = abs(rs - s);
	if (dq > dr && dq > ds) {
		rq = -rr - rs;
	} else if (dr > ds) {
		rr = -rq - rs;
	}
	return vec2(rq, rr);
}

// 返回 xy = 轴向坐标，z = 到所在六边形边缘的距离（边缘 0，中心约 0.866）
vec3 hex_locate(vec2 p) {
	float sq3 = 1.7320508;
	vec2 fr = vec2(sq3 / 3.0 * p.x - p.y / 3.0, 2.0 / 3.0 * p.y);
	vec2 ax = hex_axial_round(fr);
	vec2 c = vec2(sq3 * (ax.x + ax.y * 0.5), 1.5 * ax.y);
	vec2 lp = p - c;
	float d0 = abs(lp.x);
	float d1 = abs(dot(lp, vec2(0.5, 0.8660254)));
	float d2 = abs(dot(lp, vec2(-0.5, 0.8660254)));
	return vec3(ax, 0.8660254 - max(d0, max(d1, d2)));
}

vec4 hex_fetch(sampler2D t, vec2 ax) {
	ivec2 ip = ivec2(round(ax - overlay_origin));
	if (ip.x < 0 || ip.y < 0 || ip.x >= int(overlay_size.x) || ip.y >= int(overlay_size.y)) {
		return vec4(0.0);
	}
	return texelFetch(t, ip, 0);
}

void hex_apply_overlay(vec2 wxz, float flatness, float t, inout vec3 albedo, inout vec3 emission) {
	vec3 hl = hex_locate(wxz);
	vec2 ax = hl.xy;
	float ed = hl.z;

	float mask = hex_fetch(mask_tex, ax).r;
	float line = 1.0 - smoothstep(0.0, 0.03, ed);
	albedo = mix(albedo, vec3(1.0, 0.95, 0.80), line * grid_alpha * mask * flatness);

	vec4 ov = hex_fetch(overlay_tex, ax);
	if (ov.a > 0.001) {
		float border = 1.0 - smoothstep(0.025, 0.10, ed);
		float fill = ov.a * 0.24;
		float amt = clamp(fill + border * min(1.0, ov.a * 1.6) * 0.75, 0.0, 1.0) * flatness;
		albedo = mix(albedo, ov.rgb, amt);
		emission += ov.rgb * border * 0.22 * ov.a * flatness;
	}

	float pulse = 0.65 + 0.35 * sin(t * 5.0);
	if (hover_on > 0.5 && distance(ax, hover_axial) < 0.1) {
		float hb = 1.0 - smoothstep(0.02, 0.11, ed);
		vec3 gold = vec3(1.0, 0.86, 0.42);
		albedo = mix(albedo, gold, (hb * 0.9 + 0.10) * flatness);
		emission += gold * hb * 0.75 * pulse * flatness;
	}
	if (selected_on > 0.5 && distance(ax, selected_axial) < 0.1) {
		float sb = 1.0 - smoothstep(0.05, 0.14, ed);
		vec3 red = vec3(0.95, 0.34, 0.26);
		albedo = mix(albedo, red, sb * 0.85 * flatness);
		emission += red * sb * 0.5 * flatness;
	}
}
