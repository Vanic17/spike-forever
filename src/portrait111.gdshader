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
instance uniform vec3 neck_pose;
void vertex() {
	float height=UV2.y;
	float band=smoothstep(1.55,1.598,height)*(1.-smoothstep(1.623,1.66,height));
	float radius=abs(NORMAL.x);
	float front=smoothstep(-.1,.8,NORMAL.z);
	float muscle=exp(-pow(abs(radius-.47-3.1*(height-1.58))*5.,2.));
	float compression=clamp(neck_pose.y+.6*neck_pose.z,0.,1.);
	float turn=clamp(-neck_pose.x*NORMAL.x,-1.,1.);
	float relief=.0038*muscle*(1.+turn)-.0018*front;
	relief+=.005*compression*(radius-.55*front)+.004*abs(turn);
	VERTEX+=NORMAL*band*relief;
}
void fragment() {
	vec3 base = texture(diffuse_map,UV).rgb;
	vec3 grain = texture(normal_map,UV).rgb;
	float close = 1.0-smoothstep(2.4,8.0,length(VERTEX)*2.38/max(.01,abs(PROJECTION_MATRIX[1][1])));
	// Feather the retouched boundary between the scan and the temple.
	float upper = smoothstep(1.774,1.793,UV2.y);
	float temple = smoothstep(.081,.138,abs(UV.x-.5))*smoothstep(1.738,1.784,UV2.y);
	float blend = max(temple,upper*.50);
	vec3 skin_base = vec3(.657,.351,.257);
	base = mix(base,skin_base,blend*.56);
	grain.xy = mix(grain.xy,vec2(.5),blend*.81);
	float brow = COLOR.r;
	float beard = COLOR.g*whiskers;
	float lids = COLOR.a;
	// The original scan has a very narrow neck strip. Sampling a dedicated
	// projection keeps pores and folds round when the player looks upward.
	vec2 neck_uv = vec2((UV2.x+.63)/.28,(1.64-UV2.y)*6.8);
	vec4 neck_detail = texture(dermis,neck_uv*3.1+vec2(.31,complexion));
	float neck_mask = 1.-smoothstep(1.595,1.635,UV2.y);
	float fold_line = 215.*(UV2.y-1.6)+1.4*cos(4.4*neck_uv.x);
	float cord = abs(neck_uv.x-.5)-.082-.19*(UV2.y-1.6);
	float tendon = exp(-pow(abs(cord)*39.,2.));
	vec3 neck = mix(vec3(.535,.279,.192),textureLod(diffuse_map,vec2(.55,.414),3.).rgb,.24);
	neck *= 1.+.11*(texture(dermis,neck_uv*1.6).b-.5);
	neck *= 1.+(.35*(neck_detail.b-.52)+.12*tendon+.022*cos(fold_line))*neck_mask;
	grain.xy = mix(grain.xy,vec2(.5,.5+.033*sin(fold_line))+.55*(neck_detail.xy-.5),neck_mask);
	grain.xy = mix(vec2(.5)+(neck_detail.xy-.5)*.39,grain.xy,smoothstep(1.609,1.634,UV2.y));
	vec3 skin = mix(neck,base*vec3(1.10,1.03,1.01),smoothstep(1.609,1.676,UV2.y));
	// Subtle vascular colour around the cheeks and ears. Skin variation
	// uses the authored pore map, fixed in UV space through expressions.
	float cheek = 1.-smoothstep(.005,.032,abs(UV2.y-1.731));
	float flush = (.023+.064*complexion+.055*exertion)*cheek;
	vec4 pores = texture(dermis,UV*14.5+vec2(complexion,.47*complexion));
	float skin_mask = (1.-max(beard,brow)) * close * COLOR.b * smoothstep(1.605,1.656,UV2.y);
	// Separate the larger moisture beads from the underlying pore pattern.
	vec4 moisture = texture(dermis, UV*6.37+vec2(.18,complexion));
	float beads = smoothstep(.16,.76,moisture.a)*skin_mask;
	grain.xy += (moisture.xy-.5)*beads*.62;
	// Two scales of pigmentation, anchored to the head rather than the view.
	vec4 mottling = texture(dermis,UV*3.84+vec2(.77,complexion*.56));
	float patch = (mottling.b-.51)*skin_mask;
	skin *= vec3(1.+patch*.32,1.+patch*.52,1.+patch*.61);
	float speck = smoothstep(.46,.79,mottling.a)*cheek*skin_mask;
	skin *= 1.-vec3(.29,.36,.38)*speck*(.46+.54*complexion);
	float forehead = smoothstep(1.76,1.79,UV2.y);
	float drops = smoothstep(.23,.71,mottling.a);
	float sweat = max(beads,max(pores.a,drops*.93)*skin_mask)*(.46+.44*forehead+.35*exertion);
	grain.xy += (mottling.xy-.5)*skin_mask*(.27+.53*sweat);
	// Brow compression draws fine transverse lines at peak effort.
	float furrow = (UV2.y-1.796)*824.+2.8*sin(UV.x*18.);
	float pressure = exertion*(1.-smoothstep(.0,.015,abs(UV2.y-1.794)))*skin_mask;
	grain.y += .079*sin(furrow)*pressure;
	skin *= 1.-.081*pow(.5+.5*cos(furrow),3.)*pressure;
	grain.xy += (pores.rg-.5)*skin_mask*(.87+sweat);
	grain.xy = clamp(grain.xy,vec2(.17),vec2(.83));
	skin *= 1.+(pores.b-.51)*vec3(.39,.48,.54)*skin_mask;
	// Recover mid-scale relief around nostrils, eyelids and lip folds.
	vec3 low = texture(diffuse_map,UV,1.45).rgb;
	vec3 relief = clamp((base-low)/(low+.085),vec3(-.38),vec3(.31));
	float exposed = skin_mask*(1.-neck_mask)*(1.-smoothstep(.064,.112,abs(UV.x-.5)));
	skin *= 1.+relief*.72*exposed*(1.-blend);
	float crevice = clamp(-dot(relief,vec3(.25,.6,.15)),0.,.34)*exposed*(1.-blend);
	skin *= 1.-crevice*vec3(.32,.54,.63);
	float jaw_shadow = (1.-smoothstep(1.598,1.66,UV2.y))*smoothstep(1.52,1.6,UV2.y);
	skin *= 1.-.16*jaw_shadow;
	// Thin eyelid skin and a recessed crease under the brow. The scan UVs
	// hold this detail to the eyelid throughout the blink target.
	float brow_distance = abs(UV2.y-1.771);
	float orbital = (1.-smoothstep(.006,.021,brow_distance))*(1.-smoothstep(.061,.098,abs(UV.x-.5)))*smoothstep(.011,.026,abs(UV.x-.5));
	skin *= 1.-orbital*vec3(.24,.30,.32)*skin_mask;
	// Soft orbital shadow and capillary variation below the lower lid.
	float orbit_width=smoothstep(.011,.032,abs(UV.x-.5))*(1.-smoothstep(.064,.102,abs(UV.x-.5)));
	float lower_lid=1.-smoothstep(.001,.010,abs(UV2.y-1.752));
	skin *= 1.-vec3(.095,.16,.135)*orbit_width*lower_lid*skin_mask;
	float pigment=texture(dermis,UV*1.72+vec2(complexion,.26)).b-.5;
	skin *= 1.+vec3(.18,.31,.36)*pigment*skin_mask;
	grain.xy += (grain.xy-.5)*.24*exposed;
	float detail = clamp((grain.x-.5)*.24,-.047,.047)*close*COLOR.b;
	skin *= tint.rgb * mix(.97,1.02,close) * lids;
	skin *= vec3(1.+flush,1.-flush*.52,1.-flush*.33)*(1.+detail);
	skin *= 1.-.06*(1.-smoothstep(1.532,1.608,UV2.y));
	float fibre = clamp(.50+(grain.x-.5)*close*1.6,.29,.80);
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
	float fade = smoothstep(-.011, .009 + .037*(1.-smoothstep(1.72,1.827,UV2.y)),UV2.x+variation);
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
	// Compress reflections under the brow and in the eye crease.
	float shine_mask = (1.-max(max(beard,brow),scalp))*max(COLOR.b,.70*neck_mask)*lids;
	float skin_gloss = clamp((.42+.32*forehead+.35*cheek+.65*sweat)*shine_mask*mix(.32,1.,close),0.,1.);
	vec3 reflection = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	float ceiling = smoothstep(.04,.94,reflection.y);
	float panel = exp(-16.*pow(abs(reflection.y-.67),2.));
	float grazing = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	ALBEDO *= 1.-.065*skin_mask;
	ALBEDO += vec3(.91,.95,1.)*skin_gloss*(.013*ceiling+.024*panel+.026*grazing);
	AO = lids;
	NORMAL_MAP = grain;
	NORMAL_MAP_DEPTH = max(COLOR.b,.63*neck_mask)*mix(.18,.86,close);
	float surface = .515+.28*(texture(gloss_map,UV).r-.5);
	surface=mix(surface,.55+.09*(neck_detail.b-.5),neck_mask);
	surface += .24*crevice-.06*exposed;
	surface -= .055*forehead + .055*exertion + .29*sweat + .063*lip_edge;
	surface += .10*(brow+beard+scalp)+.1*(.51-pores.b)+.24*cavity;
	ROUGHNESS = mix(.64,clamp(surface,.34,.72),close);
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
	float broad = pow(facing,11.)*.22*gloss;
	float wet = pow(facing,45.)*.19*film;
	float highlight = min(.19,broad+wet)*max(nl,0.);
	SPECULAR_LIGHT += highlight*ATTENUATION*LIGHT_COLOR/PI;
}
