extends SceneTree
const Lessons=preload("res://src/tutorial_lessons.gd")

func _initialize():
	call_deferred("run")

func run():
	var game=load("res://src/main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.self_test=true
	var failures:Array=[]
	for team in 2:
		game.rotations=[0,0]
		game.server=1-team
		game.reset_rally()
		game.possession=team
		var setter:int=game.Tactics.designated_setter(game,team)
		game.phase="SERVE"
		game.toss_active=true
		game.toss_elapsed=0.
		if game.early_p1_setter(setter):failures.append("P1 starts before toss delay %d"%team)
		game.toss_elapsed=.13
		if not game.early_p1_setter(setter):failures.append("P1 receiving toss %d"%team)
		game.server=team
		if game.early_p1_setter(setter):failures.append("P1 serving toss %d"%team)
		game.server=1-team
		game.toss_active=false
		game.receiver=team*6+3
		game.pass_quality=.98
		var side:=1. if team==0 else -1.
		for i in range(team*6,team*6+6):
			game.players[i].position=Vector3(-4.5,0,(3.+i%6)*side)
		game.players[setter].position=Vector3(2.,0,4.2*side)
		var point:=Vector3(.4,2.4,1.3*side)
		if game.choose_setter(team,point,.86)!=setter:failures.append("P1 clean %d"%team)
		game.receiver=setter
		if game.choose_setter(team,point,.86)==setter:failures.append("P1 double touch %d"%team)
	var tutorial=game.tutorial
	for category in ["attack","set","receive"]:
		var lessons:=Lessons.all(category)
		for index in lessons.size():
			var lesson:Dictionary=lessons[index]
			if lesson.id not in ["first_tempo","middle_seven","overpass_hit","overpass_pass","retime","disguise_false","disguise_true","second_2","second_3","second_7"]:continue
			tutorial.start_lesson(category,index)
			tutorial.resume()
			if lesson.id in ["first_tempo","middle_seven"]:
				if game.phase!="SET" or not game.armed or game.planned_direction!=1 or game.planned_fast!=lesson.get("fast",false):
					failures.append(lesson.id)
				for frame in 400:
					if game.phase!="SET":break
					game.step(1./120.)
				if game.phase!="ATTACK" or game.destination!=1:
					failures.append(lesson.id+" contact")
			if lesson.id=="overpass_hit":
				game.press_action("dump")
				if game.phase!="ATTACK":failures.append(lesson.id)
			elif lesson.id=="overpass_pass":
				if game.incoming_kind!="overpass" or game.phase!="RECEIVE":failures.append(lesson.id)
			elif lesson.has("second"):
				game.aim=lesson.aim
				game.press_action("second")
				if game.setter_second96!=lesson.second:failures.append(lesson.id)
			elif lesson.has("disguise"):
				Input.action_press("block_right")
				game.press_action("alternate" if lesson.fast else "action")
				Input.action_release("block_right")
				if not game.setter_disguise:failures.append(lesson.id)
	print("TUTORIAL110 ",failures)
	game.free()
	quit(int(not failures.is_empty()))
