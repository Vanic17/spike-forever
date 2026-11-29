shader_type spatial;

varying vec3 building_position;

void vertex() {
	building_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float grain(vec3 p) {
	vec3 cell = floor(p);
	vec3 local = fract(p);
	local = local * local * (3.0 - 2.0 * local);
	vec3 k = vec3(127.1, 311.7, 74.7);
	float a = dot(cell, k);
	vec4 n = vec4(a, a+k.x, a+k.y, a+k.x+k.y);
	vec4 layer0 = fract(sin(n) * 43758.5453);
	vec4 layer1 = fract(sin(n + k.z) * 43758.5453);
	vec4 blend = mix(layer0, layer1, local.z);
	return mix(mix(blend.x, blend.y, local.x), mix(blend.z, blend.w, local.x), local.y);
}

void fragment() {
	vec3 p = building_position;
	// Retain the original lower bowl cutout.
	if (abs(p.x) < 22.5 && abs(p.z) < 28.0 && p.y < 6.6) {
		discard;
	}
	float concrete = grain(p * 2.4) * .45 + grain(p * 12.0) * .24 + grain(p * .42) * .31;
	float distance_fade = 1.0 - smoothstep(.45, 1.65, length(fwidth(p * 45.0)));
	float surface_pore = grain(p * 45.0) * distance_fade;
	float tier = smoothstep(6.7, 12.2, p.y);
	ALBEDO = mix(vec3(.126, .146, .157), vec3(.086, .101, .12), tier)
		* (.78 + .31 * concrete + .12 * surface_pore);
	ROUGHNESS = mix(.73, .92, concrete);
	SPECULAR = .24;
}
