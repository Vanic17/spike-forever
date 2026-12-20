shader_type spatial;
render_mode cull_back;
uniform sampler2D iris : source_color, filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D sclera : source_color, filter_linear_mipmap_anisotropic,repeat_disable;
uniform bool ocular_finish109 = false;
uniform bool ocular_finish110 = false;
void fragment(){
	vec2 centered=UV-vec2(.5);
	float radius=length(centered);
	float edge=max(fwidth(radius),.002);
	float iris_mask=1.0-smoothstep(.225-edge,.225+edge,radius);
	vec3 white=texture(sclera,UV).rgb;
	vec3 colored=texture(iris,clamp(centered/.45+vec2(.5),vec2(.0),vec2(1.0))).rgb;
	ALBEDO=mix(white,colored,iris_mask);
	ROUGHNESS=.16;SPECULAR=.5;
	CLEARCOAT=.4;
	if (ocular_finish109) {
		float limbus = smoothstep(.159, .223, radius);
		colored *= mix(1.04, 0.64, limbus);
		white *= vec3(.83, .82, .79);
		ALBEDO = mix(white, colored, iris_mask);
		ROUGHNESS = .25;
		CLEARCOAT = .23;
		CLEARCOAT_ROUGHNESS = .21;

	}
	if (ocular_finish110) {
		float pupil = 1.0-smoothstep(.071-edge,.082+edge,radius);
		float limbus = smoothstep(.176,.222,radius);
		float iris_falloff = 1.0-smoothstep(.035,.225,radius);
		vec3 natural_white = mix(white, vec3(.84,.80,.74), .36);
		vec3 natural_iris = colored * mix(.72,1.10,iris_falloff) * mix(1.0,.68,limbus);
		natural_iris = mix(natural_iris, vec3(.018,.013,.010), pupil);
				float iris_edge = 1.0-smoothstep(.174-edge,.174+edge,radius);
		ALBEDO = mix(natural_white,natural_iris,iris_edge);

		ROUGHNESS=.19;
		SPECULAR=.46;
		CLEARCOAT=.34;
		CLEARCOAT_ROUGHNESS=.16;

	}
	float distance_blend = smoothstep(2.5, 6.0, length(VERTEX));
	ALBEDO = mix(ALBEDO, vec3(.064,.039,.025), distance_blend);
	SPECULAR = mix(.26, .0, distance_blend);
	CLEARCOAT = 0.;
	ROUGHNESS = mix(.35,.8,distance_blend);
}