extends SceneTree

const Flow = preload("res://src/defense_flow.gd")

func _initialize():
	call_deferred("run")

func run():
	var game = load("res://src/main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	var p = game.players[0]
	p.post_point = false
	p.ready_stance = true
	p.block_ready_stance = false
	p.play("ready", 1., true)
	p.blend_left = 0.
	var clip = p.clips.ready
	var base = p.normalized_pose("ready", .1, true)
	var pose = base.duplicate()
	p.defense_flow.load_target = 1.
	p.defense_flow.animate(p, clip, pose, .3, Vector3.ZERO)
	var hips = clip.names.find("Hips")
	var change = base[hips].origin.y - pose[hips].origin.y
	assert(change > .08)
	for side in ["LeftFoot","RightFoot"]:
		var foot = clip.names.find(side)
		var drift = pose[foot].origin.distance_to(base[foot].origin)
		print(side," drift m ",drift)
		assert(drift < .003)
	print("Drop m ",change)
	p.defense_flow.driven = true
	for key in ["receive_braced80","receive_knee80","receive_knee_right80","dive_libero_side","dive_libero_side_right","dive_libero_slide","dive_libero_floor","dive_libero_sprint"]:
		var action := "receive" if key.begins_with("receive") else "dive"
		p.play("ready",1.,true)
		p.select_variant(action,key)
		assert(p.clips[action]==p.source_clips[key])
		p.play(action,1.,false)
		clip=p.clips[action]
		p.blend_left=0.
		p.animation_time=clip.contact_time
		base=p.normalized_pose(action,clip.contact_time,false)
		pose=base.duplicate()
		p.defense_flow.animate(p,clip,pose,.016,Vector3.ZERO)
		assert(base==pose)
		if action!="dive":continue
		var boost:=Flow.rise_boost(key)
		var seconds:=Flow.remaining(clip.contact_time,clip.recovery_end,clip.contact_time,boost)
		print(key," return seconds ",seconds," saved ",(clip.recovery_end-clip.contact_time)/1.15-seconds)
		assert(seconds>0 and seconds<(clip.recovery_end-clip.contact_time)/1.15)
		for hz in [30,60,120,144]:
			var previous:=0.
			for i in range(1,ceili(seconds*hz)+1):
				var t:=minf(float(i)/hz,seconds)
				var age:=Flow.rise_time(t*1.15,0.,boost)
				assert(age>=previous and age-previous<=1.52/hz+.0001)
				if t*1.15<=.21:assert(is_equal_approx(age,t*1.15))
				previous=age
			assert(absf(previous+clip.contact_time-clip.recovery_end)<.0001)
	print("DEFENSE FLOW PASS")
	game.queue_free()
	await process_frame
	quit()
