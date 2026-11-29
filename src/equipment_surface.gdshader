shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Shared construction finishes for the existing post and stand geometry.
// The rounded highlight on the vinyl is a normal adjustment only.
uniform vec4 pigment : source_color = vec4(0.24, 0.30, 0.34, 1.0);
uniform sampler2D artwork : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform int finish = 0;
uniform float visual_detail = 2.0;
uniform vec3 half_extent = vec3(0.0);

varying vec3 local_point;
varying vec3 local_normal;

void vertex() {
	local_point = VERTEX;
	local_normal = NORMAL;
}

float micro_visibility(vec2 frequency) {
	return 1.0 - smoothstep(0.28, 0.85, max(length(dFdx(frequency)), length(dFdy(frequency))));
}

void fragment() {
	vec3 oriented_normal = normalize(local_normal);
	vec3 albedo = pigment.rgb;
	float roughness = 0.53;
	float metallic = 0.0;
	float coat = 0.0;
	vec2 grain = UV * vec2(96.0, 136.0);
	float texture_gain = smoothstep(0.5, 2.0, visual_detail);
	float grain_visibility = micro_visibility(grain) * texture_gain;
	float grain_crest = sin(grain.x * 6.283185) * sin(grain.y * 6.283185);
	vec3 normal_detail = vec3(0.5 + 0.029 * grain_crest * grain_visibility, 0.5, 1.0);
	if (finish == 0) {
		// Heat-welded padding has satin lobes and a double stitched seam.
		vec3 edge_distance = max(half_extent - abs(local_point), vec3(0.0));
		vec3 edge_weight = 1.0 - smoothstep(vec3(0.001), vec3(0.017), edge_distance);
		vec3 corner = edge_weight * sign(local_point) * (1.0 - abs(oriented_normal));
		vec3 same_space = normalize(oriented_normal + corner * 0.87);
		NORMAL = normalize(mat3(VIEW_MATRIX * MODEL_MATRIX) * same_space);
		float panel_distance = dot(edge_distance.xz, abs(oriented_normal.zx));
		float seam = exp(-pow((panel_distance - 0.012) / 0.0016, 2.0));
		float stitches = 0.5 + 0.5 * cos(local_point.y * 975.0);
		float stitching = seam * mix(0.62, stitches, micro_visibility(vec2(local_point.y * 155.0, 0.0)));
		float weld_edge = exp(-pow((panel_distance - 0.016) / 0.0045, 2.0));
		float vertical_face = 1.0 - abs(oriented_normal.y);
		albedo *= 1.0 + (stitching * 0.13 - weld_edge * 0.10) * vertical_face;
		albedo *= 1.0 + 0.016 * grain_crest * grain_visibility;
		roughness = 0.48 + weld_edge * 0.13 * vertical_face;
		coat = 0.18;
	} else if (finish == 1) {
		// A soft satin lobe for the powder coated stand and hand rails.
		roughness = 0.39 + grain_crest * grain_visibility * 0.05;
		coat = 0.25;
	} else if (finish == 2) {
		// Anodized/brushed hardware, distinct from the painted parts.
		vec2 brush = UV * vec2(195.0, 11.2);
		float brush_fade = micro_visibility(brush) * texture_gain;
		float brushed = sin(brush.x * 6.283185 + sin(brush.y * 6.283185));
		normal_detail.x += brushed * brush_fade * 0.055;
		roughness = 0.33 + brushed * brush_fade * 0.055;
		metallic = 0.76;
	} else if (finish == 3) {
		// Use the supplied artwork as color, without baking lighting into it.
		albedo = texture(artwork, UV).rgb;
		roughness = 0.49 + grain_crest * grain_visibility * 0.04;
		coat = 0.13;
	} else {
		albedo *= 1.0 + grain_crest * grain_visibility * 0.08;
		roughness = 0.88;
		normal_detail.xy += vec2(grain_crest, sin(grain.y * 6.283185)) * grain_visibility * 0.04;
	}
	ALBEDO = albedo;
	ROUGHNESS = roughness;
	SPECULAR = 0.37;
	METALLIC = metallic;
	CLEARCOAT = coat;
	CLEARCOAT_ROUGHNESS = 0.36;
	NORMAL_MAP = normal_detail;
	NORMAL_MAP_DEPTH = 0.38 * texture_gain;
}
