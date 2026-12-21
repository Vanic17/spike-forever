shader_type spatial;
render_mode cull_disabled;
uniform sampler2D fabric : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D fabric_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D identity : source_color, filter_linear, repeat_disable;
uniform vec4 ink : source_color = vec4(1.0);
uniform float visual_detail85=0.0;
uniform sampler2D fabric_micro85 : hint_normal, filter_linear_mipmap_anisotropic;
#include "res://src/athlete_fabric109.gdshaderinc"
instance uniform vec2 fabric_motion = vec2(0.0);
instance uniform vec3 fabric_pose;
varying float fold_slope;
void vertex() {
	fold_slope=0.;
	if (textile109 && visual_detail85>=2.) {
		float x=abs(VERTEX.x);
		float lift_arm=mix(fabric_pose.x,fabric_pose.y,smoothstep(-.08,.08,VERTEX.x));
		float shoulder=smoothstep(.08,.20,x)*(1.-smoothstep(.26,.36,x))*smoothstep(1.20,1.42,VERTEX.y);
		float cuff=smoothstep(.23,.30,x)*(1.-smoothstep(.33,.39,x))*smoothstep(1.1,1.22,VERTEX.y);
		float waist=smoothstep(1.01,1.12,VERTEX.y)*(1.-smoothstep(1.16,1.33,VERTEX.y))*(1.-smoothstep(.13,.21,x));
		float tension=lift_arm*(shoulder+.72*cuff)+waist*(fabric_pose.z+.22*lift_arm);
		float phase=103.*(VERTEX.y+x*(.21+.53*cuff))+2.*lift_arm+sin(28.*VERTEX.x);
		float ridge=.5+.5*sin(phase);
		VERTEX+=NORMAL*(.004*tension*ridge*ridge);
		fold_slope=tension*cos(phase)*ridge;
	}
	if (textile109 && visual_detail85 >= 2.0 && COLOR.g > .001 && COLOR.b < 1.0) {
		float wave = sin(6.283185*COLOR.b+fabric_motion.y);
		float lift = COLOR.g*(.006 + fabric_motion.x*(.004+.004*wave));
		VERTEX += NORMAL*lift;
		VERTEX.y += COLOR.g*fabric_motion.x*.006;
	}
}
void fragment() {
	vec3 cloth = texture(fabric, UV).rgb;
	vec2 print_uv = clamp(UV2,vec2(0.),vec2(1.));
	vec4 print_pixel = texture(identity,print_uv);
	float close_detail = (1.-smoothstep(3.,7.,length(VERTEX)*2.38/max(.01,abs(PROJECTION_MATRIX[1][1]))))*step(1.5,visual_detail85);
	if (textile109 && close_detail>0.) {
		// Restore contrast at the photographic print edges from this kit's
		// own atlas. Keep unprinted fabric and folds on the same UV island.
		vec2 px=1.35/vec2(textureSize(fabric,0));
		vec3 surround=texture(fabric,UV+px).rgb+texture(fabric,UV-px).rgb;
		surround+=texture(fabric,UV+vec2(px.x,-px.y)).rgb+texture(fabric,UV+vec2(-px.x,px.y)).rgb;
		cloth=clamp(cloth+clamp(cloth-surround*.25,vec3(-.048),vec3(.07))*.75*close_detail,vec3(.002),vec3(1.));
	}
	float in_print = step(0.0,UV2.x)*step(UV2.x,1.0)*step(0.0,UV2.y)*step(UV2.y,1.0);
	// The jersey print is a viewport texture with no mip chain. Sample
	// along the projected pixel footprint to keep digits steady in motion.
	vec2 dx=dFdx(print_uv)*.285;
	vec2 dy=dFdy(print_uv)*.285;
	if (in_print>.5 && visual_detail85>=2.) {
		float ink_coverage=texture(identity,print_uv+dx+dy).a+texture(identity,print_uv+dx-dy).a;
		ink_coverage+=texture(identity,print_uv-dx+dy).a+texture(identity,print_uv-dx-dy).a;
		print_pixel.a=mix(print_pixel.a,ink_coverage*.25,.78*(1.-close_detail));
	}
	ALBEDO = mix(cloth, ink.rgb, print_pixel.a*in_print);
	ROUGHNESS = 0.86;
	NORMAL_MAP = texture(fabric_normal,UV).rgb;
	NORMAL_MAP_DEPTH = 0.45;
	if (textile109 && visual_detail85 > 0.0) {
		athlete_textile(UV, visual_detail85, print_pixel.a * in_print, ALBEDO, NORMAL_MAP, NORMAL_MAP_DEPTH, ROUGHNESS, SPECULAR, ANISOTROPY);
		// Broad folds on the tension lines of the skinned jersey.
		float seam = (1.0-COLOR.r)*smoothstep(.5,2.0,visual_detail85);
		float facing = max(dot(NORMAL,VIEW),0.0);
		// Keep panel depth and soft compression folds legible from the end line.
		float drape = COLOR.g*step(1.5,visual_detail85);
		float compression = smoothstep(.44,.94,sin(6.283185*COLOR.b))*drape;
		ALBEDO *= (1.0-.49*seam)*(1.-.063*compression);
		// Vertex alpha stores the distance to the nearest sewn panel edge.
		float mm = 26.*COLOR.a;
		float piping=1.-smoothstep(0.,2.8,mm);
		float stitch=1.-smoothstep(.2,.87,abs(mm-3.1));
		float frequency=dot(UV,vec2(427.,392.));
		float fade=1.-smoothstep(.18,.53,fwidth(frequency));
		float loop_thread=.56+fade*.44*sin(6.283*frequency);
		float border=stitch*loop_thread;
		ALBEDO *= 1.+(.16*border-.21*piping)*close_detail;
		NORMAL_MAP.xy+=vec2(.055,-.035)*close_detail*(border-piping);
		ROUGHNESS=mix(ROUGHNESS,.76,close_detail*piping);
		if (!FRONT_FACING) ALBEDO *= .40;
		// Broad tension ripples follow the garment UVs and fade with distance.
		float wave=UV.y*147.+5.*sin(UV.x*27.)+1.6*sin(UV.y*42.)+2.3*sin(48.*UV.x+21.*UV.y);
		float tension=close_detail*(1.-smoothstep(.28,1.2,fwidth(wave)));
		float ridge=sin(wave)*.5+.5;
		float crease=ridge*ridge*ridge*tension;
		ALBEDO*=1.-.16*crease;
		// Darken recessed fibres while keeping raised yarn and transfer ink distinct.
		float yarn=texture(fabric_micro85,UV*3.1).r;
		ALBEDO*=1.+.26*(yarn-.52)*close_detail*(1.-in_print*print_pixel.a);
		NORMAL_MAP.xy+=vec2(.051,.092)*cos(wave)*ridge*ridge*tension;
		ROUGHNESS=clamp(ROUGHNESS+.065*crease,.36,.95);
		float threads = smoothstep(.05,.45,1.0-facing);
		ROUGHNESS = mix(ROUGHNESS,.51,threads*.3);
		RIM = .16 * threads;
		RIM_TINT = .78;
		AO = COLOR.r;
		AO_LIGHT_AFFECT = 0.62;
		ANISOTROPY_FLOW = vec2(0.0, 1.0);
	} else if(visual_detail85>0.0){
		vec2 weave_uv=UV*4.65;
		float footprint=max(length(dFdx(weave_uv*1024.0)),length(dFdy(weave_uv*1024.0)));
		float detail=1.0-smoothstep(0.7,2.5,footprint);
		vec3 micro=texture(fabric_micro85,weave_uv).rgb;
		NORMAL_MAP.xy+=(micro.xy-vec2(0.5))*0.38*detail;
		NORMAL_MAP.xy+=vec2(.055,.14)*fold_slope;
		ALBEDO*=1.-.068*abs(fold_slope);
		NORMAL_MAP_DEPTH=0.58;
		ROUGHNESS=0.80+0.08*micro.b;
		SPECULAR=0.17;
		RIM=0.08;RIM_TINT=0.4;
	}
}
