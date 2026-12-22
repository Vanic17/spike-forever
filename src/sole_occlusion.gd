extends MultiMeshInstance3D
## Small diffuse contacts follow the actually displayed feet and leave the
## player, skeleton, motion clock and physics transforms untouched.
const FLOOR_Y := .036
var game
var bodies: Array[Dictionary] = []
var bindings: Array[Dictionary] = []

func setup(match_game) -> void:
	name = "SoleOcclusion"
	game = match_game
	process_priority = 90
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = load("res://src/sole_occlusion.gdshader")
	material_override = material
	var ellipse := PlaneMesh.new()
	ellipse.size = Vector2.ONE
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_custom_data = true
	instances.mesh = ellipse
	for actor in game.players:
		if actor.skeleton == null:
			continue
		var hips: int = actor.skeleton.find_bone("Hips")
		if hips >= 0:
			bodies.append({"actor":actor, "bone":hips})
		for side in ["Left", "Right"]:
			var bone: int = actor.skeleton.find_bone(side + "Foot")
			if bone >= 0:
				bindings.append({"side":0 if side=="Left" else 1,"actor":actor, "bone":bone, "toe":actor.skeleton.find_bone(side+"ToeBase")})
	instances.instance_count = bindings.size() + bodies.size()
	instances.custom_aabb = AABB(Vector3(-10, 0, -15), Vector3(20, .07, 30))
	multimesh = instances
	visible = false

func set_enabled(value: bool) -> void:
	set_process(value)
	if not value:
		hide()

func _process(_dt: float) -> void:
	visible = game.started and not game.gallery
	if not visible:
		return
	for i in bindings.size():
		var actor = bindings[i].actor
		var rig: Skeleton3D = actor.skeleton
		var foot := rig.global_transform * rig.get_bone_global_pose(bindings[i].bone)
		var ground := Vector3(foot.origin.x, FLOOR_Y, foot.origin.z)
		var elevation := maxf(0, foot.origin.y - .15)
		var heading:float=actor.visual_root.global_rotation.y
		var toe_index:int=bindings[i].toe
		if toe_index>=0:
			var toe:=rig.global_transform*rig.get_bone_global_pose(toe_index).origin
			var axis:=toe-foot.origin
			if Vector2(axis.x,axis.z).length()>.035:
				heading=atan2(axis.x,axis.z)
			ground.x+=axis.x*.52
			ground.z+=axis.z*.52
			elevation=minf(elevation,maxf(0.,toe.y-.055))
		var support:float=actor.foot_weights[bindings[i].side]
		var alpha := (.47+.14*support) * (1.0 - smoothstep(.025, .34, elevation))
		if absf(ground.x) > 9.17 or absf(ground.z) > 14.38:
			alpha = 0.0
		var depth := .31 + minf(.12, elevation * .36)
		var basis := Basis(Vector3.UP,heading)
		basis = basis.scaled_local(Vector3(.22 + elevation * .16, 1, depth))
		multimesh.set_instance_transform(i, Transform3D(basis, ground))
		multimesh.set_instance_custom_data(i, Color(alpha, 0, 0, 0))
	# Broad diffuse occlusion follows the displayed pelvis during lunges and jumps.
	for i in bodies.size():
		var actor = bodies[i].actor
		var rig: Skeleton3D = actor.skeleton
		var hips: int = bodies[i].bone
		if hips < 0: continue
		var pelvis := rig.global_transform * rig.get_bone_global_pose(hips)
		var center := Vector3(pelvis.origin.x,FLOOR_Y,pelvis.origin.z)
		var amount := .19*(1.0-smoothstep(.8,1.85,pelvis.origin.y))
		var slot := bindings.size()+i
		multimesh.set_instance_transform(slot,Transform3D(Basis.from_scale(Vector3(1.48,1,1.28)),center))
		multimesh.set_instance_custom_data(slot,Color(amount,0,0,0))