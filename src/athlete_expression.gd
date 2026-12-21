extends MeshInstance3D
## Cosmetic facial motion. An independent clock keeps visual randomness out
## of the match RNG, including during network play.
var athlete: Node3D
var phase := 0.0
var effort := 0.0
var reaction := 0.
var beard: MeshInstance3D
var expression_clock := 0.
var blink_due := 0.0
var blink_index := 0
var fixation := Vector2.ZERO
var gaze_distance := 0.
var lens_factor := 0.
var previous_fov := -1.0
var gaze := Vector2.ZERO
var ball: Node3D
var eyes: ShaderMaterial
var head_index := -1
var chest_index := -1
var chest_rest := Basis.IDENTITY
var rest_inverse := Transform3D.IDENTITY

func configure_expression(player:Node3D, identity:int):
	athlete = player
	phase = float(identity) * .17
	blink_due = .9 + fposmod(phase, 3.2)
	blink_index = 0
	effort = 0.
	reaction = 0.
	expression_clock = 0.
	set_instance_shader_parameter("reaction",0.)
	set_instance_shader_parameter("exertion",0.)
	lens_factor = 0.
	previous_fov = -1.0
	gaze = Vector2.ZERO
	fixation = Vector2.ZERO
	gaze_distance = 0.
	var adapter=athlete.get_meta("visual_quality89")
	eyes = adapter.portrait.eye
	beard = adapter.portrait.pieces.beard
	if head_index < 0:
		head_index=athlete.skeleton.find_bone("Head")
		chest_index=athlete.skeleton.get_bone_parent(athlete.skeleton.get_bone_parent(head_index)) if head_index>=0 else -1
		if chest_index>=0:
			chest_rest=athlete.skeleton.get_bone_global_rest(chest_index).basis.inverse()
		if head_index>=0:
			rest_inverse=athlete.skeleton.get_bone_global_rest(head_index).affine_inverse()
			# Track from the same fitted head space as the visible eyes.
			if skin!=null:
				for index in skin.get_bind_count():
					if skin.get_bind_bone(index)==head_index or skin.get_bind_name(index)==&"Head":
						rest_inverse=skin.get_bind_pose(index)
						break
	eyes.set_shader_parameter("gaze",gaze)
	eyes.set_shader_parameter("convergence",0.)
	# Benches and the database preview have no live ball.
	if athlete.is_inside_tree() and "ball" in athlete.get_parent():
		ball = athlete.get_parent().ball
	show_expression(0.,0.,0.)

func show_expression(blink:float,strain:float,smile:float):
	# A blink temporarily takes priority. Normalised poses share a unit budget.
	var joy:=smile*(1.-blink)
	var tension:=strain*(1.-blink)*(1.-smile)
	set_blend_shape_value(0,blink)
	set_blend_shape_value(1,tension)
	set_blend_shape_value(2,joy)
	set_instance_shader_parameter("exertion",tension)
	set_instance_shader_parameter("reaction",joy)
	if beard.visible and beard.mesh!=null:
		beard.set_blend_shape_value(0,tension)
		beard.set_blend_shape_value(1,joy)

