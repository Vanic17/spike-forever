extends SceneTree
const R=preload("res://src/rally_performances.gd")
func _initialize():
	call_deferred("run")
func run():
	var g=load("res://src/main.tscn").instantiate()
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	g.started=true
	g.demo=false
	g.self_test=true
	g.possession=0
	g.input_team=0
	g.receiver=4
	for kind in ["block","spike","net","shank","tip","serve"]:
		g.set_phase("RECEIVE")
		g.incoming_kind=kind
		g.clock_time=1.
		g.receive_deadline=1.5
		g.press_action()
		assert(g.armed and is_equal_approx(g.receive_offset,.5))
		for ms in [5,35,90]:
			g.clock_time=1.+ms*.001
			g.press_action()
			assert(is_equal_approx(g.receive_offset,.5))
		g.clock_time=1.39
		g.press_action()
		var expected:=.5 if kind=="serve" else .11
		assert(is_equal_approx(g.receive_offset,expected),kind)
		var quality:float=g.input_quality
		g.clock_time=1.49
		g.press_action()
		assert(is_equal_approx(g.receive_offset,expected) and quality==g.input_quality)
		print("RETRY ",kind," ",g.receive_offset)
	g.set_phase("RECEIVE")
	g.incoming_kind="block"
	g.clock_time=1.4
	g.press_action()
	g.clock_time=1.499
	g.press_action()
	assert(is_equal_approx(g.receive_offset,.1))
	for action in ["power","float"]:
		var found:Dictionary={}
		for i in 15:found[R.serve(action,i)]=true
		assert(found.size()==15)
	for source in R.BROKEN:
		var found:=false
		for i in 100:
			if R.alternate(source,i,true)==R.BROKEN[source]:found=true
		assert(found,source)
	for gait in ["run_drive","run_scan"]:
		var p=g.players[0]
		p.select_variant("run",gait)
		p.play("run",1.,true)
		p.blend_left=0.
		p.velocity=Vector3.BACK*p.clips.run.travel_speed
		var distance:=0.
		var first:=Vector3.ZERO
		for i in 45:
			p.animation_time=i/60.
			p.apply_pose(1./60.)
			var foot:Vector3=p.last_pose[p.clips.run.names.find("RightFoot")].origin
			if i==0:first=foot
			distance=maxf(distance,foot.distance_to(first))
		print("GAIT ",gait," right foot excursion ",distance)
		assert(distance>.15)
	var net=g.online_session
	net.active=true
	net.playing=true
	net.test_mode=true
	g.paused=false
	for side in 2:
		g.possession=side
		g.receiver=side*6+4
		g.set_phase("RECEIVE" if side==0 else "CPU_RECEIVE")
		g.incoming_kind="block"
		g.clock_time=2.
		g.receive_deadline=2.5
		for seq in 3:
			g.clock_time=[2.,2.28,2.44][seq]
			var command=preload("res://src/online_command89.gd").capture(g,side,"action")
			command.clock-=.03
			net.apply_command(side,seq+1,"action",true,{},-1.,command)
			var state=preload("res://src/online_state.gd")
			var snapshot=state.decode(state.encode(state.capture(g)))
			var feedback=snapshot.timing_results[side]
			assert(feedback.kind==("X REGISTRATO" if seq==0 else "X CORRETTO"))
		assert(is_equal_approx(g.receive_offset,.25))
		print("RETRY NETWORK PASS ",side)
	print("DEFENSE RETRY PASS")
	g.free()
	quit()