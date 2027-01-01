extends SceneTree
# End-to-end check with both serve motions, live foot snapshots and input.
const Layout = preload("res://src/rotation_layout.gd")
var g
var failures := 0
var sets := 0
var clean := 0
var cases := 0

func _initialize():
	call_deferred("run")

func run():
	g=load("res://src/main.tscn").instantiate()
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	g.self_test=true
	g.demo=false
	g.started=true
	g.match_audio.enabled=false
	g.replay.enabled=false
	for team in 2:
		for rotation in 6:
			for serve in 2:
				trial(team,rotation,serve)
	print("SIDEOUT ",cases," services / ",sets," second touches / ",clean," clean / ",failures," failures")
	g.free()
	quit(1 if failures>0 or sets<20 or clean<12 else 0)

func trial(team:int, rotation:int, serve:int):
	g.rotations=[rotation,rotation]
	g.server=1-team
	g.reset_rally()
	g.rng.seed=34191+rotation*2+serve
	g.serve_type=serve
	g.serve_power=.74
	g.input_quality=1.
	g.set_dir=0
	var specialist:int=g.Tactics.designated_setter(g,team)
	var before:int=g.test_contacts
	var log_start:int=g.contact_log.size()
	var which:=-1
	var assigned:=-1
	var quality:=0.
	var smallest:=INF
	g.begin_serve_toss()
	for frame in 720:
		if g.phase=="RECEIVE" and not g.armed and g.receive_deadline-g.clock_time<=.035:
			g.press_action()
		if g.phase in ["SET","CPU_SET"]:
			if assigned<0:
				which=g.receiver
				assigned=g.setter
				quality=g.pass_quality
			if g.phase=="SET" and not g.armed:g.press_action()
		g.step(1./120.)
		for other in range(team*6,team*6+6):
			if other!=specialist:
				smallest=minf(smallest,g.players[specialist].position.distance_to(g.players[other].position))
		if frame%4==0:
			for p in g.players:p.apply_pose(1./30.)
		if g.phase in ["POINT","LOOSE","ATTACK","CPU_ATTACK"] or g.test_contacts>=before+2:break
	var legal:bool=g.rotation_context.service_snapshot.get("legal",false)
	# register_touch counts the receiving team's touches. The serve is
	# logged separately by validate_contact along with both plays.
	var served:bool=g.contact_log.size()>log_start and g.contact_log[log_start].action in ["power","float"]
	var second:bool=g.test_contacts==before+2 and g.contact_log.size()==log_start+3 and g.contact_log.back().player==g.setter
	var pristine:bool=assigned>=0 and quality>=.75 and which!=specialist
	var ok:bool=legal and served and smallest>=.775 and (assigned<0 or (second and which!=g.setter))
	if pristine:
		clean+=1
		ok=ok and assigned==specialist and g.setter==specialist
	if second:sets+=1
	cases+=1
	if not ok:failures+=1
	print("PLAY ",team," ",Layout.LABELS[rotation]," ",serve," legal ",legal," q ",snappedf(quality,.01)," ",which," -> ",assigned," -> ",g.setter," ",g.setter_action," ",g.phase," touches ",g.test_contacts-before," spacing ",snappedf(smallest,.01)," ok ",ok)
	if not ok:print("CAUSE ",str(g.rally_events.slice(-2)).left(500))
