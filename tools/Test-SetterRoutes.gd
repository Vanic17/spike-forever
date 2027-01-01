extends SceneTree
# Six receive formations mirrored across the net. Track the physical route
# to the second touch, including the release before the first pass.
const Layout=preload("res://src/rotation_layout.gd")
const AI=preload("res://src/rally_ai.gd")
var g
var hz:=60
var failures:=0
var rows: Array=[]
func _initialize():call_deferred("run")
func run():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--hz="):hz=int(arg.get_slice("=",1))
	g=load("res://src/main.tscn").instantiate()
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	g.started=true
	g.demo=false
	g.self_test=true
	for team in 2:
		for rotation in 6:
			for passer in [0,3,4 if rotation in [0,1,5] else 1]:
				trial(team,rotation,passer)
	print("ROUTES ",rows.size()," failed ",failures," Hz ",hz)
	g.free()
	quit(1 if failures>0 else 0)

func trial(team:int,rotation:int,passer:int):
	var dt:=1./hz
	var fast:bool="--fast" in OS.get_cmdline_user_args()
	var incoming:=.52 if fast else .72
	g.rotations=[rotation,rotation]
	g.server=1-team
	g.reset_rally()
	g.rng.seed=21000+rotation*10+passer
	g.shot_serial=100+rotation*10+passer
	g.set_dir=0
	var specialist:int=g.Tactics.designated_setter(g,team)
	var p=g.players[specialist]
	var start:Vector3=p.position
	var path: Array=[]
	var goal:Vector3=AI.receiving_setter_base(g,specialist,team)
	var minimum:=INF
	var travel:=0.
	var away:=0.
	var wait:=0.
	var worst:=0.
	var index:=team*6+passer
	var passer_point:Vector3=g.players[index].contact_world("receive")
	g.toss_active=true
	for frame in roundi(hz*.30):
		g.toss_elapsed=frame*dt
		g.clock_time+=dt
		g.phase_time+=dt
		g.move_players(dt)
		for a in g.players:a.tick(dt,false,false)
	g.toss_active=false
	g.possession=team
	g.receiver=index
	g.incoming_kind="serve"
	g.incoming_power=.64
	g.set_phase("RECEIVE" if team==0 else "CPU_RECEIVE")
	g.armed=true
	g.input_quality=.85 if fast else .98
	g.receive_offset=.02
	g.flight_target=passer_point
	g.flight_left=incoming
	g.ball_pos=Vector3(0,3.1,0)
	g.ball_vel=Vector3.ZERO
	for frame in roundi(incoming*hz):
		g.clock_time+=dt
		g.phase_time+=dt
		g.flight_left=maxf(0.,g.flight_left-dt)
		var prev:Vector3=p.position
		if frame%maxi(1,hz/20)==0:path.append([prev.x,prev.z])
		g.move_players(dt)
		for a in g.players:a.tick(dt,false,false)
		if "--steps" in OS.get_cmdline_user_args() and passer==0 and rotation==0 and team==0 and frame%maxi(1,hz/12)==0:
			print("PRE ",frame," ",prev," ",p.target," ",p.velocity," ",g.players[index].position)
		travel+=p.position.distance_to(prev)
		away+=maxf(0.,p.position.distance_to(goal)-prev.distance_to(goal))
		for other in range(team*6,team*6+6):
			if other!=specialist:minimum=minf(minimum,p.position.distance_to(g.players[other].position))
	var at_pass:Vector3=p.position
	path.append([at_pass.x,at_pass.z])
	g.ball_pos=g.players[index].contact_world("receive")
	var prior:int=g.test_contacts
	g.receive_ball()
	var first:int=g.setter
	var duration:float=g.flight_left
	var point:Vector3=g.flight_target
	var original:Vector3=p.stance_for_contact(g.second_touch_contact_action(),point)
	g.armed=true
	g.input_quality=.95
	var travelled:=0.
	var backtrack:=0.
	var span:=0.
	var trace:=[]
	for frame in 4*hz:
		if g.phase not in ["SET","CPU_SET"]:break
		var goal_now:Vector3=p.stance_for_contact(g.second_touch_contact_action(),g.flight_target)
		var prev:Vector3=p.position
		g.step(dt)
		var distance:=prev.distance_to(p.position)
		travelled+=distance
		backtrack+=maxf(0.,p.position.distance_to(goal_now)-prev.distance_to(goal_now))
		span=maxf(span,distance)
		if frame%maxi(1,hz/20)==0:path.append([prev.x,prev.z])
		if frame%maxi(1,hz/10)==0:trace.append([str(prev),str(p.target),str(goal_now)])
		if prev.distance_to(goal_now)>.5 and distance<.001 and g.setter==specialist:wait+=dt
		else:wait=0.
		worst=maxf(worst,wait)
		for other in range(team*6,team*6+6):
			if other!=specialist:minimum=minf(minimum,p.position.distance_to(g.players[other].position))
	# The CPU can legally dump instead of setting on its second touch.
	var ok:bool=g.test_contacts==prior+2 and (g.phase in ["ATTACK","CPU_ATTACK"] or (g.setter_action=="dump" and g.phase in ["RECEIVE","CPU_RECEIVE"]))
	var row:={"t":team,"r":Layout.LABELS[rotation],"p":passer,"q":snappedf(g.pass_quality,.01),"pre":snappedf(travel,.01),"pre_away":snappedf(away,.01),"pass_gap":snappedf(at_pass.distance_to(goal),.01),"chosen":first,"actual":g.setter,"s":specialist,"extra":snappedf(travelled-at_pass.distance_to(original),.01),"away":snappedf(backtrack,.01),"stall":snappedf(worst,.01),"dt":snappedf(duration,.01),"min":snappedf(minimum,.01),"ok":ok,"action":g.setter_action,"start":str(start),"end":g.phase,"n":g.test_contacts-prior}
	rows.append(row)
	print("ROUTE ",JSON.stringify(row))
	if "--trace-routes" in OS.get_cmdline_user_args():
		print("TRACK ",team," ",rotation," ",passer," ",JSON.stringify(trace))
		print("PATH ",team," ",rotation," ",passer," ",JSON.stringify(path))
	if not ok or (g.pass_quality>=.7 and (first!=specialist or g.setter!=specialist)) or span>7.2*dt+.025 or worst>.25 or minimum<.775 or (g.pass_quality>=.8 and g.setter_action=="dive"):failures+=1
