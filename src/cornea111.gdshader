shader_type spatial;
render_mode specular_disabled;
uniform float phase;
uniform vec2 gaze;
uniform float convergence;
uniform float iris_tone;
uniform float sclera_tone = 1.;
void fragment() {
	float close = 1.-smoothstep(2.4,8.,length(VERTEX)*2.38/max(.01,abs(PROJECTION_MATRIX[1][1])));
	// Anatomical coordinates stay locked to the socket as the iris turns.
	float edge = smoothstep(5.2,13.4,abs(UV2.x));
	float top = 3.64 - .023*UV2.x*UV2.x + .079*UV2.x;
	float bottom = -4.25 + .024*UV2.x*UV2.x + .048*UV2.x;
	float clearance = min(top-UV2.y,UV2.y-bottom);
	float lid = mix(.18,1.,smoothstep(-.45,5.75,top-UV2.y));
	// The lash line casts a soft shadow down the curved corneal surface.
	float lash = (1.-smoothstep(-.48,1.43,top-UV2.y))*(1.-edge*.57);
	float water = 1.-smoothstep(.0,1.35,abs(UV2.y-bottom-.26));
	float tear = 1.-smoothstep(.6,3.8,length(vec2(UV2.x+11.7,UV2.y+.83)));
	vec2 d = (UV-vec2(.5,.501))*2.;
	float t = TIME+phase;
	// The physical U axis points toward each temple. Its derivative
	// relative to the UV map distinguishes the left and right globes.
	float side = sign(dot(vec2(dFdx(UV.x),dFdy(UV.x)),vec2(dFdx(UV2.x),dFdy(UV2.x))));
	d.x += side*convergence;
	d -= gaze + vec2(.007*tanh(4.*sin(t*2.7)+sin(t*4.1)),.005*sin(t*3.1));
	// Both eye meshes resolve about 17.8 mm per texture unit. Project
	// a 12 mm iris onto the cornea, foreshortened during side glances.
	vec2 turn = gaze - vec2(side*convergence,0.);
	d += turn * (3.3*dot(d,turn));
	float r = length(d);
	float half_pixel = clamp(fwidth(r)*.52,.005,.063);
	float iris = 1.-smoothstep(.339-half_pixel,.346+half_pixel,r);
	float angle = atan(d.y,d.x+.00001);
	float pupil = .128+.010*sin(phase)+.006*sin(t*1.6);
	float weight = 1.-smoothstep(.024,.135,fwidth(angle));
	float rays = sin(angle*49.+sin(angle*13.)*2.+r*13.)+.46*sin(angle*115.+r*32.);
	float cloud = sin(angle*11.+cos(angle*5.2+r*21.));
	float fabric = 1.+(.28*weight*rays+.16*cloud)*close;
	float inner = 1.-smoothstep(.161,.265+.015*cloud,r);
	vec3 pigment = mix(vec3(.054,.022,.010),vec3(.138,.071,.032),iris_tone);
	pigment = mix(pigment,vec3(.083,.138,.134),smoothstep(.64,.99,iris_tone));
	pigment = mix(pigment,vec3(.166,.076,.024),inner*.53);
	pigment *= fabric*(1.-.77*smoothstep(.261,.346,r));
	pigment = mix(vec3(.003,.002,.001),pigment,smoothstep(pupil-half_pixel,pupil+half_pixel,r));
	vec3 sclera = mix(vec3(.34,.317,.307),vec3(.244,.158,.136),edge);
	vec3 eye = mix(sclera*sclera_tone,pigment,iris);
	eye *= .63+.37*smoothstep(-.76,1.08,clearance);
	eye = mix(eye,vec3(.206,.074,.044),tear*.76);
	eye *= lid;
	// Finite paired reflections of the arena ceiling and a thin tear film.
	vec3 ref = reflect(-VIEW,NORMAL);
	vec2 window = (ref.xy-vec2(-.28,.32))*vec2(.72,1.6);
	float glint = (1.-smoothstep(.032,.119,length(window)))*.85
		+(1.-smoothstep(.015,.056,length(window-vec2(.19,.008))))*.47;
	// A curved lower meniscus holds a dim reflection even as the head
	// turns away from the ceiling panels. Fade before subpixel aliasing.
	float resolved = 1.-smoothstep(.42,1.42,fwidth(UV2.y));
	float film = .16*water*(1.-edge)*smoothstep(-.58,.2,ref.x);
	float rim = 1.-smoothstep(.07,.34,abs(UV2.y-bottom-.56));
	film += .16*rim*resolved*(1.-edge);
	vec2 strip = (ref.xy-vec2(.13,.25))*vec2(.66,2.4);
	glint += .39*(1.-smoothstep(.018,.085,length(strip)))*resolved;
	float sky = .036*smoothstep(.04,.64,ref.y)*(1.-edge)*smoothstep(.10,.30,r);
	// Softbox reflections projected on the corneal dome.
	vec2 dome=d+vec2(.095,.075)+ref.xy*.042;
	float panel=1.-smoothstep(.032,.095+half_pixel,length(dome*vec2(.74,1.4)));
	float secondary=1.-smoothstep(.01,.046+half_pixel,length(dome-vec2(.146,.016)));
	glint+=(1.-smoothstep(.03,.095,fwidth(r)))*(.38*panel+.14*secondary)*smoothstep(.0,1.,clearance);
	eye*=mix(.59,1.,smoothstep(.1,2.4,clearance));
	eye = mix(eye,vec3(.78,.83,.88),min(.86,glint+film+sky)*close);
	eye *= 1.-lash*close*.69;
	ALBEDO = mix(vec3(.11,.083,.061),eye,.67+.33*close);
	ROUGHNESS = mix(.82,.31,close);
	SPECULAR = 0.;
}
void light() {
	DIFFUSE_LIGHT += max(dot(NORMAL,LIGHT),0.)*LIGHT_COLOR*ATTENUATION/PI;
	float spot = pow(clamp(dot(reflect(-LIGHT,NORMAL),VIEW),0.,1.),96.);
	SPECULAR_LIGHT += spot*(1.-smoothstep(.31,.71,ROUGHNESS))*.095*LIGHT_COLOR*ATTENUATION/PI;
}
