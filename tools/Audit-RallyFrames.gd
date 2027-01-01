extends SceneTree
# Controlled 1080p offscreen comparison. Run with isolated user directories,
# dummy audio, --resolution 1920x1080 --position 19000,19000 -- --label=run.
# Timings include two 120 Hz physics ticks per draw, offscreen submission and sync.
const OUTPUT="res://.tmp/delivery/"
var game
var label:="live"
var trial_seed:=194260
var file:FileAccess
var records:=[]

func _initialize():
	call_deferred("run")

func run():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--label="):label=arg.get_slice("=",1).validate_filename()
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	preload("res://src/visual_pose_continuity.gd").enabled=true
	preload("res://src/visual_body_motion.gd").enabled=true
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	root.mode=Window.MODE_WINDOWED
	root.position=Vector2i(19000,19000)
	root.size=Vector2i(1920,1080)
	root.content_scale_size=root.size
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	game=load("res://src/main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	# Off-screen windows can still receive keyboard/controller events.
	# Let only the simulated demo control these filmed points.
	game.set_process_input(false)
	game.set_process_unhandled_input(false)
	root.gui_disable_input=true
	for child in game.get_children():
		if child is CanvasLayer: child.hide()
		if child.get_script()==load("res://src/start_menu.gd"): child.free()
	game.started=true
	game.demo=true
	game.paused=false
	game.replay.enabled=false
	game.match_audio.enabled=false
	game.rng.seed=trial_seed
	seed(trial_seed)
	game.server=0
	game.rotations=[0,0]
	game.reset_rally()
	for p in game.players:
		p.set_process(false)
		p.render_at_draw=true
		p.indicator.hide()
	game.camera.position=Vector3(0,7.6,17.4)
	game.camera.look_at(Vector3(0,1.30,1.2))
	game.camera.fov=42
	Engine.max_fps=0
	for i in 12: await process_frame
	# A hidden or occluded Windows swapchain may suspend automatic
	# post_draw signals. Offscreen capture can explicitly render the
	# viewport instead, without changing simulation or skeleton sampling.
	RenderingServer.viewport_set_update_mode(root.get_viewport_rid(), RenderingServer.VIEWPORT_UPDATE_ALWAYS)
	RenderingServer.render_loop_enabled=false

	var view=root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view,true)
	game.self_test=false
	game.demo=false
	for cycle in 13:
		var wide=cycle%2==0
		var p=game.players[10]
		game.reset_rally()
		game.rng.seed=1804+cycle%4
		game.possession=1
		game.receiver=10
		game.set_phase("CPU_RECEIVE")
		game.incoming_kind="shank" if wide else "block"
		game.incoming_power=.6
		game.cpu_defense.reset()
		game.input_quality=.85
		game.last_touch=1
		game.touches=[0,0]
		p.position=Vector3(1.95 if wide else -1.65,0,-6.8 if wide else -4.5)
		p.rotation.y=0.
		p.velocity=Vector3.ZERO
		p.acceleration=Vector3.ZERO
		p.play("ready",1.,true)
		p.blend_left=0.
		p.select_variant("receive","receive_step" if wide else "receive_low")
		p.ready_stance=true
		p.post_point=false
		p.block_ready_stance=false
		p.reach_weight=0.
		p.reach_action=""
		p.reset_physics_interpolation()
		game.ball_pos=Vector3(0.,2.2,-2.)
		game.ball.position=game.ball_pos
		game.ball.show()
		game.launch(p.contact_world("receive")+Vector3(3.35 if wide else -2.2,0,0),.9 if wide else .65)
		game.scramble_ready[10]=game.clock_time
		for i in 145:
			await draw_frame(view,cycle,i)
	# End with free rallies. Their phase durations may change across builds.
	game.demo=true
	game.server=0
	game.rng.seed=trial_seed
	game.reset_rally()
	for i in 1800:
		await draw_frame(view,13,i)
	file=FileAccess.open(OUTPUT+label+".csv",FileAccess.WRITE)
	file.store_line("cycle,frame,phase,moving,physics_ms,pose_ms,total_ms,render_cpu_ms,gpu_ms,receiver_x,incoming,ball_x")
	for row in records:file.store_csv_line(PackedStringArray(row))
	file.close()
	print("BENCH ",root.size," ",RenderingServer.get_video_adapter_name()," ",records.size())
	game.free()
	quit()

func draw_frame(view:RID,cycle:int,i:int):
	var start=Time.get_ticks_usec()
	game._physics_process(1./120.)
	game._physics_process(1./120.)
	game.render_smoother.draw(game,0.)
	var physics=Time.get_ticks_usec()
	for a in game.players:a._process(1./60.)
	var anim=Time.get_ticks_usec()
	await process_frame
	RenderingServer.force_draw(false,1./60.)
	RenderingServer.force_sync()
	var end=Time.get_ticks_usec()
	var active=0
	for a in game.players:
		if a.velocity.length()>.45:active+=1
	records.append([cycle,i,game.phase,active,(physics-start)*.001,(anim-physics)*.001,(end-start)*.001,RenderingServer.viewport_get_measured_render_time_cpu(view),RenderingServer.viewport_get_measured_render_time_gpu(view),game.players[10].position.x,game.incoming_kind,game.ball_pos.x])
