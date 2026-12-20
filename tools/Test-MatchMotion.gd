extends SceneTree

const Library = preload("res://src/motion_prototypes.gd")
const MatchMotion = preload("res://src/match_motion.gd")
const Block = preload("res://src/block_response.gd")
const Flight = preload("res://src/ball_flight.gd")
const OnlineState = preload("res://src/online_state.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game = load("res://src/main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	var player = game.players[0]
	var library = player.pose_tree.library
	var counts := {"attack":0,"set":0,"receive":0}
	var worst_contact := 0.
	var smallest_motion := INF
	var largest_step := 0.
	for label: String in MatchMotion.STROKES:
		var action := label.get_slice("_",0)
		if label.begins_with("set_match_quick"): action = "fast_set"
		counts[label.get_slice("_",0)] += 1
		var source: String = MatchMotion.STROKES[label][0]
		assert(game.clips.has(label) and library.has_animation(label), label)
		var clip = game.clips[label]
		var base = game.clips[source]
		assert(clip.contact_time == base.contact_time and clip.contact_offset == base.contact_offset, label)
		assert(clip.recovery_end == base.recovery_end and clip.takeoff_time == base.takeoff_time, label)
		var gap := 0.
		var change := 0.
		for mirrored in [false,true]:
			player.left_handed=mirrored
			player.play("ready",1.,true)
			player.select_variant(action,label)
			assert(player.native_clip_name(action)==label)
			var encoded := OnlineState.encode(OnlineState.capture(game))
			var decoded := OnlineState.decode(encoded)
			assert(OnlineState.valid(decoded) and decoded.players[0].variants[action]==label)
			for age in [-.034,0.,.034]:
				var before = player.normalized_pose("source:"+source,clip.contact_time+age,false)
				var after = player.normalized_pose(action,clip.contact_time+age,false)
				for joint in ["LeftHand","RightHand","LeftFoot","RightFoot"]:
					var j: int = clip.names.find(joint)
					gap=maxf(gap, before[j].origin.distance_to(after[j].origin))
			for n in range(-18,20):
				var time: float = clampf(clip.contact_time+float(n)/30.,0.,clip.duration)
				var a = player.normalized_pose("source:"+source,time,false)
				var b = player.normalized_pose(action,time,false)
				for joint in ["RightHand","LeftHand"]:
					var k: int = clip.names.find(joint)
					change=maxf(change,a[k].origin.distance_to(b[k].origin))
			var prev: Vector3
			for i in ceili(clip.duration*120.):
				var t: float = float(i)/120.
				var pose = player.normalized_pose(action,t,false)
				var hand: Vector3 = pose[clip.names.find("RightHand")].origin
				assert(hand.is_finite(), label)
				if i>0: largest_step=maxf(largest_step,prev.distance_to(hand))
				prev=hand
		print(label," contact delta ",gap," motion delta ",change)
		assert(gap<.012, label+": contact moved "+str(gap))
		assert(change>.035, label+": variant needs visible motion")
		worst_contact=maxf(worst_contact,gap)
		smallest_motion=minf(smallest_motion,change)
	print("MATCH MOTION ",counts," worst_contact_m=",worst_contact," minimum_visible_motion_m=",smallest_motion," max_hand_step_120hz_m=",largest_step)
	assert(counts=={"attack":10,"set":10,"receive":10})
	test_selection()
	test_rebounds()
	if "--bake" in OS.get_cmdline_user_args():
		var supplement := Library.supplement(game.clips)
		assert(ResourceSaver.save(supplement,Library.LIBRARY_PATH,ResourceSaver.FLAG_COMPRESS)==OK)
		print("MATCH MOTION BAKED ",supplement.get_animation_list().size())
	game.free()
	quit()

func test_selection() -> void:
	var selected := {}
	for serial in range(1,21):
		for direction in 4:
			for back_row in [false,true]:
				for wide_middle in [false,true]:
					selected[MatchMotion.attack("attack",direction,.89,serial,back_row,wide_middle)] = true
		for back in [false,true]:
			for quick in [false,true]:
				for speed in [.2,2.4]:
					for quality in [.61,.91]:
						selected[MatchMotion.setting("set",back,speed,quality,serial,quick)] = true
		for x in [-.7,0.,.7]:
			for z in [-.4,.7]:
				for height in [.93,1.52]:
					for incoming in ["serve","spike","block"]:
						for power in [.49,.75]:
							selected[MatchMotion.receive("receive",Vector3(x,height,z),incoming,power,serial)] = true
	for label in MatchMotion.STROKES:
		assert(selected.has(label),"No gameplay selector reaches "+label)
	print("MATCH MOTION all 30 clips selectable")

func test_rebounds() -> void:
	var own_side := 0
	var other_side := 0
	for defender in [0,1]:
		var side := 1. if defender==0 else -1.
		var incoming := Vector3(.1,-5.,side*27.)
		var point := Vector3(.8,2.95,side*.18)
		for y in [-.2,.65,.95]:
			var r := Block.solve(incoming,defender,.52,.84,.48,Vector3(.1,y,-.55 if y<0 else .19))
			assert(r.kind=="block_touch")
			var reception := Flight.intercept(point,r.velocity,Vector3.ZERO,1.05)
			assert(not reception.is_empty() and reception.seconds>.25)
			print("rebound ",defender," ",r.detail," ",reception)
			assert(absf(reception.point.x)<4.5 and absf(reception.point.z)<9.)
			if reception.point.z*side>0.: own_side+=1
			else: other_side+=1
		assert(Block.solve(incoming,defender,.98,.98,.03).kind=="stuff_block")
		assert(Block.solve(incoming,defender,.43,.75,1.15).kind=="block_tool")
	assert(own_side>=2 and other_side>=2)
	print("MATCH BLOCK playable trajectories own=",own_side," opposite=",other_side)
