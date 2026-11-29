shader_type spatial;
render_mode unshaded, depth_draw_never, cull_back, shadows_disabled;

varying vec2 local_ground;

void vertex() {
	local_ground = VERTEX.xz;
}

void fragment() {
	float radius = length(local_ground) / 0.13;
	ALBEDO = vec3(0.025, 0.035, 0.052);
	float height_fade = 1.0 / (1.0 + max(0.0, MODEL_MATRIX[0].x - 1.0) * 5.0);
	float opacity = 0.49 * height_fade * (1.0 - smoothstep(0.12, 0.94, radius));
	if (opacity < 0.003) { discard; }
	ALPHA = opacity;
}
