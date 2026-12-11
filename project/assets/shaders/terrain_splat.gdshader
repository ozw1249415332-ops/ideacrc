shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://assets/shaders/hex_overlay.gdshaderinc"

uniform sampler2D tex_grass : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_dirt : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_rock : source_color, filter_linear_mipmap, repeat_enable;
uniform float uv_scale = 0.2;
uniform float rock_scale = 0.32;
uniform vec4 grass_tint : source_color = vec4(1.0);

varying vec3 v_wpos;
varying vec3 v_wnormal;

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 triplanar(sampler2D t, vec3 p, vec3 n, float s) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	return texture(t, p.zy * s).rgb * w.x + texture(t, p.xz * s).rgb * w.y + texture(t, p.xy * s).rgb * w.z;
}

void fragment() {
	vec3 n = normalize(v_wnormal);

	vec3 grass = texture(tex_grass, v_wpos.xz * uv_scale).rgb;
	vec3 grass_far = texture(tex_grass, v_wpos.xz * uv_scale * 0.29 + vec2(0.37, 0.11)).rgb;
	grass = mix(grass, grass_far, 0.35) * grass_tint.rgb;
	vec3 dirt = texture(tex_dirt, v_wpos.xz * uv_scale).rgb;
	vec3 rock = triplanar(tex_rock, v_wpos, n, rock_scale);

	float lum = dot(grass, vec3(0.333));
	float dirt_w = smoothstep(0.36, 0.64, COLOR.r + (lum - 0.42) * 0.7);
	vec3 col = mix(grass, dirt, dirt_w);

	float slope = 1.0 - n.y;
	float rock_w = max(smoothstep(0.20, 0.40, slope), smoothstep(0.35, 0.65, COLOR.g + (lum - 0.42) * 0.5));
	col = mix(col, rock, clamp(rock_w, 0.0, 1.0));
	col *= mix(1.0, 0.60, COLOR.b);

	vec3 emis = vec3(0.0);
	float flat_w = smoothstep(0.80, 0.93, n.y);
	hex_apply_overlay(v_wpos.xz, flat_w, TIME, col, emis);

	ALBEDO = col;
	EMISSION = emis;
	ROUGHNESS = mix(0.93, 0.82, rock_w);
	SPECULAR = 0.22;
}
