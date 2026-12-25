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
		if child.get_script()==load("res://src/start_menu.gd"): menu=child.settings_menu
	var service=game.preferences
	service.dry_run=true
	service.config_path="user://audio-settings111-test.cfg"
	menu.open()
	menu.show_page(2)
	menu.fields.music_volume.grab_focus()
	var press:=InputEventAction.new()
	press.action="ui_left"
	press.pressed=true
	menu._input(press)
	var passed:bool=menu.fields.music_volume.value==95.
	menu.fields.crowd_volume.value=0.
	menu.fields.effects_volume.value=40.
	menu.show_page(0)
	menu.show_page(2)
	passed=passed and menu.fields.music_volume.value==95.
	await menu.apply_changes()
	var crowd:=AudioServer.get_bus_index("ArenaCrowd")
	var effects:=AudioServer.get_bus_index("MatchEffects")
	passed=passed and AudioServer.is_bus_mute(crowd)
	passed=passed and AudioServer.get_bus_send(effects)==&"Arena"
	passed=passed and is_equal_approx(AudioServer.get_bus_volume_db(effects),linear_to_db(.4))
	var config:=ConfigFile.new()
	passed=passed and config.load(service.config_path)==OK
	passed=passed and int(config.get_value("settings","music_volume",0))==95
	passed=passed and game.match_audio.whistle.bus==&"Referee"
	print("AUDIO SETTINGS111 ", "PASS" if passed else "FAIL")
	game.free()
	quit(0 if passed else 1)
