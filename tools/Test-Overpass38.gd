extends SceneTree
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var game=load("res://src/main.tscn").instantiate(); root.add_child(game)
	game.set_process(false); game.set_physics_process(false); game.started=true; game.self_test=true; game.demo=false
	var cases:=0
	for team in 2:
		for rotation in 6:
			game.rotations=[rotation,rotation]; game.server=1-team; game.reset_rally(); game.rng.seed=3800+rotation
			var front: Array=[]
			for i in range(team*6,team*6+6):
				var player=game.players[i]; player.rotation.y=PI if team==0 else 0; player.velocity=Vector3.ZERO; player.acceleration=Vector3.ZERO
				player.clip_name="idle"; player.looping=true; player.steering_ready=false
				if game.Tactics.front(i,rotation): front.append(i)
				player.position=game.Tactics.world(team,-3+(i%3)*3,6)
			for k in 3: game.players[front[k]].position=game.Tactics.world(team,-2.5+k*2.5,1.0)
			game.ball_pos=game.Tactics.world(1-team,0,1.5); game.ball_pos.y=1.2
			game.incoming_kind="overpass"; game.incoming_power=0.18; game.out_of_system=-1
			var landing: Vector3=game.Tactics.world(team,0,2.0); landing.y=0.105
			game.input_team=team
			game.send_to_court(1-team,landing,1.8)
			if game.phase not in ["RECEIVE","CPU_RECEIVE"] or game.overpass_attack_team!=-1:
				push_error("A returned pass must start in reception")
				quit(1)
				return
			if team==0 and rotation%2==0:
				game.clock_time=game.receive_deadline-.04
				game.press_action("action")
				if not game.armed or game.phase!="RECEIVE":
					push_error("Cross must arm the first touch")
					quit(1)
					return
			else:
				game.press_action("dump")
				if team==0 and (game.phase!="ATTACK" or game.overpass_attack_team!=team or not game.armed):
					push_error("Circle must arm the reachable direct attack")
					quit(1)
					return
				if team==1 and game.phase!="CPU_RECEIVE":
					push_error("The CPU must continue in reception")
					quit(1)
					return
			cases+=1
	print("OVERPASS CHOICE PASS ",cases," rotations and sides")
	game.free()
	quit()
