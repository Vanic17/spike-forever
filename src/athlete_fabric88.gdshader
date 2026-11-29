shader_type spatial;
render_mode cull_disabled;
uniform sampler2D fabric : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D fabric_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D identity : source_color, filter_linear, repeat_disable;
uniform vec4 ink : source_color = vec4(1.0);
uniform float visual_detail85=0.0;
uniform sampler2D fabric_micro85 : hint_normal, filter_linear_mipmap_anisotropic;
#include "res://src/athlete_fabric109.gdshaderinc"
void fragment() {
	vec3 cloth = texture(fabric, UV).rgb;
	vec4 print_pixel = texture(identity, clamp(UV2, vec2(0.0), vec2(1.0)));
	float in_print = step(0.0,UV2.x)*step(UV2.x,1.0)*step(0.0,UV2.y)*step(UV2.y,1.0);
	ALBEDO = mix(cloth, ink.rgb, print_pixel.a*in_print);
	ROUGHNESS = 0.86;
	NORMAL_MAP = texture(fabric_normal,UV).rgb;
	NORMAL_MAP_DEPTH = 0.45;
	if (textile109 && visual_detail85 > 0.0) {
		athlete_textile(UV, visual_detail85, print_pixel.a * in_print, ALBEDO, NORMAL_MAP, NORMAL_MAP_DEPTH, ROUGHNESS, SPECULAR, ANISOTROPY);
		ANISOTROPY_FLOW = vec2(0.0, 1.0);
	} else if(visual_detail85>0.0){
		vec2 weave_uv=UV*5.0;
		float footprint=max(length(dFdx(weave_uv*1024.0)),length(dFdy(weave_uv*1024.0)));
		float detail=1.0-smoothstep(0.7,2.5,footprint);
		vec3 micro=texture(fabric_micro85,weave_uv).rgb;
		NORMAL_MAP.xy+=(micro.xy-vec2(0.5))*0.38*detail;
		NORMAL_MAP_DEPTH=0.58;
		ROUGHNESS=0.72+0.16*micro.b;
		SPECULAR=mix(0.20,0.34,print_pixel.a*in_print);
		ROUGHNESS=mix(ROUGHNESS,0.48,print_pixel.a*in_print);
		ANISOTROPY=0.20;ANISOTROPY_FLOW=vec2(0.0,1.0);
		RIM=0.025;RIM_TINT=0.4;
	}
}
