extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var game=load("res://src/main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	var failures:Array=[]
	if root.title!="Spike Forever":failures.append("window title")
	var host
	for child in game.get_children():
		if child.get_script()==load("res://src/start_menu.gd"):host=child
	if host.exit_button.text!="ESCI" or host.exit_button.pressed.get_connections().is_empty():failures.append("exit")
	host.settings_menu.open()
	var levels=host.settings_menu.fields.cpu_difficulty
	if levels.item_count!=3 or levels.get_selected_metadata()!=2:failures.append("difficulty choices")
	game.use_player_stats=false
	game.out_of_system=1
	game.set_quality=1.
	var powers:Array=[]
	for level in 3:
		game.preferences.data.cpu_difficulty=level
		game.rng.seed=1234
		powers.append(game.RallyAI.cpu_attack_power(game))
	if not (powers[0]<powers[1] and powers[1]<powers[2]):failures.append("CPU attack levels")
	game.server=0
	game.reset_rally()
	game.serve_type=1
	var server=game.players[game.server_index(0)]
	game.ball_pos=server.contact_world("power")
	game.serve_ball(0,1.0)
	if game.phase!="CPU_RECEIVE" or game.winner_team!=-1:failures.append("first gold serve "+game.phase)
	print("MATCH OPTIONS112 ",failures)
	game.free()
	quit(int(not failures.is_empty()))
