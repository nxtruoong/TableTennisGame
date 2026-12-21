shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform vec4 zone_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float fill_alpha : hint_range(0.0, 1.0) = 0.18;
uniform float rim_alpha : hint_range(0.0, 1.0) = 0.16;
uniform float rim_width : hint_range(0.02, 0.35) = 0.10;

void fragment() {
	vec2 centered = (UV - vec2(0.5)) * 2.0;
	float r = length(centered);
	if (r > 1.0) {
		discard;
	}

	float core_fade = (1.0 - smoothstep(0.55, 1.0, r)) * fill_alpha;
	float rim_inner = smoothstep(1.0 - rim_width * 1.6, 1.0 - rim_width * 0.55, r);
	float rim_outer = 1.0 - smoothstep(1.0 - rim_width * 0.45, 1.0, r);
	float rim_glow = rim_inner * rim_outer * rim_alpha;

	float final_alpha = clamp((core_fade + rim_glow) * zone_color.a, 0.0, 1.0);
	ALBEDO = zone_color.rgb;
	ALPHA = final_alpha;
}
