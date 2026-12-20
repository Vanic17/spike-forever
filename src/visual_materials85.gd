extends RefCounted
## Materials only. No mesh, rig, identity, animation or gameplay state writes.
static var enabled:=not "--graphics-original85" in OS.get_cmdline_user_args()
static var athlete_finish := not "--graphics-classic-baseline" in OS.get_cmdline_user_args()
## v109 remains a direct visual comparison target for the newer athlete finish.
static var athlete_finish110 := athlete_finish and not "--graphics-v109" in OS.get_cmdline_user_args()
static var detail:=2
static var surfaces: Array[Dictionary]=[]
static var fabrics: Array[WeakRef]=[]
static func texture(name: String) -> Texture2D:return load("res://src/source_assets.gd").texture(name)
static func register(material: StandardMaterial3D,base: String,normal: String) -> void:
	if not enabled:return
	var kind:=""
	if base.begins_with("T_Char_Head_"):kind="head"
	elif base.begins_with("T_Char_Body_"):kind="skin"
	elif normal.contains("Shoe"):kind="shoe"
	elif base.contains("Eye_"):kind="eye"
	elif normal.contains("Cloth_"):kind="cloth"
	elif base.contains("PublicChair"):kind="seat"
	if kind.is_empty():return
	surfaces.append({"material":weakref(material),"kind":kind});configure(material,kind)
static func configure(m: StandardMaterial3D,kind: String) -> void:
	if kind in ["head","skin"]:
		m.metallic_specular=.30;m.normal_scale=.74 if detail>=1 else .45
		if kind=="head":
			m.roughness_texture=texture("T_Char_Head_Caucasian_M_02_Rough.png");m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED;m.roughness=.92
		m.subsurf_scatter_enabled=detail>=3;m.subsurf_scatter_skin_mode=true;m.subsurf_scatter_strength=.085 if kind=="head" else .055
		if kind=="head":m.subsurf_scatter_texture=texture("T_Char_Head_Caucasian_M_02_SSS.png")
		if athlete_finish:
			var head := kind == "head"
			m.roughness = .84 if head else .61
			m.metallic_specular = .34 if head else .29
			m.normal_scale = .58 if detail >= 2 else .34
			m.clearcoat_enabled = detail >= 2
			m.clearcoat = .19 if head else .10
			m.clearcoat_roughness = .43
			m.clearcoat_texture = texture("T_Char_Head_Sweat_M_01_Mask.png" if head else "T_Char_Body_Sweat_M_01_Mask.png") if m.clearcoat_enabled else null
			m.subsurf_scatter_enabled = detail >= 2
			m.subsurf_scatter_strength = .062 if head else .042
		if athlete_finish110:
			# Skin is dielectric and broad-highlighted.  The previous body coat was
			# sufficiently tight to read as varnished plastic under arena spots.
			var head110 := kind == "head"
			if head110:
				m.vertex_color_use_as_albedo = detail >= 2
				m.roughness_texture = null
			m.roughness = (.93 if detail >= 2 else .69) if head110 else .63
			m.metallic_specular = .27 if head110 else .24
			m.normal_scale = (.81 if head110 else .73) if detail >= 2 else .38
			m.clearcoat_enabled = detail >= 2
			m.clearcoat = .035 if head110 else .025
			m.clearcoat_roughness = .58
			m.subsurf_scatter_enabled = detail >= 3
			m.subsurf_scatter_strength = .135 if head110 else .075
	elif kind=="shoe":
		m.albedo_texture=texture("SK_Char_Shoe_M_01_Base02.png")
		m.roughness_texture=texture("T_Char_Shoes_M_01_AORM.png");m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN;m.roughness=.95
		m.ao_texture=m.roughness_texture;m.ao_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED;m.ao_enabled=detail>=1;m.normal_scale=.8;m.metallic_specular=.28
	elif kind=="eye":m.roughness=.18;m.metallic_specular=.45
	elif kind=="seat":m.roughness=.56;m.metallic_specular=.30;m.normal_scale=.28
	elif kind=="cloth":
		m.roughness_texture=texture("T_Char_Cloth_FRA_Roughness.png");m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED;m.roughness=.98;m.normal_scale=.65;m.metallic_specular=.18
static func fabric(m: ShaderMaterial) -> void:
	if not enabled:return
	fabrics.append(weakref(m));m.set_shader_parameter("visual_detail85",float(detail));m.set_shader_parameter("fabric_micro85",texture("fabric_micro_normal.png"))
	if athlete_finish:
		m.set_shader_parameter("textile109",true)
		m.set_shader_parameter("textile_roughness109",texture("T_Char_Cloth_FRA_Roughness.png"))
static func hair(m: StandardMaterial3D, beard: bool = false) -> void:
	if not enabled:return
	m.metallic_specular=.22;m.roughness=.76
	# Keep source alpha scissors: alpha-to-coverage on these overlapping cards
	# leaves a visible screen-door pattern across forehead and beard at 4x MSAA.
	m.alpha_antialiasing_mode=BaseMaterial3D.ALPHA_ANTIALIASING_OFF
	if athlete_finish:
		m.roughness = .67
		m.metallic_specular = .27
		m.albedo_color = m.albedo_color.lerp(Color("73614f"), .12)
		m.rim_enabled = true
		m.rim = .10
		m.rim_tint = .82
	if athlete_finish110:
		# Preserve authored strand colour instead of multiplying already-dark
		# maps into a featureless cap.  A softer broad highlight reveals strand
		# direction without turning dark hair grey under floodlights.
		var fibre_target := Color("5c4a3c") if not beard else Color("514238")
		m.albedo_color = m.albedo_color.lerp(fibre_target, .18 if not beard else .13)
		m.roughness = .59 if not beard else .68
		m.metallic_specular = .24 if not beard else .19
		m.rim_enabled = true
		m.rim = .16 if not beard else .08
		m.rim_tint = .73
static func quality(level: int) -> void:
	detail=clampi(level,0,3)
	for entry in surfaces:
		var material=entry.material.get_ref()
		if material!=null:configure(material,entry.kind)
	for reference in fabrics:
		var material=reference.get_ref()
		if material!=null:material.set_shader_parameter("visual_detail85",float(detail))
