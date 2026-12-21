extends RefCounted

const Assets = preload("res://src/source_assets.gd")
const Look = preload("res://src/player_appearance.gd")
const Surfaces = preload("res://src/athlete_surfaces109.gd")
const ROOT = "res://assets/art/players112/"
static var preview_enabled := Surfaces.enabled and not (
	"--portrait-original" in OS.get_cmdline_user_args()
	or "--athletes-original91" in OS.get_cmdline_user_args())
var pieces: Dictionary = {}
var field: Dictionary = {}
const PORTRAIT_DISTANCE := 7.0
var face: ShaderMaterial
var eye: ShaderMaterial
var fibres: StandardMaterial3D
var groom: ShaderMaterial
var body: ShaderMaterial
var fallback: Dictionary = {}
var active := false

func build(actor):
	face = ShaderMaterial.new()
	face.shader = load("res://src/portrait111.gdshader")
	face.set_shader_parameter("diffuse_map", Assets.texture("scan_albedo91.png"))
	face.set_shader_parameter("dermis",load(ROOT+"skin112.res"))
	face.set_shader_parameter("normal_map", Assets.texture("scan_normal88.png"))
	face.set_shader_parameter("gloss_map", Assets.texture("scan_roughness88.png"))
	eye = ShaderMaterial.new()
	eye.shader = load("res://src/cornea111.gdshader")
	fibres = StandardMaterial3D.new()
	fibres.vertex_color_use_as_albedo = true
	fibres.roughness = .78
	fibres.metallic_specular = .11
	fibres.cull_mode = BaseMaterial3D.CULL_DISABLED
	groom = ShaderMaterial.new()
	groom.shader=load("res://src/athlete_hair112.gdshader")
	body = ShaderMaterial.new()
	body.shader=load("res://src/athlete_skin112.gdshader")
	body.set_shader_parameter("skin_map",Assets.texture("body_albedo88.png"))
	body.set_shader_parameter("normal_map",Assets.texture("T_Char_Body_Generic_M_Normal.png"))
	body.set_shader_parameter("pores",load(ROOT+"skin112.res"))
	# Adjust only portrait binds. The shared gameplay skeleton and collar
	# remain fixed. The neck weights blend the correction into the chest.
	var fitted_skin:Skin=actor.body_parts.body.skin.duplicate()
	for index in fitted_skin.get_bind_count():
		var bone:=fitted_skin.get_bind_bone(index)
		var joint:String=actor.skeleton.get_bone_name(bone) if bone>=0 else str(fitted_skin.get_bind_name(index))
		if joint not in ["Head","Neck"]:continue
		var shift:=Vector3(0.,.016,-.038) if joint=="Head" else Vector3(0.,.005,-.008)
		var pivot:=Vector3(0.,1.736,-.015)
		var tilt:=Basis(Vector3.RIGHT,deg_to_rad(-3.0 if joint=="Head" else -1.0))
		var fit:=Transform3D(tilt,pivot+shift-tilt*pivot)
		fitted_skin.set_bind_pose(index,fitted_skin.get_bind_pose(index)*fit)
	for part in ["head","eyes","beard","hair"]:
		var node:MeshInstance3D = preload("res://src/athlete_expression.gd").new() if part=="head" else MeshInstance3D.new()
		node.name = "Portrait_"+part
		if part=="eyes":
			node.mesh = load(ROOT+"eyes.res")
		elif part=="beard":
			node.visibility_range_end = 4.5
			node.visibility_range_end_margin = .4
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.skin = fitted_skin
		actor.visual_root.add_child(node)
		node.skeleton = node.get_path_to(actor.skeleton)
		node.layers = actor.body_parts.head.layers
		node.extra_cull_margin = 2.
		node.material_override = {"head":face,"eyes":eye,"beard":fibres,"hair":groom}[part]
		pieces[part] = node
		if part=="beard":continue
		# Use the same centre for the close and distant parts. A camera
		# crossing the threshold must switch the entire head at once.
		node.custom_aabb = AABB(Vector3(-.25,1.39,-.25),Vector3(.5,.66,.5))
		node.visibility_range_end = PORTRAIT_DISTANCE
		var distant := MeshInstance3D.new()
		distant.name = "Field_"+part
		actor.visual_root.add_child(distant)
		distant.visibility_range_begin = PORTRAIT_DISTANCE
		distant.custom_aabb = node.custom_aabb
		distant.skin = node.skin
		distant.skeleton = distant.get_path_to(actor.skeleton)
		distant.layers = node.layers
		distant.extra_cull_margin = node.extra_cull_margin
		distant.material_override = node.material_override
		field[part] = distant
	field.eyes.mesh = Surfaces.source_mesh(ROOT+"field_eyes.res")

