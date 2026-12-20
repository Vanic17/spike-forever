shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform sampler2D finish : repeat_enable, filter_linear_mipmap;
uniform float gain = 1.0;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 eye = normalize(CAMERA_POSITION_WORLD - world);
	vec2 grain = texture(finish,world.xz * vec2(.2083,.1639)).rg - .5;
	// Intersect the reflected view ray with the two rows of roof luminaires.
	vec2 ray = -eye.xz / max(.08, eye.y);
	vec2 roof = world.xz + 11.15 * ray + grain * vec2(.64,1.3);
	vec2 d = vec2(abs(abs(roof.x)-8.2),min(abs(abs(roof.y)-4.0),abs(abs(roof.y)-11.0)));
	vec2 blur = d / vec2(1.6,2.2);
	float halo = exp(-dot(blur,blur));
	float strip = exp(-d.y*d.y*2.7) * (1.0-smoothstep(.83,1.65,d.x));
	float fresnel = pow(1.0-eye.y,2.0);
	float bank = smoothstep(8.7,11.0,abs(roof.x)) * (1.0-smoothstep(11.0,14.0,abs(roof.x)));
	vec3 light = mix(vec3(.68,.81,1.0),vec3(1.0,.90,.76),step(0.0,roof.y));
	ALBEDO = light*(.115*halo+.19*strip+.029*bank)*gain*(.5+fresnel)*(1.0+.45*grain.x);
	ALPHA = 1.0;
}
