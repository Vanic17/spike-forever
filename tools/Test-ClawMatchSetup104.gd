extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var game=load("res://src/main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	var menu
	for child in game.get_children():
		if child.get_script()==load("res://src/start_menu.gd"):menu=child
	var clubs=menu.clubs
	clubs.match_setup()
	await process_frame
	var own:Button=clubs.formation_buttons[0]
	var opponent:Button=clubs.formation_buttons[1]
	assert(own.is_visible_in_tree() and not opponent.is_visible_in_tree())
	var away_kit:Control=clubs.settings_points.get_node(clubs.settings_points.focus_neighbor_top)
	assert(away_kit.get_node(away_kit.focus_neighbor_bottom)==clubs.settings_points)
	clubs.setup_start.pressed.emit()
	assert(clubs.formation_dialog.visible)
	assert(clubs.formation_done99[1]=="")
	print("Exhibition shows only home formation and skips the CPU focus target")
	quit()
