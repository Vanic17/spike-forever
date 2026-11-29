extends MultiMeshInstance3D
## Small diffuse contacts follow the actually displayed feet and leave the
## player, skeleton, motion clock and physics transforms untouched.
const FLOOR_Y := .036
var game
var bindings: Array[Dictionary] = []

func setup(match_game) -> void:
	name = "SoleOcclusion"
	game = match_game
	process_priority = 90
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = preload("res://src/sole_occlusion.gdshader")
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
		for side in ["Left", "Right"]:
			var bone: int = actor.skeleton.find_bone(side + "Foot")
			if bone >= 0:
				bindings.append({"actor":actor, "bone":bone})
	instances.instance_count = bindings.size()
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
		var alpha := .30 * (1.0 - smoothstep(.025, .34, elevation))
		if absf(ground.x) > 9.17 or absf(ground.z) > 14.38:
			alpha = 0.0
		var depth := .31 + minf(.12, elevation * .36)
		var basis := Basis(Vector3.UP, actor.visual_root.global_rotation.y)
		basis = basis.scaled_local(Vector3(.22 + elevation * .16, 1, depth))
		multimesh.set_instance_transform(i, Transform3D(basis, ground))
		multimesh.set_instance_custom_data(i, Color(alpha, 0, 0, 0))