func _process(delta:float):
	if not is_visible_in_tree() or not is_instance_valid(athlete):return
	var camera := get_viewport().get_camera_3d()
	if camera == null:return
	# A telephoto replay magnifies the head even at court distance. Update
	# all paired visibility ranges atomically and only on a lens change.
	var factor:=lens_factor
	if camera.fov!=previous_fov:
		previous_fov=camera.fov
		factor=clampf(.42/tan(deg_to_rad(camera.fov)*.5),.5,10.)
	if absf(factor-lens_factor)>.035:
		lens_factor=factor
		var portrait=athlete.get_meta("visual_quality89").portrait
		for part in ["head","hair","eyes"]:
			portrait.pieces[part].visibility_range_end=portrait.PORTRAIT_DISTANCE*factor
			portrait.field[part].visibility_range_begin=portrait.PORTRAIT_DISTANCE*factor
		portrait.pieces.beard.visibility_range_end=4.5*factor
	var distance_squared := camera.global_position.distance_squared_to(athlete.global_position+Vector3.UP*1.7)
	if distance_squared > 49.*lens_factor*lens_factor:
		set_instance_shader_parameter("neck_pose",Vector3.ZERO)
		if get_blend_shape_value(0)>0. or effort>0. or reaction>0.:
			effort=0.
			reaction=0.
			show_expression(0.,0.,0.)
		return
	var distance:=sqrt(distance_squared)/lens_factor
	if chest_index>=0 and head_index>=0:
		var skeleton:Skeleton3D=athlete.skeleton
		var chest:Basis=skeleton.get_bone_global_pose(chest_index).basis*chest_rest
		var head:Basis=skeleton.get_bone_global_pose(head_index).basis*rest_inverse.basis
		var forward:Vector3=chest.orthonormalized().transposed()*head.z.normalized()
		var bend:=1.-clampf(chest.orthonormalized().y.y,0.,1.)
		var pose:=Vector3(forward.x,-forward.y,bend)*(1.-smoothstep(4.,7.,distance))
		set_instance_shader_parameter("neck_pose",pose)
	if is_instance_valid(ball) and head_index>=0:
		# Use the rendered rig, including stature and blended head turns.
		var rig:Skeleton3D=athlete.skeleton
		var space:Transform3D=rig.global_transform*rig.get_bone_global_pose(head_index)*rest_inverse
		var centre:=space*Vector3(0.,1.7597,.074)
		var separation:=ball.global_position-centre
		var aim:=space.basis.orthonormalized().transposed()*separation.normalized()
		var target_gaze:=Vector2(aim.x,-aim.y).limit_length(.87)*Vector2(.295,.167)
		target_gaze*=smoothstep(-.15,.42,aim.z)
		if athlete.post_point:target_gaze=Vector2(.035*sin(phase),.01)
		# Small retinal shifts use smooth pursuit. A large deviation calls
		# for a faster re-fixation, capped at the edge of the socket.
		var speed:=lerpf(16.,41.,smoothstep(.028,.12,gaze.distance_to(target_gaze)))
		fixation=fixation.lerp(target_gaze,1.-exp(-delta*speed*1.6))
		gaze=gaze.lerp(fixation,1.-exp(-delta*speed))
		var convergence:=minf(.046,.024/maxf(.25,separation.length()))*smoothstep(.1,.76,aim.z)
		if athlete.post_point:convergence=0.
		gaze_distance=lerpf(gaze_distance,convergence,1.-exp(-delta*16.))
		eyes.set_shader_parameter("convergence",gaze_distance)
		eyes.set_shader_parameter("gaze",gaze)
	var action:String = athlete.get("clip_name")
	var exerting := action.begins_with("attack") or action.begins_with("spike") or action.begins_with("block") or action.begins_with("dive")
	var gain := 1.-smoothstep(4.,7.,distance)
	var running:=action.begins_with("run") or action.begins_with("shuffle")
	expression_clock+=delta
	var breath:=.5+.5*sin(phase+expression_clock*3.7)
	var target := (.98 if exerting else (.44+.24*breath if running else .09+.14*breath))*gain
	effort = lerpf(effort,target,1.-exp(-delta*10.))
	var response:=0.
	if athlete.post_point and athlete.point_gesture>0:
		var age:float=athlete.point_gesture_age
		response=smoothstep(.03,.28,age)*(1.-smoothstep(.72,1.52,age))*(.87+.13*sin(phase))
	reaction=lerpf(reaction,response*gain,1.-exp(-delta*13.))
	# Lower the upper lid a little with a downward gaze. Never start a
	# new blink during contact, and finish any blink already in progress.
	var focus:=.055 if running or exerting else .088
	var tracking:=focus+.105*smoothstep(.011,.11,gaze.y)
	var starting:=blink_due>0.
	blink_due-=minf(delta,.04)
	if exerting and starting and blink_due<=0.:blink_due=.19
	var elapsed:=-blink_due
	var weight:=smoothstep(0.,.063,elapsed)*(1.-smoothstep(.078,.185,elapsed))
	show_expression(lerpf(tracking,1.,weight)*gain,effort,reaction)
	if elapsed >= .185:
		blink_index += 1
		blink_due = 2.45 + fposmod(phase + 1.73*blink_index,2.38)
