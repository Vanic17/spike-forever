shader_type spatial;
render_mode cull_disabled;
// The knit axis follows the original rest pose even during deep flexion.
// Positive distances encode a sock. Negative ones encode a pad or sleeve.
void fragment() {
	float y = UV2.x;
	float sock = step(0.,UV2.y);
	float hem = mix(-UV2.y-.01,UV2.y,sock);
	float binding = 1.-smoothstep(.017,.023,hem);
	float detail = 1.-smoothstep(3.,8.,length(VERTEX)*2.38/max(.01,abs(PROJECTION_MATRIX[1][1])));
	float foam = 1.-smoothstep(.048,.067,abs(y-.535));
	float thread = mix(172.,255.,sock)*UV.x;
	float rib = sin(thread*6.283)*(1.-smoothstep(.16,.54,fwidth(thread)));
	float cross_thread = 378.*y;
	float weft = sin(cross_thread*6.283)*(1.-smoothstep(.16,.54,fwidth(cross_thread)));
	float rings = abs(abs(hem-.016)-.004);
	float stitch = (1.-smoothstep(.00045,.00165,rings))*detail;
	float ankle = 1.-smoothstep(0.,.062,abs(y-.192));
	float crease = .5+.5*sin(191.*y+21.*UV.x);
	float joint = abs(abs(y-.535)-.022);
	float segment = (1.-smoothstep(.0004,.0032,joint))*(1.-sock);
	float outline = (1.-smoothstep(.001,.004,abs(abs(y-.535)-.060)))*(1.-sock);
	float seam = (.34*outline+.20*segment)*detail;
	float shade = 1.-.18*binding-.17*ankle*(1.-crease)-seam;
	shade += .31*stitch+.055*rib*(1.+binding)+.056*weft;
	shade += (1.-sock)*(.15*foam-.07);
	ALBEDO = COLOR.rgb*shade;
	NORMAL_MAP = vec3(.5+.13*rib,.5+.093*weft+.19*seam-.11*stitch,1.);
	NORMAL_MAP_DEPTH = .58*detail;
	ROUGHNESS = clamp(.78+.09*sock-.08*foam+.05*weft,.55,.94);
	SPECULAR = .19;
	AO = 1.-.16*binding-seam;
}