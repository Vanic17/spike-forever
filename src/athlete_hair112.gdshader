shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform vec4 pigment : source_color;
void fragment() {
	// Fibres narrow towards the tip. Integrate strand detail when several
	// are projected onto the same pixel to avoid sparkling silhouettes.
	float fine = 1.-smoothstep(.06,.31,fwidth(UV.x));
	float strand = .85+.15*fine*cos(18.84956*UV.x+UV.y);
	float amount = COLOR.r*strand*(.72+.48*UV.y);
	float crown = pow(clamp((mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL)).y,0.,1.),3.);
	float cuticle = (.35+.65*COLOR.r)*strand*smoothstep(.05,.70,UV.y);
	ALBEDO = pigment.rgb*amount+vec3(.032,.030,.028)*cuticle*crown;
	ROUGHNESS = .65+.12*(1.-UV.y);
	SPECULAR = 0.;
}
void light() {
	float nl=max(0.,dot(NORMAL,LIGHT));
	float facing = max(0.,dot(reflect(-LIGHT,NORMAL),VIEW));
	DIFFUSE_LIGHT += (.13+.87*nl)*LIGHT_COLOR*ATTENUATION/PI;
	float sheen = min(.049,pow(facing,8.)*.047*nl);
	SPECULAR_LIGHT += sheen*LIGHT_COLOR*ATTENUATION/PI;
}
