extends SceneTree
# Compare the actual Skeleton3D hand coordinates with the authoritative
# sampled pose at each contact. Exercise the display layers in headless mode.
const Avatar=preload("res://src/avatar.gd")
const PSA=preload("res://src/psa.gd")
const PSK=preload("res://src/psk.gd")
var failures:=0
func _initialize():call_deferred("run")
func run():
	var sources:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/active/sources.json"))
	var bank:={}
	for action in sources:
		var clip=PSA.new()
		assert(clip.load_file("res://assets/active/"+action+".psa"))
		clip.load_hierarchy("res://assets/active/skeleton.psk")
		clip.detect_contact(action)
		bank[action]=clip
	var body=PSK.new()
	assert(body.load_file("res://assets/active/body.psk"))
	Avatar.VisualPoseContinuity.enabled=true
	Avatar.VisualBodyMotion.enabled=true
	var actor:=Avatar.new()
	root.add_child(actor)
	actor.setup(bank,0,1,{"body":body})
	actor.render_at_draw=false
	actor.look_target=Vector3(0,2.6,6)
	var max_gap:=0.
	var contact_count:=0
	var tested:=0
	var max_turn:=0.
	# Signed rates let us run the same set of trials mirrored.
	for rate in [30,60,120,144,-30,-60,-120,-144]:
		actor.left_handed=rate<0
		var fps:=absi(rate)
		var dt:=1./float(fps)
		for action in ["attack","block","power","receive","set","fast_set","float","dive"]:
			var clip=actor.clips[action]
			actor.play("run",1.,true)
			actor.velocity=Vector3(0,0,3.8)
			for i in fps/3:
				actor.tick(dt,false,true)
			actor.velocity=Vector3.ZERO
			actor.play(action,1.,false)
			var peak:=0.
			var first_impact:=INF
			var contact_at:=roundi(clip.contact_time*fps)
			var end:=floori(clip.duration*fps)
			for i in end:
				var age:=float(i-contact_at)*dt
				actor.animation_time=maxf(0.,clip.contact_time+age)
				actor.blend_left=maxf(0.,actor.blend_left-dt)
				actor.blend_source_time+=dt
				actor.idle_time+=dt
				actor.apply_pose(dt)
				var amount:=actor.visual_body_motion.landing
				peak=maxf(peak,amount)
				if amount>.002:first_impact=minf(first_impact,age)
				if absf(age)>.10001:continue
				if i==contact_at:contact_count+=1
				for hand in ["LeftHand","RightHand","LeftFoot","RightFoot"]:
					tested+=1
					var actual:=actor.skeleton.get_bone_global_pose(actor.skeleton.find_bone(hand))
					var expected:=actor.last_pose[clip.names.find(hand)]
					var gap:=actual.origin.distance_to(expected.origin)
					max_gap=maxf(max_gap,gap)
					var angle:=actual.basis.get_rotation_quaternion().angle_to(expected.basis.get_rotation_quaternion())
					max_turn=maxf(angle,max_turn)
					if gap>.0001 or angle>.002 or not actual.is_finite():failures+=1
				if absf(amount)>.001:failures+=1
			if action in ["attack","block","power"]:
				print("LAND ",fps," ",action," peak ",peak," first ",first_impact)
				if first_impact<.15 or first_impact>.55 or peak>1. or peak<.35:failures+=1
	print("JOINT SAMPLES ",tested," maximum angle ",rad_to_deg(max_turn)," deg")
	if contact_count!=64 or tested<4000:failures+=1
	print("SKIN CONTACT ", contact_count," events, worst ",max_gap*1000.," mm, failures ",failures)
	actor.queue_free()
	quit(failures)
