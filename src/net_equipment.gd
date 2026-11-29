extends Node3D
const Net=preload("res://src/net_spec94.gd")
## Visual equipment only; ball and player collision remain owned by the match.
const Assets=preload("res://src/source_assets.gd")
const Surface=preload("res://src/equipment_surface.gdshader")
enum Finish { PAD, PAINT, STEEL, PRINT, GRIP }
var classic_finish := "--graphics-classic-baseline" in OS.get_cmdline_user_args() or "--graphics-v109" in OS.get_cmdline_user_args()
var finishes: Array[ShaderMaterial] = []
var posts: Array[Node3D]=[]
var stand: Node3D
var official: Node3D
func material(color: String) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new(); m.albedo_color=Color(color); m.roughness=.73; return m
func surface(color: String, finish: Finish, half_extent: Vector3 = Vector3.ZERO, artwork: Texture2D = null) -> Material:
	if classic_finish:
		var original := material(color)
		if artwork != null:
			original.albedo_texture = artwork
			original.roughness = .8
			original.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		return original
	var result := ShaderMaterial.new()
	result.shader = Surface
	result.set_shader_parameter("pigment", Color(color))
	result.set_shader_parameter("finish", int(finish))
	result.set_shader_parameter("half_extent", half_extent)
	if artwork != null:
		result.set_shader_parameter("artwork", artwork)
	finishes.append(result)
	return result

func set_visual_detail(level: int) -> void:
	for finish in finishes:
		finish.set_shader_parameter("visual_detail", float(level))

func box(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> void:
	var node:=MeshInstance3D.new(); var shape:=BoxMesh.new(); shape.size=size
	node.mesh=shape; node.position=at; node.material_override=mat; parent.add_child(node)
func rod(parent: Node3D, from: Vector3, to: Vector3, radius: float, mat: Material) -> void:
	var node:=MeshInstance3D.new(); var shape:=CylinderMesh.new()
	shape.top_radius=radius; shape.bottom_radius=radius; shape.height=from.distance_to(to); shape.radial_segments=12
	node.mesh=shape; node.position=(from+to)*.5; node.material_override=mat; parent.add_child(node)
	var direction:=(to-from).normalized()
	if absf(direction.dot(Vector3.UP))<.999: node.quaternion=Quaternion(Vector3.UP,direction)
func _ready() -> void:
	name="NetEquipment"
	var green := surface("254c37", Finish.PAD, Vector3(.145, 1.17, .145))
	var base := surface("254c37", Finish.PAD, Vector3(.18, .06, .18))
	var steel := surface("c8cdd0", Finish.STEEL)
	var red := surface("a91f2b", Finish.PAINT)
	var ink:=Image.load_from_file("res://assets/art/sponsors/credem-original.png").get_region(Rect2i(80,982,550,145))
	ink.generate_mipmaps()
	var print_mat := surface("ffffff", Finish.PRINT, Vector3.ZERO, ImageTexture.create_from_image(ink))
	for side in [-1,1]:
		var post:=Node3D.new(); post.name="CredemPostLeft" if side<0 else "CredemPostRight"; post.position.x=side*5.2; add_child(post); posts.append(post)
		rod(post,Vector3(0,.04,0),Vector3(0,2.56,0),.075,steel)
		box(post,Vector3(0,1.19,0),Vector3(.29,2.34,.29),green)
		box(post,Vector3(0,.075,0),Vector3(.36,.12,.36),base)
		for face in 4:
			var angle:=face*PI/2
			var panel:=MeshInstance3D.new(); var quad:=QuadMesh.new(); quad.size=Vector2(1.04,.25)
			panel.mesh=quad; panel.position=Vector3(sin(angle)*.147,1.23,cos(angle)*.147)
			panel.rotation=Vector3(0,angle,PI/2); panel.material_override=print_mat
			post.add_child(panel)
		rod(post,Vector3(-side*.10,Net.TOP-.015,0),Vector3(-side*.62,Net.TOP-.015,0),.017,steel)
		box(self,Vector3(side*4.5,Net.TOP-.5,.008),Vector3(.045,1.0,.016),material("eeeade"))
		for stripe in 8:
			rod(self,Vector3(side*4.5,Net.TOP+stripe*.10,0),Vector3(side*4.5,Net.TOP+.10+stripe*.10,0),.012,red if stripe%2==0 else steel)
	# Left in the default behind-court view (negative court X), outside free play.
	stand=Node3D.new(); stand.name="RefereeStandLeft"; stand.position=Vector3(-6.10,0,0); add_child(stand)
	box(stand,Vector3(0,.05,0),Vector3(1.18,.10,1.50),red)
	box(stand,Vector3(0,.98,0),Vector3(.84,1.88,.76),red)
	box(stand,Vector3(.03,1.98,0),Vector3(.93,.12,1.16),surface("242b35", Finish.GRIP))
	for z in [-.60,.60]:
		rod(stand,Vector3(-.58,.12,z),Vector3(-.58,2.68,z),.025,red)
		rod(stand,Vector3(-.58,2.68,z),Vector3(.40,2.68,z),.025,red)
		rod(stand,Vector3(.40,2.68,z),Vector3(.40,2.05,z),.025,red)
	for rung in 7:
		rod(stand,Vector3(-.60,.21+rung*.28,-.43),Vector3(-.60,.21+rung*.28,.43),.022,steel)
	var badge:=MeshInstance3D.new(); var plate:=QuadMesh.new(); plate.size=Vector2(.65,1.50)
	badge.mesh=plate; badge.position=Vector3(.431,1.15,0); badge.rotation.y=PI/2
	var badge_material:=material("254c37"); badge.material_override=badge_material; stand.add_child(badge)
	var label:=MeshInstance3D.new();var wordmark:=QuadMesh.new();wordmark.size=Vector2(.60,.60*145.0/550.0)
	label.name="CredemStandWordmark";label.mesh=wordmark;label.material_override=print_mat
	label.position=Vector3(.44,1.18,0);label.rotation.y=PI/2;stand.add_child(label)
	official=preload("res://src/referee.gd").new(); official.position=Vector3(-6.07,2.045,0); official.rotation.y=PI/2; add_child(official)
	# Fit the court-facing rail to the source referee's idle hands.
	var rig: Skeleton3D=official.get_node("Rig")
	var hands:=Vector3.ZERO
	for joint in ["LeftHand","RightHand"]:
		hands+=stand.to_local(rig.to_global(rig.get_bone_global_pose(rig.find_bone(joint)).origin))*.5
	hands.y-=.025
	var handrail:=Node3D.new(); handrail.name="RefereeHandrail"; stand.add_child(handrail)
	rod(handrail,Vector3(hands.x,hands.y,-.60),Vector3(hands.x,hands.y,.60),.032,red)
	for z in [-.60,.60]: rod(handrail,Vector3(hands.x,2.05,z),Vector3(hands.x,hands.y,z),.025,red)
