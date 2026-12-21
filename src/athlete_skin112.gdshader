shader_type spatial;
render_mode specular_disabled;
uniform sampler2D skin_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D pores : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color=vec4(1.);
void fragment() {
	float close=1.-smoothstep(2.4,8.,length(VERTEX)*2.38/max(.01,abs(PROJECTION_MATRIX[1][1])));
	vec4 detail=texture(pores,UV*35.);
	vec3 skin=texture(skin_map,UV).rgb;
	vec3 grain=texture(normal_map,UV).rgb;
	float capillary=(detail.b-.51)*close;
	float shadow=clamp(COLOR.r,.25,1.);
	ALBEDO=skin*tint.rgb*COLOR.rgb*(1.+capillary*vec3(.31,.44,.47));
	vec3 base=textureLod(skin_map,UV,3.6).rgb;
	ALBEDO*=1.+clamp((skin-base)/(base+.08),vec3(-.3),vec3(.3))*.53*close;
	vec4 moisture=texture(pores,UV*14.1+vec2(.2,.52));
	float bead=smoothstep(.15,.7,moisture.a)*close;
	float ceiling=smoothstep(.08,.85,(mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL)).y);
	float edge=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	ALBEDO+=vec3(.92,.96,1.)*(.029*ceiling+.052*edge+.065*bead)*mix(.45,1.,close)*shadow;
	AO=shadow;
	NORMAL_MAP=vec3(grain.xy+(detail.rg-.5)*.81*close,grain.z);
	NORMAL_MAP_DEPTH=mix(.37,.84,close);
	ROUGHNESS=mix(.59,clamp(.47-.08*capillary-.18*detail.a-.15*bead,.38,.62),close);
	SPECULAR=0.;
}
void light() {
	float nl=clamp(dot(NORMAL,LIGHT),-1.,1.);
	float wrapped=max(0.,(nl+.16)/1.16);
	vec3 scatter=mix(vec3(max(nl,0.)),vec3(wrapped),vec3(.60,.34,.23));
	DIFFUSE_LIGHT+=scatter*LIGHT_COLOR*ATTENUATION/PI;
	float rim=clamp(dot(reflect(-LIGHT,NORMAL),VIEW),0.,1.);
	float film=1.-smoothstep(.38,.72,ROUGHNESS);
	float broad=.145*pow(rim,10.)*film;
	float sweat=.10*pow(rim,49.)*film*film;
	SPECULAR_LIGHT+=min(.16,broad+sweat)*max(0.,nl)*LIGHT_COLOR*ATTENUATION/PI;
}