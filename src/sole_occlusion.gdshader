shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled;

varying float strength;

void vertex() {
	strength = INSTANCE_CUSTOM.x;
}

void fragment() {
	vec2 sole = (UV - vec2(0.5)) * 2.0;
	float edge = length(sole);
	ALBEDO = vec3(0.021, 0.027, 0.04);
	float opacity = strength * (1.0 - smoothstep(0.12, 0.92, edge));
	if (opacity < 0.003) { discard; }
	ALPHA = opacity;
}
