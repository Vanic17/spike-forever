extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var g=load("res://src/main.tscn").instantiate()
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	g.self_test=true
	g.started=true
	g.demo=false
	var failures: Array=[]
	for team in 2:
		for rotation in 6:
			g.rotations=[rotation,rotation]
			g.server=1-team
			g.reset_rally()
			g.possession=team
			g.pass_quality=.4
			var primary:int=g.Tactics.designated_setter(g,team)
			var point:Vector3=g.Tactics.world(team,1.,2.)
			point.y=g.contact_height("set")
			for i in range(team*6,team*6+6):
				g.receiver=i
				var picked:int=g.choose_setter(team,point,.75)
				if picked==i or picked<team*6 or picked>=team*6+6:failures.append([team,rotation,i])
			g.receiver=primary
			g.setter=g.choose_setter(team,point,1.)
			g.set_phase("SET" if team==0 else "CPU_SET")
			g.launch(point,1.)
			g.plan_attack(0,false)
			for frame in 8:
				g.move_players(.016)
				for p in g.players:p.tick(.016,false,false)
	var audio=g.match_audio
	audio.enabled=true
	audio.update_match_state(true,"RECEIVE")
	for sound in ["receive","set","block","tape","bounce"]:
		var channel=audio.next_voice
		audio.contact(sound,Vector3.ZERO,.45)
		if channel==audio.next_voice:failures.append(sound)
	for frame in 220:audio._process(.1)
	if audio.rally_age<21.:failures.append("crowd")
	print("SECOND TOUCH / AUDIO failures=",failures)
	g.free()
	quit(int(not failures.is_empty()))
