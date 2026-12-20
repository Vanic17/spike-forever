shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D diffuse_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D gloss_map : filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.);
uniform float whiskers;
uniform float complexion;
uniform sampler2D dermis : filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform float exertion = 0.0;
instance uniform float reaction = 0.0;
uniform float hair_density;
uniform float buzz;
uniform vec4 stubble : source_color;
void fragment() {
	vec3 base = texture(diffuse_map,UV).rgb;
	vec3 grain = texture(normal_map,UV).rgb;
	float close = 1.0-smoothstep(2.4,8.0,length(VERTEX)*2.38/max(.01,abs(PROJECTION_MATRIX[1][1])));
	float brow = COLOR.r;
	float beard = COLOR.g*whiskers;
	float lids = COLOR.a;
	// The original scan has a very narrow neck strip. Sampling a dedicated
	// projection keeps pores and folds round when the player looks upward.
	vec2 neck_uv = vec2((UV2.x+.63)/.28,(1.64-UV2.y)*6.8);
	vec4 neck_detail = texture(dermis,neck_uv*3.1+vec2(.31,complexion));
	float neck_mask = 1.-smoothstep(1.595,1.635,UV2.y);
	float fold_line = 215.*(UV2.y-1.6)+1.4*cos(4.4*neck_uv.x);
	float tendon = smoothstep(.34,.86,cos(18.*neck_uv.x+6.*neck_uv.y));
	vec3 neck = mix(vec3(.415,.213,.141),textureLod(diffuse_map,UV,4.).rgb,.15);
	neck *= 1.+(.16*(neck_detail.b-.52)+.051*tendon+.024*cos(fold_line))*neck_mask;
	grain.xy = mix(grain.xy,vec2(.5,.5+.033*sin(fold_line))+.55*(neck_detail.xy-.5),neck_mask);
	vec3 skin = mix(neck,base*vec3(1.10,1.03,1.01),COLOR.b*(1.-neck_mask*.91));
	// Subtle vascular colour around the cheeks and ears. Skin variation
	// uses the authored pore map, fixed in UV space through expressions.
	float cheek = 1.-smoothstep(.005,.032,abs(UV2.y-1.731));
	float flush = (.023+.064*complexion+.055*exertion)*cheek;
	vec4 pores = texture(dermis,UV*14.5+vec2(complexion,.47*complexion));
	float skin_mask = (1.-max(beard,brow)) * close * COLOR.b;
	// Two scales of pigmentation, anchored to the head rather than the view.
	vec4 mottling = texture(dermis,UV*3.84+vec2(.77,complexion*.56));
	float patch = (mottling.b-.51)*skin_mask;
	skin *= vec3(1.+patch*.32,1.+patch*.52,1.+patch*.61);
	float speck = smoothstep(.46,.79,mottling.a)*cheek*skin_mask;
	skin *= 1.-vec3(.29,.36,.38)*speck*(.46+.54*complexion);
	float forehead = smoothstep(1.76,1.79,UV2.y);
	float drops = smoothstep(.23,.71,mottling.a);
	float sweat = max(pores.a,drops*.93)*skin_mask*(.27+.54*forehead+.32*exertion);
	grain.xy += (mottling.xy-.5)*skin_mask*(.27+.53*sweat);
	// Brow compression draws fine transverse lines at peak effort.
	float furrow = (UV2.y-1.796)*824.+2.8*sin(UV.x*18.);
	float pressure = exertion*(1.-smoothstep(.0,.015,abs(UV2.y-1.794)))*skin_mask;
	grain.y += .079*sin(furrow)*pressure;
	skin *= 1.-.081*pow(.5+.5*cos(furrow),3.)*pressure;
	grain.xy += (pores.rg-.5)*skin_mask*(.67+sweat);
	skin *= 1.+(pores.b-.51)*vec3(.39,.48,.54)*skin_mask;
	float detail = clamp((grain.x-.5)*.24,-.047,.047)*close*COLOR.b;
	skin *= tint.rgb * mix(.97,1.02,close) * lids;
	skin *= vec3(1.+flush,1.-flush*.52,1.-flush*.33)*(1.+detail);
	skin *= 1.-.19*(1.-smoothstep(1.532,1.608,UV2.y));
	float fibre = clamp(.68+(grain.x-.5)*close*2.7,.34,.94);
	ALBEDO = mix(skin,skin*.12+stubble.rgb*.31,max(brow*.69,beard*fibre));
	float variation = (pores.b-.5)*.009*close;
	// The lip crease opens on the exertion target. The wet inner
	// surface catches light at the rim and falls into shade at its centre.
	float dx = abs(UV.x-.5);
	float dy = UV.y-(.4662-.0038*smoothstep(.0,.042,dx));
	float mouth = 1.-smoothstep(.019,.046,dx);
	float opening = clamp(exertion+.52*reaction,0.,1.);
	float fold = 1.-smoothstep(.0007,.00195+.003*opening,abs(dy));
	float cavity = mouth*fold*smoothstep(.05,.70,opening);
	ALBEDO = mix(ALBEDO,vec3(.029,.006,.005),cavity*.96);
	// The lip edge catches light while the back of the mouth stays dark.
	float lip_edge = mouth*(1.-smoothstep(.0012,.0038,abs(dy-.005)));
	ALBEDO *= 1.+vec3(.096,.03,.035)*lip_edge;
	float fade = smoothstep(-.005, .012 + .041*(1.-smoothstep(1.72,1.827,UV2.y)),UV2.x+variation);
	float scalp = fade*hair_density*mix(.91,1.,smoothstep(1.711,1.817,UV2.y));
	scalp = clamp(scalp*(1.+buzz*(.5-pores.b)*.32*close),0.,1.);
	ALBEDO = mix(ALBEDO,stubble.rgb*.55,scalp);
	// The scalp in the source portrait contains a baked buzz cut. Cover
	// it consistently even on the crown under longer locks.
	float crown = smoothstep(1.81,1.857,UV2.y);
	ALBEDO = mix(ALBEDO,stubble.rgb*.61,crown*hair_density*.89);
	if (UV2.x < -.7) {
		ALBEDO = (vec3(.014,.007,.004)+stubble.rgb*.28)*lids;
	}
	if (UV2.x < -.85) {
		ALBEDO = vec3(.018,.009,.005) + stubble.rgb*.12;
	}
	AO = lids;
	NORMAL_MAP = grain;
	NORMAL_MAP_DEPTH = max(COLOR.b,.63*neck_mask)*mix(.18,.86,close);
	float surface = .535+.28*(texture(gloss_map,UV).r-.5);
	surface -= .055*forehead + .055*exertion + .29*sweat + .063*lip_edge;
	surface += .10*(brow+beard+scalp)+.1*(.51-pores.b)+.24*cavity;
	ROUGHNESS = mix(.76,clamp(surface,.34,.72),close);
	SPECULAR = 0.0;
}
void light() {
	// Finite, broad highlights. Integrated response for subpixel faces.
	float nl = clamp(dot(NORMAL,LIGHT),-1.,1.);
	float wrapped = max(0.,(nl+.19)/1.19);
	vec3 scatter = mix(vec3(max(nl,0.)),vec3(wrapped),vec3(.62,.32,.18));
	DIFFUSE_LIGHT += scatter * ATTENUATION * LIGHT_COLOR / PI;
	float facing = clamp(dot(reflect(-LIGHT,NORMAL),VIEW),0.,1.);
	float gloss = 1.-smoothstep(.45,.76,ROUGHNESS);
	float film = 1.-smoothstep(.34,.545,ROUGHNESS);
	float broad = pow(facing,14.)*.086*gloss;
	float wet = pow(facing,55.)*.145*film;
	float highlight = min(.18,broad+wet)*max(nl,0.);
	SPECULAR_LIGHT += highlight*ATTENUATION*LIGHT_COLOR/PI;
}
