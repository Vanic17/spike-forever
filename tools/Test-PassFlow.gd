extends SceneTree
## Deterministic game routes, including true hand validation, at fixed physics rate.
const DT := 1. / 120.
var g
var failures := 0
var contacts := 0
var traces := {}
var moving := 0
var early := 0.
var worst := 0.
var peak_step := 0.

func _initialize():
	call_deferred("run")

func check(ok:bool, detail:String):
	if not ok:
		print("FAIL ",detail)
		failures+=1

func run():
	seed(2930)
	preload("res://src/visual_pose_continuity.gd").enabled=true
	preload("res://src/visual_body_motion.gd").enabled=true
	g=load("res://src/main.tscn").instantiate()
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	g.self_test=true
	g.demo=false
	g.started=true
	g.match_audio.enabled=false
	g.replay.enabled=false
	for level in 3:
		g.preferences.data.cpu_difficulty=level
		g.difficulty=level
		check(g.cpu_level()==level,"difficulty")
		trial("shank","receive_step",Vector3(3.2,0,0),108,level)
		trial("block","receive_low",Vector3(-2.2,0,0),85,level)
		trial("net","receive_squat",Vector3(1.35,0,1.35),80,level)
		trial("spike","receive_open_hands",Vector3(-.12,0,0),39,level)
		trial("shank","receive_step",Vector3(1.5,0,0),84,level,true)
		trial("serve","receive_braced80",Vector3(.34,0,0),54,level,false,true)
		late_dig(level)
		reassignment(level)
	remote_pass()
	print("FLOW %d contacts, %d runs, mean lead %.3fs, max remaining %.3fm, max hand step %.3fm, %d failures" % [contacts,moving,early/maxi(1,moving),worst,peak_step,failures])
	g.free()
	quit(1 if failures>0 else 0)

func trial(kind:String, variant:String, offset:Vector3, ticks:int, level:int, redirect:=false, delay:=false):
	g.server=0
	g.rotations=[0,0]
	g.reset_rally()
	g.rng.seed=1804
	g.possession=1
	g.receiver=10
	g.set_phase("CPU_RECEIVE")
	g.incoming_kind=kind
	g.incoming_power=.6
	g.cpu_defense.reset()
	var p=g.players[g.receiver]
	p.position=Vector3(-offset.x*.5,0,-6.8)
	p.rotation.y=0.
	p.velocity=Vector3.ZERO
	p.acceleration=Vector3.ZERO
	p.play("ready",1.,true)
	p.blend_left=0.
	p.select_variant("receive",variant)
	p.render_at_draw=true
	p.apply_pose(DT)
	var stance:Vector3=p.position+offset
	g.ball_pos=Vector3(.5,2.1,-.2)
	g.launch(p.contact_world("receive")+offset,ticks*DT)
	g.scramble_ready[g.receiver]=g.clock_time
	if delay:g.cpu_defense.prepare(g)
	var hand_id:int=p.skeleton.find_bone("LeftHand")
	var last:Vector3=p.skeleton.global_transform*p.skeleton.get_bone_global_pose(hand_id).origin-p.position
	var id:=variant+("_redirect" if redirect else "")
	var trace:=[]
	var switched:=false
	var began:=false
	var starts:=0
	var lead:=0.
	var gap:=0.
	var waits:=0
	var lag:=0
	var step:=0.
	while ticks>0:
		if redirect and not switched and ticks==14:
			switched=true
			began=false
			ticks=90
			stance=p.position+Vector3(-2.4,0,0)
			g.launch(p.contact_world("receive")+stance-p.position,ticks*DT)
		g.flight_left=ticks*DT
		g.clock_time+=DT
		g.phase_time+=DT
		g.move_players(DT)
		for a in g.players:a.tick(DT,false,false)
		var passing:bool=p.clip_name=="receive" and not p.looping
		if switched and ticks>60 and passing:lag+=1
		if passing and g.clock_time<g.scramble_ready[g.receiver]:waits+=1
		if passing and not began:
			lead=g.flight_left
			gap=p.position.distance_to(stance)
			starts+=1
		began=passing
		# Compare the full approach and transition clock. Reaction latency
		# belongs to CPU skill, so a separate case exercises it below.
		trace.append([p.clip_name,snappedf(p.blend_left,.0001) if passing else 0.,snappedf(p.animation_time,.0001) if passing else 0.])
		if ticks%2==1:
			p.apply_pose(2.*DT)
			var hand:Vector3=p.skeleton.global_transform*p.skeleton.get_bone_global_pose(hand_id).origin-p.position
			if level==0 and (ticks<32 or (switched and ticks>65)) and OS.get_cmdline_user_args().has("--trace"):
				print("WRIST ",id," ",ticks," ",p.clip_name," ",snappedf(p.blend_left,.001)," ",snappedf(last.distance_to(hand),.001)," ",hand.snapped(Vector3.ONE*.01)," raw ",(p.current_hand(true)-p.position).snapped(Vector3.ONE*.01))
			if ticks<30 or switched:step=maxf(step,last.distance_to(hand))
			last=hand
		ticks-=1
	if level==0:traces[id]=trace
	elif not delay:check(trace==traces[id],"different clock "+id)
	g.ball_pos=g.flight_target
	var hit:bool=g.validate_contact(g.receiver,"receive")
	if hit:contacts+=1
	if offset.length()>1.:
		moving+=1
		early+=lead
		worst=maxf(worst,gap)
	peak_step=maxf(peak_step,step)
	print("FLOW ",level," ",id," lead=%.3f gap=%.3f step=%.3f starts=%d stale=%d waiting=%d hit=" % [lead,gap,step,starts,lag,waits],hit)
	check(hit,id+" contact error "+str(p.position.distance_to(stance)))
	check(began and starts==(2 if redirect else 1),id+" pass entries")
	check(waits==0 and lag==0,id+" stale pose")
	check(step<.22,id+" wrist discontinuity")
	if offset.length()>1.:
		check(lead<=.315 and gap<.62,id+" premature platform")
	# Preserve the ball contact, then let a real support stride take over.
	for tick in 17:
		p.velocity=Vector3(3.,0,0)
		p.locomotion(3.,DT)
		p.tick(DT,false,false)
		if tick%2==1:p.apply_pose(2.*DT)
	check(p.looping and p.clip_name not in ["idle","ready","relaxed"],id+" trapped on exit")