func restore(actor):
	if not active:return
	for node in pieces.values():node.hide()
	for node in field.values():node.hide()
	for part in ["head","eyes"]:
		actor.body_parts[part].show()
	if actor.body_parts.has("beard"):
		actor.body_parts.beard.visible = fallback.beard
	actor.body_parts.hair.visible = fallback.hair
	if actor.body_parts.body.material_override == body:
		actor.body_parts.body.material_override = fallback.skin
		if fallback.skin is StandardMaterial3D:
			var person:Dictionary=actor.libero_identity if actor.libero_active else actor.roster_identity
			var look:Dictionary=actor.get_meta("visual_appearance89",person.get("appearance",{}))
			fallback.skin.albedo_color=Look.SKIN.get(look.get("skin_tone"),Color.WHITE)
	active = false

func apply(actor, detail:int):
	var person: Dictionary = actor.libero_identity if actor.libero_active else actor.roster_identity
	var look: Dictionary = actor.get_meta("visual_appearance89",person.get("appearance",{}))
	var beard := str(look.get("beard","nessuna"))
	if detail < 2 or not preview_enabled:
		restore(actor)
		return
	if pieces.is_empty():build(actor)
	if actor.body_parts.body.material_override != body:
		fallback.skin = actor.body_parts.body.material_override
	fallback.beard = Look.BEARDS.has(beard)
	active = true
	var tone: Color = Look.SKIN.get(look.get("skin_tone"),Color.WHITE)
	# The scanned albedo already carries a warm base. Compensate for
	# double tinting on more pigmented complexions, including hands.
	tone=Color(tone.r,lerpf(tone.g,tone.r,.41),lerpf(tone.b,tone.r,.49))
	var shade: Color = Look.COLORS.get(look.get("hair_color"),Look.COLORS.marrone)
	var style := str(look.get("hair_style",look.get("hair_length","corti")))
	var id := str(person.get("database_id",person.get("id","")))
	if "|" in id:id = id.get_slice("|",1)
	if id.is_empty():id = "%s-%s" % [actor.team,actor.number]
	var identity := posmod(id.hash(),997)
	var physique := identity%3
	var shape := posmod(id.hash(),8)
	actor.body_parts.cloth.mesh = Surfaces.source_mesh(ROOT+"uniform%d.res"%physique)
	actor.body_parts.body.mesh = Surfaces.source_mesh(ROOT+"body%d.res"%physique)
	actor.body_parts.body.material_override = body
	body.set_shader_parameter("tint",tone)
	if actor.cloth_material is ShaderMaterial:
		actor.cloth_material.shader = load("res://src/club_kit.gdshader")
	for part in ["head","eyes","beard","hair"]:
		if actor.body_parts.has(part):actor.body_parts[part].hide()
	fallback.hair = style!="pelato"
	var cut:int = {"rasati":0,"sfumati":1,"corti":1,"riga":2,"ricci":3,"afro":4,"mossi":5,"frangia":6,"lunghi":7,"treccine":8}.get(style,2)
	pieces.hair.visible = fallback.hair
	if pieces.hair.visible:
		pieces.hair.mesh = Surfaces.source_mesh(ROOT+"cut%d.res"%cut)
		field.hair.mesh = Surfaces.source_mesh(ROOT+"field_cut%d.res"%cut)
	field.hair.visible = pieces.hair.visible
	groom.set_shader_parameter("pigment",shade.lightened(.068))
	eye.set_shader_parameter("sclera_tone",lerpf(.66,1.,tone.r))
	face.set_shader_parameter("buzz",1. if cut==0 else 0.)
	face.set_shader_parameter("hair_density", 0. if not fallback.hair else (.91 if cut==0 else .99))
	face.set_shader_parameter("tint",tone)
	face.set_shader_parameter("complexion",float(identity%13)/12.)
	face.set_shader_parameter("whiskers",{"piena":1.0,"corta":.58}.get(beard,0.))
	face.set_shader_parameter("stubble",shade)
	fibres.albedo_color = shade
	eye.set_shader_parameter("phase",float(identity)*.37)
	eye.set_shader_parameter("iris_tone",float(identity%11)/10.)
	pieces.head.mesh = Surfaces.source_mesh(ROOT+"face%d.res"%shape)
	field.head.mesh = Surfaces.source_mesh(ROOT+"field_face%d.res"%shape)
	field.head.show()
	field.eyes.show()
	pieces.head.show()
	pieces.eyes.show()
	pieces.beard.visible = fallback.beard and detail>=3
	if pieces.beard.visible:
		var file:=(("beard%d" if beard=="piena" else "stubble%d")%shape)
		if shape==3 and beard!="piena":file="stubble"
		pieces.beard.mesh = Surfaces.source_mesh(ROOT+file+".res")
	pieces.head.configure_expression(actor,identity)
