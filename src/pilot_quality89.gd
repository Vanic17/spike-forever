extends "res://src/athlete_next88.gd"
const Surfaces = preload("res://src/athlete_surfaces109.gd")
static var athlete_fit110 := not "--graphics-v109" in OS.get_cmdline_user_args()
var portrait:=preload("res://src/portrait111.gd").new()
var detail:=2
var full: Dictionary={}
var saved_original: Dictionary={}
var neutral_head95: StandardMaterial3D
var neutral_eyes95: StandardMaterial3D
func attach(player):
	super.attach(player)
	full=meshes.duplicate();saved_original=original.duplicate()
	nails.layers=2;eyelash_node.layers=2
	if seam_node!=null:seam_node.layers=2
	actor.set_meta("visual_quality89",self)
func apply():
	super.apply()
	if not actor.has_meta("visual_quality89"):return
	if detail>=2 and portrait.preview_enabled:
		nails.show()
		if seam_node!=null:seam_node.hide()
		portrait.apply(actor,detail)
		preload("res://src/player_wear90.gd").apply(actor)
		return
	portrait.restore(actor)
	# The original appearance helper selects its own head atlas before this
	# callback. Keep its skin tint, but restore the scan's different UV atlas
	# whenever a roster, preset or edited identity is applied.
	skin_material.albedo_texture=Assets.texture("lambertian.jpg")
	var appearance: Dictionary=actor.libero_identity.get("appearance",{}) if actor.libero_active else actor.roster_identity.get("appearance",{})
	appearance=actor.get_meta("visual_appearance89",appearance)
	var source=load("res://src/player_appearance.gd")
	var style: String=str(appearance.get("hair_style",appearance.get("hair_length","corti")))
	var color: Color=source.COLORS.get(appearance.get("hair_color"),source.COLORS.marrone)
	strand_material.vertex_color_use_as_albedo=false;strand_material.albedo_color=color.darkened(.10)
	var hair=actor.body_parts.hair
	if style=="pelato":hair.hide()
	elif style not in ["corti","sfumati"]:
		var name: String=source.STYLES.get(style,source.STYLES.corti)
		source.assign(hair,actor,name,color);hair.mesh=load("res://assets/art/quality89/fit_"+name+".res")
	else:
		strand_material.vertex_color_use_as_albedo=false;strand_material.albedo_color=color.darkened(.10)
	var beard_style: String=str(appearance.get("beard","nessuna"))
	if beard_style not in ["corta","piena"]:actor.body_parts.beard.hide()
	elif beard_style=="piena":
		actor.body_parts.beard.mesh=load("res://assets/art/quality89/beard_full%d.res"%detail)
	actor.body_parts.beard.layers=actor.body_parts.head.layers
	nails.visible=detail>=2
	if seam_node!=null:seam_node.visible=detail>=2
	preload("res://src/player_wear90.gd").apply(actor)
	restore_face95(appearance)
func restore_face95(appearance: Dictionary):
	# The old single-athlete scan has a compressed profile and a neck bound
	# rigidly to Head. Use the compatible anatomical bind mesh, including its
	# matching eyes/hair atlas, rather than stretching that defective scan.
	if neutral_head95==null:
		neutral_head95=Assets.material("T_Char_Head_Caucasian_M_02_Base.png","T_Char_Head_Caucasian_M_02_Normal.png",Color.WHITE,.60)
		neutral_eyes95=Assets.material("T_Char_Eye_Brown_Base.png","",Color.WHITE,.22)
	var source=load("res://src/player_appearance.gd")
	var style: String=str(appearance.get("hair_style",appearance.get("hair_length","corti")))
	neutral_head95.albedo_color=source.SKIN.get(appearance.get("skin_tone"),Color.WHITE)
	neutral_head95.albedo_texture=Assets.texture("T_Char_Head_M_Coach02_Base.png" if style=="pelato" else "T_Char_Head_Caucasian_M_02_Base.png")
	actor.body_parts.head.mesh=Surfaces.source_mesh("res://assets/art/visual86/prototype_head.res") if detail>=2 else saved_original.head
	if detail>=2:
		var person: Dictionary=actor.libero_identity if actor.libero_active else actor.roster_identity
		var identity := str(person.get("database_id",person.get("id", "athlete-%s-%s" % [actor.team, actor.number])))
		var head := Surfaces.face(actor.body_parts.head.mesh, identity)
		actor.body_parts.head.mesh = Surfaces.fit_under_collar(head, actor.body_parts.cloth.mesh)
		actor.body_parts.body.mesh = Surfaces.fit_under_collar(Surfaces.athletic_body(meshes.body, actor.model_bank.body), actor.body_parts.cloth.mesh)
	actor.body_parts.head.material_override=neutral_head95
	actor.body_parts.eyes.mesh=saved_original.eyes;actor.body_parts.eyes.material_override=neutral_eyes95
	if Surfaces.enabled:
		actor.body_parts.eyes.material_override=Surfaces.eye_material()
	var color: Color=source.COLORS.get(appearance.get("hair_color"),source.COLORS.marrone)
	actor.body_parts.hair.visible=style!="pelato"
	if style!="pelato":
		var hair_name: String=source.STYLES.get(style,source.STYLES.corti)
		source.assign(actor.body_parts.hair,actor,hair_name,color)
		# assign() restores the authored source mesh after the quality pass.  Put
		# the already generated anatomical fit back so the cap follows the skull
		# instead of intersecting the forehead or floating above the temples.
		if athlete_fit110:
			var fitted_hair: Mesh=load("res://assets/art/quality89/fit_"+hair_name+".res")
			if fitted_hair!=null:actor.body_parts.hair.mesh=fitted_hair
	var beard: String=str(appearance.get("beard","nessuna"))
	actor.body_parts.beard.visible=source.BEARDS.has(beard)
	if source.BEARDS.has(beard):
		var beard_name: String=source.BEARDS[beard]
		source.assign(actor.body_parts.beard,actor,beard_name,color)
		if athlete_fit110:
			var fitted_beard: Mesh=load("res://assets/art/quality89/fit_"+beard_name+".res")
			if fitted_beard!=null:actor.body_parts.beard.mesh=fitted_beard
func quality(level: int):
	detail=level
	if full.is_empty():return
	for part in ["head","eyes","hair","beard"]:meshes[part]=full[part] if level>=3 else load("res://assets/art/quality89/"+part+str(level)+".res")
	meshes.body=full.body if level>=2 else saved_original.body
	var cloth: Mesh=saved_original.cloth if level==0 else (Surfaces.source_mesh("res://assets/art/athlete87/cloth.res") if level<3 else full.cloth)
	meshes.cloth=preload("res://src/club_kits.gd").mesh_with_print_uv(cloth)
	if level>=2:
		meshes.cloth=Surfaces.jersey(meshes.cloth)
	super.quality(level)
	if cloth_material!=null:cloth_material.set_shader_parameter("visual_detail85",float(level))
