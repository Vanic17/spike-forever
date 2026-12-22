extends SceneTree
const Motion=preload("res://src/motion_prototypes.gd")
func _initialize():call_deferred("run")
func run():
	var g=load("res://src/main.tscn").instantiate()
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	g.self_test=true
	g.started=true
	g.reset_rally()
	var clip=g.clips[Motion.HIGH_DIG]
	print("OPEN CONTACT ",clip.contact_offset)
	var failures=[]
	if clip.contact_offset.y<1.46 or clip.contact_offset.y>2.22: failures.append("height")
	for team in 2:
		g.possession=team
		g.receiver=team*6+3
		g.winner_team=-1
		g.late_receive=false
		var p=g.players[g.receiver]
		p.rotation.y=PI if team==0 else 0.
		var side:=1. if team==0 else -1.
		g.set_phase("RECEIVE" if team==0 else "CPU_RECEIVE")
		g.ball_pos=Vector3(0,3.2,-1.*side)
		g.launch(Vector3(0,.105,8.*side),.51)
		var offset:Vector3=clip.contact_offset*p.height_scale90
		var hit=g.BallFlight.intercept(g.ball_pos,g.ball_vel,g.flight_spin,offset.y,g.flight_gravity)
		p.position=hit.point-p.global_basis*offset
		p.velocity=Vector3.ZERO
		g.flight_left=.5
		var ready:Vector3=p.position
		p.position.x+=3.
		if g.try_high_defense(g.receiver):failures.append("unreachable")
		p.position=ready
		if not g.try_high_defense(g.receiver):failures.append("selection")
		g.ball_pos=hit.point
		if not g.validate_contact(g.receiver,"receive"):failures.append("hands")
	var runner=g.players[2]
	runner.play("run",1.,true)
	runner.block_ready_stance=false
	runner.post_point=false
	runner.defense_flow.chasing=true
	var run_clip=g.clips.run
	for frame in 24:
		var pose=Motion.normalized(run_clip,frame/60.,true)
		runner.defense_flow.animate(runner,run_clip,pose,1./60.,Vector3(2.,0.,5.))
	if runner.defense_flow.sprint<.8:failures.append("start")
	runner.defense_flow.chasing=false
	for frame in 24:
		var pose=Motion.normalized(run_clip,frame/60.,true)
		runner.defense_flow.animate(runner,run_clip,pose,1./60.,Vector3.ZERO)
	if runner.defense_flow.sprint>.02:failures.append("stop")
	print("HIGH CHECK ",failures)
	if failures.is_empty() and "--bake" in OS.get_cmdline_user_args():
		var lib=Motion.supplement(g.clips)
		if ResourceSaver.save(lib,Motion.LIBRARY_PATH,ResourceSaver.FLAG_COMPRESS)!=OK:failures.append("save")
		print("BAKED ",lib.get_animation_list().size())
	g.free()
	quit(int(not failures.is_empty()))