func reassignment(level:int):
	g.reset_rally()
	g.possession=1
	g.receiver=10
	g.set_phase("CPU_RECEIVE")
	g.incoming_kind="block"
	var p=g.players[g.receiver]
	p.play("ready",1.,true)
	p.rotation.y=0.
	p.select_variant("receive","receive_step")
	p.velocity=Vector3.ZERO
	g.launch(p.contact_world("receive"),.16)
	g.move_players(DT)
	p.tick(DT,false,false)
	check(p.clip_name=="receive","missing preparation")
	g.receiver=9
	g.launch(g.players[9].contact_world("receive"),.56)
	g.move_players(DT)
	check(p.looping and p.reach_weight==0.,"previous receiver retained the ball")
	check(not p.pass_due(p.contact_world("receive")+Vector3.RIGHT*3.,.13,g.shot_serial),"unreachable platform")
	print("FLOW reassignment ",level," ",p.clip_name)

func late_dig(level:int):
	g.server=1
	g.reset_rally()
	g.input_team=0
	g.possession=0
	g.receiver=4
	g.set_phase("RECEIVE")
	g.incoming_kind="serve"
	g.incoming_power=.8
	g.last_touch=1
	g.touches=[0,0]
	var p=g.players[4]
	p.position=Vector3(0,0,6)
	p.velocity=Vector3.ZERO
	p.rotation.y=PI
	p.play("ready",1.,true)
	for i in [0,1,2,3,5]:g.players[i].position=Vector3(i-2,0,2)
	var low:Vector3=p.source_clips.dive_slide77.contact_offset*p.height_scale90
	g.ball_vel=Vector3(0,-3,0)
	g.ball_pos=p.position+p.global_basis*low+Vector3.UP*(.093*3.+.5*g.G*.093*.093)
	g.flight_spin=Vector3.ZERO
	g.flight_gravity=g.G
	g.flight_target=g.ball_pos+Vector3.UP*.18
	g.airborne=true
	g.flight_left=0.
	g.receive_deadline=g.clock_time-.06
	g.armed=false
	var before:int=g.test_contacts
	g.press_action()
	check(g.armed and g.dive_motions.has(4),"late input rejected")
	for tick in 16:
		if g.phase!="RECEIVE":break
		g.step(DT)
	check(g.test_contacts==before+1,"late save must meet the real flight")
	print("FLOW late save ",level," contacts ",g.test_contacts-before)

func remote_pass():
	const State=preload("res://src/online_state.gd")
	g.reset_rally()
	g.possession=1
	g.receiver=10
	g.set_phase("CPU_RECEIVE")
	var p=g.players[g.receiver]
	p.velocity=Vector3(3.5,0,0)
	p.play("cross_left",1.,true)
	p.apply_pose(2.*DT)
	var packet:=State.decode(State.encode(State.capture(g)))
	packet.arrived=Time.get_ticks_msec()/1000.
	var session:={"game":g,"buffered":[packet],"render_clock84":-1.,"last_contact":g.test_contacts,"last_scores":g.scores.duplicate()}
	State.render(session,2.*DT)
	check(p.defense_flow.intercepting,"remote run")
	var frame:Dictionary=packet.players[10]
	frame.clip_name="receive"
	frame.looping=false
	frame.animation_speed=1.15
	frame.animation_time=p.clips.receive.contact_time-.11*1.15
	State.render(session,2.*DT)
	check(p.clip_name=="receive" and p.blend_left>0. and p.blend_left<.11,"remote short entry")
	frame.animation_time=p.clips.receive.contact_time
	State.render(session,2.*DT)
	check(p.blend_left==0.,"remote contact still blending")
	print("FLOW remote receive ",p.blend_left)
