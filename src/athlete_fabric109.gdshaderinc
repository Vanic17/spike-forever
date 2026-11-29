uniform bool textile109 = false;
uniform sampler2D textile_roughness109 : filter_linear_mipmap_anisotropic, repeat_disable;

void athlete_textile(vec2 uv, float detail_level, float lettering, inout vec3 color, inout vec3 normal_sample, inout float normal_depth, inout float roughness, inout float specular, inout float fiber_alignment) {
	vec2 knit_uv = uv * vec2(415.0, 290.0);
	float pixel_coverage = max(fwidth(knit_uv.x), fwidth(knit_uv.y));
	float knit_visibility = (1.0 - smoothstep(0.23, 0.78, pixel_coverage)) * min(detail_level, 1.0);
	float warp = sin(knit_uv.x * 6.2831853);
	float weft = sin(knit_uv.y * 6.2831853 + warp * 0.45);
	float interlace = warp * weft;
	float tex_roughness = texture(textile_roughness109, uv).r;
	// The ink lies on the yarn. A different gloss makes lettering read as print.
	float weave = knit_visibility * mix(1.0, 0.26, lettering);
	color *= 1.0 + 0.070 * interlace * weave;
	normal_sample.xy += vec2(warp, weft) * (0.075 * weave);
	normal_depth = mix(0.67, 0.40, lettering);
	roughness = mix(clamp(0.56 + 0.26 * tex_roughness + 0.037 * interlace * weave, 0.57, 0.90), 0.49, lettering);
	specular = mix(0.23, 0.36, lettering);
	fiber_alignment = 0.24 * (1.0 - lettering);
}
