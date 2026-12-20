extends RefCounted
const Surfaces = preload("res://src/athlete_surfaces109.gd")
var actor
var original: Dictionary={}
var portrait:=preload("res://src/portrait111.gd").new()
var detail:=2
var level_meshes: Dictionary={}
func attach(player):
	actor=player
	for part in ["body","head","cloth"]:
		original[part]=actor.body_parts[part].mesh
	actor.set_meta("visual_quality89",self)
func quality(level: int):
	detail=level;apply()
func apply():
	if not is_instance_valid(actor):return
	if detail>=2 and portrait.preview_enabled:
		portrait.apply(actor,detail)
		preload("res://src/player_wear90.gd").apply(actor)
		return
	portrait.restore(actor)
	if detail>=2:
		actor.body_parts.body.mesh=Surfaces.source_mesh("res://assets/art/athlete87/body.res")
		actor.body_parts.head.mesh=Surfaces.source_mesh("res://assets/art/visual86/prototype_head.res")
	else:
		actor.body_parts.body.mesh=original.body;actor.body_parts.head.mesh=original.head
	var mesh: Mesh=original.cloth
	if detail>0:mesh=Surfaces.source_mesh("res://assets/art/athlete88/cloth.res" if detail==3 else "res://assets/art/athlete87/cloth.res")
	var garment := preload("res://src/club_kits.gd").mesh_with_print_uv(mesh)
	if detail>=2:
		var person: Dictionary=actor.libero_identity if actor.libero_active else actor.roster_identity
		var identity := str(person.get("database_id",person.get("id", "athlete-%s-%s" % [actor.team, actor.number])))
		garment = Surfaces.jersey(garment)
		var head := Surfaces.face(actor.body_parts.head.mesh, identity)
		actor.body_parts.head.mesh = Surfaces.fit_under_collar(head, garment)
		actor.body_parts.body.mesh = Surfaces.fit_under_collar(Surfaces.athletic_body(actor.body_parts.body.mesh, actor.model_bank.body), garment)
	if Surfaces.enabled and actor.body_parts.has("eyes"):
		actor.body_parts.eyes.material_override = Surfaces.eye_material()
	actor.body_parts.cloth.mesh=garment
	preload("res://src/player_wear90.gd").apply(actor)
