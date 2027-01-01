extends Node3D

const PSA = preload("res://src/psa.gd")
const Avatar = preload("res://src/avatar.gd")
const Arena = preload("res://src/arena.gd")
const MatchAudio = preload("res://src/match_audio.gd")
const Timing = preload("res://src/timing.gd")
const HUD = preload("res://src/hud.gd")
const PSK = preload("res://src/psk.gd")
const Tactics = preload("res://src/tactics.gd")
const BallFlight = preload("res://src/ball_flight.gd")
const BallContact = preload("res://src/ball_contact.gd")
const Reference = preload("res://src/reference_style.gd")
const RallyAI = preload("res://src/rally_ai.gd")
const CourtShape = preload("res://src/court_shape.gd")
const MiddleDecoy = preload("res://src/middle_decoy.gd")
const Scramble=preload("res://src/scramble_motion.gd")
const RallyMoves = preload("res://src/rally_performances.gd")
var service_counts := {"power":0,"float":0}
const MatchMotion = preload("res://src/match_motion.gd")
const AnimationVariety = preload("res://src/animation_variety.gd")
var rotation_context=preload("res://src/rotation_context.gd").new()
var online_session
var legend_match
var input_team:=0
var render_smoother=preload("res://src/render_smoother84.gd").new()
var home_club_id := ""
var home_team := 0

func set_home_club(club: String, side: int = 0) -> void:
	if not preload("res://src/arena_branding.gd").apply(arena_visuals, club): return
	home_club_id = club
	home_team = clampi(side, 0, 1)

func network_match() -> bool:
	return online_session!=null and online_session.playing

func cpu_team(team: int) -> bool:
	if legend_controls_enabled(): return legend_match.cpu_team(team)
	return team==1 and not network_match()

func legend_controls_enabled() -> bool:
	return legend_match!=null and legend_match.enabled()

func legend_controls(index: int) -> bool:
	return legend_controls_enabled() and legend_match.owns(index)

func human_team(team: int) -> bool:
	return not cpu_team(team)

func local_team() -> int:
	return online_session.local_side if network_match() else 0

func display_selected() -> int:
	if legend_match!=null and legend_match.active: return legend_match.controlled_index
	if not network_match(): return selected
	var side:=local_team()
	if phase=="SERVE" and server==side: return server_index(side)
	if possession==side:
		if phase in ["RECEIVE","CPU_RECEIVE"]: return receiver
		if phase in ["SET","CPU_SET"]: return setter
		if phase in ["ATTACK","CPU_ATTACK"]: return hitter
	for i in range(side*6,side*6+6):
		if Tactics.front(i,rotations[side]) and Tactics.ROLES[i%6].begins_with("MB"): return i
	return side*6

func wall_team() -> int:
	return 1-possession if network_match() else 0

func ui_wall() -> bool:
	return human_wall() and (not network_match() or local_team()==wall_team())

func display_phase() -> String:
	if not network_match() or phase in ["SERVE","POINT","LOOSE"]: return phase
	return phase.trim_prefix("CPU_") if possession==local_team() else "CPU_"+phase.trim_prefix("CPU_")

func request_pause(value: bool) -> void:
	if network_match(): online_session.pause_request(value)
	else: paused=value

func wall_strength(action: String) -> float:
	return online_session.wall_strength(action) if network_match() else Input.get_action_strength(action)
var rally_lanes=preload("res://src/rally_lanes.gd").new()
var contact_navigation=preload("res://src/contact_navigation.gd").new()
var next_second_touch_read:=0.0
var attack_buffer_start:=-1.0
var attack_buffer_power:=-1.0
const PlayerStats=preload("res://src/player_stats_gameplay.gd")
var use_player_stats:=false
var stats_set_grade:=2
var stats_release_flight:=0.0
var stats_release_clock:=-1.0
var winner_team:=-1
var attack_tip:=false
var incoming_short_tip96:=false
var short_tip_next96:=0.0
var overpass_attack_team:=-1
var receive_offset:=0.0
var rebound_support := -1
var first_defense_press := -INF
var defense_retimed := false
var replay
var substitution_scene
var contact_serial:=0
var last_impact:Dictionary={}
var timing_results: Array=[{},{}]
const TimingResult=preload("res://src/timing_result.gd")
var receive_feedback:=""
var receive_feedback_left:=0.0
var dynamic_net
var arena_visuals: Node3D
var arena_contacts
var serve_fault_sequence:=0
var planned_visual_key:=""
const G := 9.81
var clips: Dictionary = {}
var models: Dictionary = {}
var players: Array = []
var ball: MeshInstance3D
var shadow: MeshInstance3D
var marker: MeshInstance3D
var camera: Camera3D
var hud: Control
var timing = Timing.new()
var rng := RandomNumberGenerator.new()
var phase := "SERVE"
var phase_time := 0.0
var clock_time := 0.0
var server := 0
var possession := 0
var scores := [0, 0]
var team_names := ["AURORA","EMBER"]
var match_best_of:=5
var match_points:=25
var match_finished:=false
var sets := [0, 0]
var rotations := [0, 0]
var touches := [0, 0]
var selected := 3
var receiver := 0
var hitter := 0
var setter := 1
var destination := 0
var committed_destination := 0
var ball_pos := Vector3.ZERO
var ball_vel := Vector3.ZERO
var flight_target := Vector3.ZERO
var flight_left := 0.0
var airborne := false
var last_touch := 0
var charge := 0.0
var charging := false
var charge_start := 0.0
var armed := false
var input_quality := 0.0
var pass_quality := 0.8
var set_quality := 1.0
var fast_set := false
var serve_type := 0
var aim := Vector2(0, -1)
var set_dir := 0
var block_count := 1
var block_time := -100.0
var block_quality := 0.0
var block_checked := false
var block_hand := 0.0
var feedback := "BENVENUTO IN CAMPO"
var feedback_left := 4.0
var point_reason := ""
var started := false
var paused := false
var demo := false
var debug_visible := false
var difficulty := 1
var camera_mode := 0
var gallery := false
var gallery_index := 0
var self_test := false
var test_points := 0
var test_contacts := 0
var test_rallies := 0
var max_rally := 0
var status := ""
var synth: AudioStreamPlayer
var match_audio: Node
var toss_active := false
var serve_pending := false
var serve_power := 0.0
var toss_origin := Vector3.ZERO
var toss_velocity := Vector3.ZERO
var toss_elapsed := 0.0
const TOSS_TIME := 1.12
var serve_motion_active := false
var serve_motion_player := -1
var serve_motion_action := "power"
var serve_motion_origin := Vector3.ZERO
var serve_motion_time := 0.0
var serve_motion_start_time := 0.0
var serve_toss_duration := TOSS_TIME
var serve_motion_yaw := 0.0
var serve_move:=Vector2.ZERO
var serve_target106=preload("res://src/serve_target106.gd").new()
var serve_aim106:=Vector3(0,.105,-4.5)
var serve_locked106:=false
var charge_attack108:=0.0
var charge_serve108:=0.0
var serve_adjusting:=false
var serve_adjust_target:=Vector3.ZERO
var serve_windup_left := 0.0
var dive_motions: Dictionary = {}
var contact_log: Array[Dictionary] = []
var max_contact_gap := 0.0
var camera_focus := Vector3(0, 1.25, -0.7)
var travel := PackedFloat32Array([0,0,0,0,0,0,0,0,0,0,0,0])
var charge_button := "action"
var setter_dump := false
var setter_second96:=0
var setter_spike := false
var setter_disguise := false
var late_receive := false
var recovery_action := "receive"
var receive_deadline := 0.0
var block_helper_x := 0.0
var manual_walls=[preload("res://src/manual_wall.gd").new(),preload("res://src/manual_wall.gd").new()]
var manual_wall:
	get: return manual_walls[wall_team()]
var last_power := 0.0
var last_precision := 1.0
var last_serve_fault := ""
var block_rosters: Dictionary = {}
var terminal_cpu_block:=false
var short_spin103=null
var dead_ball_bounces := 0
var point_formation: Array[Vector3] = []
var block_orders: Dictionary = {}
var block_anchor := 0.0
var minimum_player_gap := INF
var minimum_block_gap := INF
var collision_stops := 0
var passing_sides: Dictionary = {}
var blocking_team := -1
var attack_serial := 0
var block_commanded := false
var block_jumps: Dictionary = {}
var block_jump_log: Array[Dictionary] = []
var planned_direction := 0
var middle_wide := true
var planned_fast := false
var planned_hitter := -1
var set_origin := Vector3.ZERO
var court_shape = CourtShape.new()
var attack_run = preload("res://src/attack_run.gd").new()
var pause_menu
var report100
var middle_read100=preload("res://src/middle_read100.gd").new()
var match_management
var match_condition: Array=[0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0]
var form99: Dictionary={}
var preferences
var tutorial
var middle_decoy=MiddleDecoy.new()
var first_set_cooldown102: Array=[0,0]
var first_set_contact102: Array=["",""]
var movement_snapshot: Array[Dictionary]=[]
var traffic_blockers: Array = []
var defensive_lanes=preload("res://src/defensive_lanes.gd").new()
var cpu_defense=preload("res://src/cpu_defense.gd").new()
var defensive_coverage=preload("res://src/defensive_coverage.gd").new()
var traffic_footprints: Array = []
var play_log: Array[Dictionary] = []
var flight_spin := Vector3.ZERO
var flight_gravity := G
var incoming_kind := "serve"
var incoming_power := 0.75
var incoming_out := false
var out_of_system := 1
var setter_action := "set"
var hitter_action := "attack"
var rally_serial := 0
var shot_serial := 0
var last_shots: Array = [-1,-1]
var rally_events: Array[Dictionary] = []
var scramble_ready := PackedFloat64Array([0,0,0,0,0,0,0,0,0,0,0,0])
var net_contacts := 0
var last_ai_direction := -1
var support_travel := PackedFloat32Array([0,0,0,0,0,0,0,0,0,0,0,0])

func _ready() -> void:
	var startup := get_tree().get_first_node_in_group("startup_progress")
	DisplayServer.window_set_title("Spike Forever")
	if DisplayServer.get_name() != "headless":
		var icon := Image.load_from_file("res://assets/ui/volleyball-icon.png")
		if icon != null and not icon.is_empty(): DisplayServer.set_icon(icon)
	preferences=preload("res://src/app_settings.gd").new(); preferences.game=self; add_child(preferences)
	var arguments:=OS.get_cmdline_user_args()
	if "--self-test" in arguments or "--fallback-test" in arguments or "--rally-test" in arguments:
		rng.seed=194260
	else:
		rng.randomize()
	setup_inputs()
	var audio_controls=preload("res://src/global_audio.gd").new()
	audio_controls.game=self
	add_child(audio_controls)
	if startup != null:
		startup.update_progress(22, "Loading animations" if preferences.data.language == "en" else "Caricamento delle animazioni")
		await get_tree().process_frame
		await get_tree().process_frame
	var loaded_clips := 0
	for name in preload("res://src/psa_animation_library.gd").CLIPS:
		if "--fallback-test" in OS.get_cmdline_user_args(): continue
		var clip = PSA.new()
		if clip.load_file("res://assets/active/" + name + ".psa"):
			clip.load_hierarchy("res://assets/active/skeleton.psk")
			clip.detect_contact(name)
			clips[name] = clip
			print("ANIMATION ", name, ": ", clip.frames, " frames / ", clip.names.size(), " bones / ", clip.duration, "s / contact ", clip.contact_offset)
		loaded_clips += 1
		if startup != null and loaded_clips % 4 == 0:
			await get_tree().process_frame
	if not clips.is_empty():
		for i in 7:
			var name:="attack_tip_"+str(i)
			var tip=PSA.new()
			if tip.load_file("res://assets/active/"+name+".psa"):
				tip.load_hierarchy("res://assets/active/skeleton.psk"); tip.detect_contact("attack"); clips[name]=tip
		if not clips.has("idle"): clips["idle"] = clips.values()[0]
		for name in ["run", "receive", "set", "fast_set", "attack", "block", "float", "power", "serve_idle"]:
			if not clips.has(name): clips[name] = clips.idle
		preload("res://src/motion_prototypes.gd").register(clips)
	if startup != null:
		startup.update_progress(52, "Loading players" if preferences.data.language == "en" else "Caricamento dei giocatori")
		await get_tree().process_frame
		await get_tree().process_frame
	var body = PSK.new()
	if not "--fallback-test" in OS.get_cmdline_user_args() and body.load_file("res://assets/active/body.psk"):
		models["body"] = body
		for name in ["cloth", "head", "hair", "eyes", "shoes"]:
			var model = PSK.new()
			if model.load_file("res://assets/active/" + name + ".psk", body.names): models[name] = model
	if startup != null:
		startup.update_progress(61, "Preparing the court" if preferences.data.language == "en" else "Preparazione del campo")
		await get_tree().process_frame
		await get_tree().process_frame
	build_arena()
	for team in 2:
		for i in 6:
			var player = Avatar.new()
			add_child(player)
			player.setup(clips, team, i + 1, models)
			player.rotation.y = PI if team == 0 else 0.0
			players.append(player)
	match_management=preload("res://src/match_management.gd").new(); match_management.game=self; add_child(match_management)
	arena_visuals.get_node("TeamBenches").build()
	hud = Control.new()
	hud.set_script(HUD)
	hud.game = self
	var canvas := CanvasLayer.new()
	add_child(canvas)
	canvas.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_menu=preload("res://src/pause_menu.gd").new()
	pause_menu.game=self
	add_child(pause_menu)
	report100=preload("res://src/match_report100.gd").new();report100.game=self;add_child(report100)
	var rotation_overlay=preload("res://src/rotation_overlay.gd").new()
	rotation_overlay.game=self
	canvas.add_child(rotation_overlay)
	rotation_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	synth = AudioStreamPlayer.new()
	add_child(synth)
	match_audio = MatchAudio.new()
	match_audio.enabled = not ("--self-test" in OS.get_cmdline_user_args() or "--fallback-test" in OS.get_cmdline_user_args())
	add_child(match_audio)
	reset_rally()
	if "--controls-test" in OS.get_cmdline_user_args():
		self_test = true
		test_charge_and_context_controls()
		test_manual_reception()
		get_tree().quit()
		return
	self_test = "--self-test" in OS.get_cmdline_user_args() or "--fallback-test" in OS.get_cmdline_user_args() or "--rally-test" in OS.get_cmdline_user_args()
	online_session=preload("res://src/online_session.gd").new(); online_session.name="OnlineSession"; online_session.game=self; online_session.process_priority=-20; add_child(online_session)
	tutorial=preload("res://src/tutorial_mode.gd").new(); tutorial.game=self; add_child(tutorial)
	replay=preload("res://src/match_replay.gd").new(); replay.name="MatchReplay"; replay.game=self; add_child(replay)
	substitution_scene=preload("res://src/substitution_scene.gd").new(); substitution_scene.name="SubstitutionScene"; substitution_scene.game=self; add_child(substitution_scene)
	legend_match=preload("res://src/legend_match.gd").new(); legend_match.name="LegendMatch"; legend_match.game=self; add_child(legend_match)
	if startup != null:
		startup.update_progress(95, "Opening the menu" if preferences.data.language == "en" else "Apertura del menu")
		await get_tree().process_frame
		await get_tree().process_frame
	if not self_test:
		var start_menu=preload("res://src/start_menu.gd").new()
		start_menu.game=self
		add_child(start_menu)
	if startup != null:
		process_mode = Node.PROCESS_MODE_INHERIT
		var ready_path := OS.get_environment("SPIKE_STARTUP_READY")
		DisplayServer.window_set_title("Spike Forever")
		startup.update_progress(100, "Ready" if preferences.data.language == "en" else "Pronto")
		startup.queue_free()
		if not ready_path.is_empty():
			await get_tree().process_frame
			var ready_file := FileAccess.open(ready_path, FileAccess.WRITE)
			if ready_file != null:
				ready_file.close()
				# The launcher removes its marker after its animation window closes.
				var deadline := Time.get_ticks_msec() + 1800
				while FileAccess.file_exists(ready_path) and Time.get_ticks_msec() < deadline:
					await get_tree().process_frame
			if not preferences.dry_run:
				get_window().mode = Window.MODE_WINDOWED
				if not preferences.apply_display(preferences.data):
					get_window().mode = Window.MODE_FULLSCREEN
				DisplayServer.window_set_title("Spike Forever")
				Engine.max_fps = preferences.data.fps
				get_window().grab_focus()
	if self_test:
		if "--self-test" in OS.get_cmdline_user_args(): run_tests()
		elif "--fallback-test" in OS.get_cmdline_user_args():
			assert(clips.is_empty() and models.is_empty() and players.size() == 12)
			print("FALLBACK TEST: no source animations or meshes; procedural athletes active")
		started = true
		demo = true
		var target_points := 64 if "--reference-stress" in OS.get_cmdline_user_args() else 16
		for i in 240000:
			step(1.0 / 120.0)
			if test_points >= target_points or clock_time > 1999: break
		print("SIMULATION points=", test_points, " contacts=", test_contacts, " longest_rally=", max_rally, " clock=", clock_time, " max_hand_gap=", max_contact_gap)
		print("PLAYER TRAVEL METRES ", travel)
		var jump_keys: Dictionary = {}
		for event in block_jump_log:
			var key := str(event.rally) + ":" + str(event.attack_id) + ":" + str(event.player)
			assert(not jump_keys.has(key), "One block takeoff per athlete per attack")
			jump_keys[key] = true
		var report := {"points":test_points, "contacts":test_contacts, "longest_rally":max_rally, "maximum_hand_ball_gap_m":max_contact_gap, "minimum_player_spacing_m":minimum_player_gap, "minimum_block_spacing_m":minimum_block_gap, "collision_avoidances":collision_stops, "travel_metres":Array(travel), "support_travel_metres":Array(support_travel), "contact_events":contact_log, "planned_attacks":play_log, "block_jump_events":block_jump_log, "duplicate_block_jumps":0, "net_contacts":net_contacts, "rally_events":rally_events, "reference_sha256":Reference.data.assembly_sha256}
		var report_path := "res://docs/fallback-contact-report.json" if "--fallback-test" in OS.get_cmdline_user_args() else "res://docs/revision-contact-report.json"
		if "--reference-stress" in OS.get_cmdline_user_args(): report_path = "res://docs/reference-stress-report.json"
		var report_file := FileAccess.open(report_path, FileAccess.WRITE)
		if report_file: report_file.store_string(JSON.stringify(report, "  "))
		assert(max_contact_gap <= 0.18)
		for distance in travel: assert(distance > 1.0, "Every athlete must participate in coverage")
		get_tree().quit(0 if test_points >= target_points and test_contacts > 35 and max_rally >= 6 else 1)
	if "--preview" in OS.get_cmdline_user_args() or "--demo-capture" in OS.get_cmdline_user_args():
		started = true
		demo = true

func setup_inputs() -> void:
	var bindings := {"action": [KEY_SPACE, JOY_BUTTON_A], "alternate": [KEY_Q, JOY_BUTTON_X], "dump": [KEY_E, JOY_BUTTON_B], "second":[KEY_T,JOY_BUTTON_Y], "start": [KEY_ENTER, JOY_BUTTON_START]}
	var config := ConfigFile.new()
	config.load("res://controls.cfg")
	for action in bindings:
		InputMap.add_action(action)
		var key := InputEventKey.new()
		key.physical_keycode = int(config.get_value(action, "key", bindings[action][0]))
		InputMap.action_add_event(action, key)
		var joy := InputEventJoypadButton.new()
		joy.device = -1
		joy.button_index = int(config.get_value(action, "button", bindings[action][1]))
		InputMap.action_add_event(action, joy)
	for pair in [["left", KEY_A], ["right", KEY_D], ["up", KEY_W], ["down", KEY_S]]:
		InputMap.add_action(pair[0])
		var event := InputEventKey.new()
		event.physical_keycode = pair[1]
		InputMap.action_add_event(pair[0], event)
		var axis:=InputEventJoypadMotion.new()
		axis.device=-1
		axis.axis=JOY_AXIS_LEFT_X if pair[0] in ["left","right"] else JOY_AXIS_LEFT_Y
		axis.axis_value=-1.0 if pair[0] in ["left","up"] else 1.0
		InputMap.action_set_deadzone(pair[0],0.22)
		if not InputMap.action_has_event(pair[0],axis): InputMap.action_add_event(pair[0],axis)
	for binding in [["block_left",KEY_Z,JOY_AXIS_TRIGGER_LEFT],["block_right",KEY_B,JOY_AXIS_TRIGGER_RIGHT]]:
		InputMap.add_action(binding[0],0.20)
		var key:=InputEventKey.new()
		key.physical_keycode=binding[1]
		InputMap.action_add_event(binding[0],key)
		var trigger:=InputEventJoypadMotion.new()
		trigger.device=-1
		trigger.axis=binding[2]
		trigger.axis_value=1.0
		InputMap.action_add_event(binding[0],trigger)

func build_arena() -> void:
	var arena = Arena.new()
	arena_visuals=arena
	add_child(arena)
	dynamic_net=arena.dynamic_net
	ball = arena.ball
	shadow = arena.shadow
	marker = arena.marker
	camera = arena.camera
	set_camera()
	arena_contacts=preload("res://src/arena_ball82.gd").new();arena_contacts.game=self;add_child(arena_contacts)

func set_camera() -> void:
	if network_match():
		camera_mode=3 if camera_mode==3 else 0; camera.projection=Camera3D.PROJECTION_PERSPECTIVE; camera.fov=preload("res://src/view_controls.gd").field_of_view(camera_mode,phase)
		camera.position=preload("res://src/view_controls.gd").framed_origin(camera_mode,phase);camera.position.z*=1 if local_team()==0 else -1; camera_focus=Vector3(0,.7,0); camera.look_at(camera_focus); return
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = preload("res://src/view_controls.gd").field_of_view(camera_mode,phase)
	camera.position = preload("res://src/view_controls.gd").framed_origin(camera_mode,phase)
	camera_focus = Vector3(0,0.7,0) if camera_mode==2 else Vector3(0, 0.7, -0.5)
	camera.look_at(camera_focus)

func update_camera(dt: float) -> void:
	# Follow the sphere actually drawn on screen, on the same presentation clock.
	var shown_ball: Vector3=ball.position
	camera.fov=lerpf(camera.fov,preload("res://src/view_controls.gd").field_of_view(camera_mode,phase),1-exp(-4*dt))
	if network_match():
		var side:=1.0 if local_team()==0 else -1.0
		var eye: Vector3=preload("res://src/view_controls.gd").framed_origin(camera_mode,phase);eye.z*=side
		var focus:=Vector3(clampf(shown_ball.x*.09,-.4,.4),.7+maxf(0,shown_ball.y-3.2)*.04,0)
		camera.position=camera.position.lerp(eye,1-exp(-3*dt)); camera_focus=camera_focus.lerp(focus,1-exp(-2.5*dt)); camera.look_at(camera_focus); return
	var origin := preload("res://src/view_controls.gd").framed_origin(camera_mode,phase)
	if camera_mode==2:
		var tv_focus:=Vector3(0,0.7+maxf(0,shown_ball.y-3.2)*0.04,clampf(shown_ball.z*0.06,-0.45,0.45))
		if phase=="SERVE": tv_focus.z=clampf(shown_ball.z*0.15,-1.2,1.2)
		camera_focus=camera_focus.lerp(tv_focus,1.0-exp(-2.5*dt))
		camera.position=camera.position.lerp(origin,1.0-exp(-1.6*dt))
		camera.look_at(camera_focus)
		return
	var focus := Vector3(clampf(shown_ball.x * 0.11, -0.5, 0.5), 0.7 + maxf(0, shown_ball.y - 3.2) * 0.04, -0.5)
	if phase == "SERVE" and server == 0:
		origin = Vector3(0, 9.5 if camera_mode==3 else 11.2, 25.0 + maxf(0, players[server_index(0)].position.z - 10.0) * 0.8)
		focus.z = 0.6
	camera_focus = camera_focus.lerp(focus, 1.0 - exp(-2.5 * dt))
	camera.position = camera.position.lerp(origin + Vector3(clampf(shown_ball.x * 0.08, -0.35, 0.35), 0, 0), 1.0 - exp(-1.6 * dt))
	camera.look_at(camera_focus)

func _unhandled_input(event: InputEvent) -> void:
	if report100!=null and report100.opened:return
	if substitution_scene!=null and substitution_scene.handle_input(event): get_viewport().set_input_as_handled(); return
	if replay!=null and replay.handle_input(event): get_viewport().set_input_as_handled(); return
	if network_match():
		online_session.capture_input(event)
		return
	if legend_match!=null and legend_match.active:
		# This mode owns movement and strokes. Legacy demo/reset/tactical inputs
		# cannot take over its single-player controller.
		if event.is_action_pressed("start") or (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_ESCAPE):
			if started and not match_finished:request_pause(not paused)
			get_viewport().set_input_as_handled();return
		if (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_V) or (event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_LEFT_SHOULDER):
			camera_mode=preload("res://src/view_controls.gd").next_camera(camera_mode);set_camera()
			get_viewport().set_input_as_handled();return
		if legend_match.handle_input(event):get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE:
				if started and not match_finished: paused = not paused
			KEY_F1: debug_visible = not debug_visible
			KEY_F2: demo = not demo
			KEY_F6:
				Avatar.native_animation_enabled = not Avatar.native_animation_enabled
				notice("ANIMAZIONI: " + ("ANIMATIONTREE" if Avatar.native_animation_enabled else "PSA ORIGINALE"), 2.5)
			KEY_F7:
				var prototypes = preload("res://src/motion_prototypes.gd")
				prototypes.enabled = not prototypes.enabled
				notice("NUOVI GESTI: " + ("ATTIVI" if prototypes.enabled else "ORIGINALI") + " ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â· DALLA PROSSIMA AZIONE", 2.5)
			KEY_F3:
				gallery = not gallery
				started = true
				gallery_index = 0
				if gallery: show_clip()
				else: reset_rally()
			KEY_F5: difficulty = (difficulty + 1) % 3
			KEY_C:
				camera_mode = preload("res://src/view_controls.gd").next_camera(camera_mode)
				set_camera()
			KEY_R:
				match_finished=false; paused=false
				scores = [0, 0]
				sets = [0, 0]
				rotations = [0, 0]
				reset_rally()
			KEY_RIGHT:
				if gallery:
					gallery_index = (gallery_index + 1) % clips.size()
					show_clip()
			KEY_LEFT:
				if gallery:
					gallery_index = posmod(gallery_index - 1, clips.size())
					show_clip()
	if match_finished: return
	if event.is_action_pressed("start"):
		if not started:
			return
		else:
			paused = not paused
	if event is InputEventJoypadButton and event.button_index==JOY_BUTTON_LEFT_SHOULDER and event.pressed and started:
		camera_mode=preload("res://src/view_controls.gd").next_camera(camera_mode)
		set_camera()
	if not started or paused or gallery:
		return
	if event.is_action_pressed("action") or event.is_action_pressed("alternate") or event.is_action_pressed("dump") or event.is_action_pressed("second"):
		read_controls(0) # Sample triggers without integrating movement twice.
	if event.is_action_pressed("action"):
		press_action()
	if event.is_action_pressed("alternate"):
		press_action("alternate")
	if event.is_action_pressed("dump"):
		press_action("dump")
	if event.is_action_pressed("second"):press_action("second")
	if phase=="SET" and attack_buffer_start>=0 and event.is_action_released("action"):
		attack_buffer_power=maxf(0,(clock_time-attack_buffer_start)/Timing.ATTACK_CHARGE_SECONDS)
	if event.is_action_released(charge_button):
		release_action()

func show_clip() -> void:
	if clips.is_empty():
		gallery = false
		notice("ANIMAZIONI ASSENTI ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â· GIOCATORI PROVVISORI")
		return
	var name: String = clips.keys()[gallery_index]
	for p in players:
		p.play(name, 1.0, true)

func pad() -> int:
	var ids := Input.get_connected_joypads()
	return ids[0] if not ids.is_empty() else -1

func stick(_right: bool = false) -> Vector2:
	# Left stick: tactical aim during play/charge, server movement before charge.
	var result := Input.get_vector("left", "right", "up", "down")
	var id := pad()
	if id >= 0:
		var axes := Vector2(Input.get_joy_axis(id, JOY_AXIS_LEFT_X), Input.get_joy_axis(id, JOY_AXIS_LEFT_Y))
		if axes.length() >= 0.22: result = axes
	var arrows := Vector2(float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT)), float(Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_UP)))
	if arrows != Vector2.ZERO: result = arrows
	return result.limit_length()

func read_controls(dt: float = 1.0/120.0) -> void:
	if not network_match():serve_target106.input_tick(self,dt)
	if legend_controls_enabled(): legend_match.apply_controls(dt); return
	if network_match():
		online_session.apply_controls(dt)
		return
	var direction := preload("res://src/view_controls.gd").court_direction(stick(),camera_mode)
	apply_direction(direction,dt)

func apply_direction(direction: Vector2,dt: float) -> void:
	if network_match() and input_team!= (server if phase=="SERVE" else possession):
		if human_wall() and input_team==wall_team():
			manual_wall.read(self,direction,dt)
			if clock_time-block_time<.65: block_hand=direction.x*(1 if input_team==0 else -1)
		return
	serve_move=direction if phase=="SERVE" and server==0 and not demo and not charging and not toss_active and not serve_adjusting else Vector2.ZERO
	if network_match() and phase=="SERVE" and not charging and not toss_active and not serve_adjusting: serve_move=direction*(1 if server==0 else -1)
	if phase=="SERVE" and not charging and not demo: return
	if phase=="SERVE" and serve_target106.enabled():return
	if human_wall() and not network_match(): manual_wall.read(self,direction,dt)
	if direction.length() > 0.3:
		var angle := roundf(direction.angle() / (PI / 4)) * PI / 4
		aim = direction.limit_length() if phase=="SERVE" else Vector2.from_angle(angle)
		if network_match() and input_team==1: aim.x=-aim.x
		if absf(direction.x) > absf(direction.y):
			set_dir = 0 if direction.x < 0 else 2
		else:
			set_dir = 1 if direction.y < 0 else 3
		if not network_match() and clock_time - block_time < 0.65: block_hand = direction.x
	preload("res://src/stroke_selection96.gd").update(self)
	if phase in ["SET","CPU_SET"] and (phase=="SET" or network_match()) and not armed and not demo:
		plan_attack(set_dir, fast_set)

func can_retime_defense() -> bool:
	return incoming_kind!="serve" and not defense_retimed and is_finite(first_defense_press) \
		and receive_offset>=.115 and clock_time-first_defense_press>=.095 and clock_time<receive_deadline

func press_action(button: String = "action") -> void:
	if replay!=null and replay.active: return
	if input_team!=(server if phase=="SERVE" else possession):
		if human_wall() and input_team==wall_team() and button=="action": jump_manual_wall()
		return
	var action_phase:=phase.trim_prefix("CPU_") if network_match() else phase
	if action_phase=="RECEIVE" and incoming_kind=="overpass" and button=="dump":
		if airborne and not armed and not late_receive and human_team(possession):
			if not prepare_overpass_attack(): notice("ATTACCO DIRETTO FUORI PORTATA",.7)
		return
	if button=="second":
		if action_phase=="SET" and not preload("res://src/setter_second96.gd").request(self):notice("SECONDA NON DISPONIBILE",.7)
		return
	if action_phase=="ATTACK" and hitter_action=="attack" and button=="alternate" and not armed:
		if charging: return
		attack_tip=true; charging=true; charge_button="alternate"; charge_start=clock_time; charge=0; input_quality=1.0
		if preload("res://src/shot_variation.gd").tip_variant(aim,shot_serial) in ["attack_wrist94","attack_shorttip96"]:
			# Keep the exact approach, jump and contact target already scheduled.
			# The native hand layer changes the gesture without rescheduling flight.
			players[hitter].wrist_tip_variant=preload("res://src/shot_variation.gd").tip_variant(aim,shot_serial)
			notice("PALLONETTO ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â· COLPO DI POLSO",.9)
			return
		if destination==1 and middle_decoy.real_started and middle_decoy.index==hitter:
			# The first tempo is already airborne. A wrist tip must not wait
			# for a lower contact beyond the net or restart the source jump.
			players[hitter].wrist_tip_variant=preload("res://src/shot_variation.gd").tip_variant(aim,shot_serial)
			notice("PALLONETTO ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â· COLPO DI POLSO",0.9)
			return
		players[hitter].select_variant("attack",preload("res://src/shot_variation.gd").tip_variant(aim,shot_serial))
		hitter_action="attack"
		var intercept:=BallFlight.intercept(ball_pos,ball_vel,flight_spin,players[hitter].contact_local("attack").y,flight_gravity)
		if not intercept.is_empty(): flight_target=intercept.point; flight_left=maxf(0.001,intercept.seconds)
		notice("PALLONETTO ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â· COLPO DI POLSO",0.9)
		return
	if action_phase=="SET" and armed and button=="action":
		attack_buffer_start=clock_time; attack_buffer_power=-1.0
		return
	if action_phase == "SERVE" and human_team(server) and not charging and not toss_active and not serve_adjusting and button != "dump":
		serve_locked106=serve_target106.enabled()
		serve_type = 0 if button == "alternate" else 1
		charge_button = button
		charging = true
		charge_start = clock_time
		players[server_index(server)].play("serve_idle", 1.0, true)
	elif action_phase == "ATTACK" and not armed and not charging and button == "action":
		charge_button = button
		charging = true
		charge_start = clock_time
	elif action_phase == "RECEIVE" and button == "action":
		var remaining := receive_deadline - clock_time
		# Only a real early manual dig may be replaced, once, before impact.
		# Ignore duplicate network edges and do not restart an ongoing dive.
		if armed and not can_retime_defense():
			return
		var judged_remaining: float=online_session.receive_remaining89(remaining) if network_match() else remaining
		if remaining < -Timing.LATE_RECEIVE_SECONDS: return
		if armed:
			defense_retimed=true
		else:
			first_defense_press=clock_time
		receive_offset=judged_remaining
		input_quality = minf(lerpf(1.0,Reference.receive_quality(ball_pos.distance_to(players[receiver].contact_world("receive")), difficulty_scale()),0.825),timing.quality(judged_remaining,difficulty_scale())) if judged_remaining >= 0 else timing.quality(judged_remaining, difficulty_scale())
		if remaining < 0:
			if not queue_recovery(false):return
		armed = true
		receive_feedback=preload("res://src/shot_variation.gd").reception_label(judged_remaining)+" ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â· %d%%"%roundi(input_quality*100)
		receive_feedback_left=2.4
		var result_kind:="RICEZIONE" if incoming_kind=="serve" else "DIFESA"
		if defense_retimed:
			result_kind="X CORRETTO"
		elif incoming_kind in ["block","tip","net","shank"]:
			result_kind="X REGISTRATO"
		TimingResult.put(self,possession,result_kind,input_quality,preload("res://src/shot_variation.gd").reception_label(judged_remaining))
		notice(receive_feedback,1.4)
	elif action_phase == "SET" and not armed:
		if button in ["action","alternate"] and preload("res://src/setter_disguise81.gd").held(self):
			if preload("res://src/setter_disguise81.gd").request(self,button=="alternate"):return
		setter_dump = button == "dump" and preload("res://src/setter_dump.gd").can_request(self)
		if button=="dump" and not setter_dump and preload("res://src/setter_spike79.gd").request(self):
			return
		if setter_dump: players[setter].select_variant("dump","dump_push54")
		plan_attack(set_dir, button == "alternate")
		if not setter_dump and not setter_spike:
			if button=="action":preload("res://src/first_set102.gd").choose(self)
		setter_action = "dump" if setter_dump else ("receive" if out_of_system < 0 else ("fast_set" if fast_set else "set"))
		# Normal and quick are choices of delivery, not a new interception
		# deadline. Only a genuinely different contact (dump/bump) changes height.
		var height: float=players[setter].contact_local(setter_action).y
		var contact := BallFlight.intercept(ball_pos, ball_vel, flight_spin, height, flight_gravity)
		if not contact.is_empty():
			flight_target = contact.point
			flight_left = maxf(0.001, contact.seconds)
		armed = true
		input_quality = pass_quality
		notice("COLPO DI SECONDA" if setter_dump else ("SECONDA NON DISPONIBILE ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â· ALZATA NORMALE" if button=="dump" else ("ALZATA VELOCE" if fast_set else "ALZATA NORMALE")), 0.8)
	elif (human_wall() or phase=="CPU_ATTACK") and not block_commanded and button == "action" and (not network_match() or input_team==wall_team()): jump_manual_wall()

func jump_manual_wall() -> void:
	if not block_commanded:
		block_commanded = true
		block_time = clock_time
		block_quality = 1.0
		if human_wall(): manual_wall.jumped=manual_wall.members(self)
		var accepted_jump:=false
		for blocker in blocking_players(wall_team()):
			if can_jump_block(blocker, wall_team()):
				accepted_jump=request_block_jump(blocker, 0.185) or accepted_jump
		if not accepted_jump:
			block_commanded=false
			manual_wall.jumped.clear()

func release_action() -> void:
	if replay!=null and replay.active: return
	if input_team!=(server if phase=="SERVE" else possession): return
	if phase in ["SET","CPU_SET"] and attack_buffer_start>=0:
		attack_buffer_power=maxf(0,(clock_time-attack_buffer_start)/Timing.ATTACK_CHARGE_SECONDS)
	if not charging: return
	charge = current_charge()
	TimingResult.put(self,input_team,"BATTUTA" if phase=="SERVE" else ("PALLONETTO" if attack_tip else "ATTACCO"),charge)
	charging = false
	if phase == "SERVE" and human_team(server):
		input_quality = 1.0
		serve_power = charge
		serve_target106.freeze(self,charge)
		begin_serve_toss()
	elif phase in ["ATTACK","CPU_ATTACK"] and not armed:
		armed = true
		input_quality = 1.0

func charge_seconds(kind: String) -> float:
	if network_match() and not online_session.authority():
		var authoritative: float=charge_serve108 if kind=="serve" else charge_attack108
		if authoritative>0:return authoritative
	if use_player_stats: return PlayerStats.charge_seconds(self,kind)
	return Timing.SERVE_CHARGE_SECONDS if kind=="serve" else Timing.ATTACK_CHARGE_SECONDS

func current_charge() -> float:
	if network_match() and not online_session.authority():
		var predicted: float=online_session.predicted_charge()
		if predicted>=0: return predicted
	if not charging: return charge
	return maxf(0, (clock_time - charge_start) / charge_seconds("serve" if phase=="SERVE" else "attack"))

func cpu_level() -> int:
	return int(preferences.data.get("cpu_difficulty",2)) if preferences!=null and not network_match() else 2

func difficulty_scale() -> float:
	return [1.55, 1.0, 0.72][difficulty]

func notice(message: String, seconds: float = 1.5) -> void:
	feedback = message
	feedback_left = seconds

func set_phase(value: String) -> void:
	middle_read100.committed_player=-1
	if value in ["RECEIVE","CPU_RECEIVE"]: middle_wide=true
	if value in ["RECEIVE","CPU_RECEIVE"]:
		receive_offset=0.0
		first_defense_press=-INF
		defense_retimed=false
	if value in (["RECEIVE","CPU_RECEIVE"] if network_match() else ["CPU_RECEIVE"]) and value!=phase:
		manual_wall.reset()
		block_commanded=false
		block_helper_x=0
		block_rosters.erase(wall_team())
		block_orders.erase(wall_team())
	rebound_support = -1
	phase = value
	phase_time = 0
	armed = false
	input_quality = 0
	charging = false
	charge = 0
	setter_dump = false
	setter_second96=0
	setter_spike = false
	setter_disguise = false
	late_receive = false
	recovery_action = "receive"

func reset_rally() -> void:
	incoming_short_tip96=false;short_tip_next96=0.0
	var continuous: bool=legend_controls_enabled() and not legend_match.initial_placement
	var previous_roots: Array[Vector3]=[]
	var previous_movement: Array[Dictionary]=[]
	if continuous:
		for player in players:
			previous_roots.append(player.position)
			previous_movement.append({"velocity":player.velocity,"acceleration":player.acceleration,"yaw":player.rotation.y})
	if replay!=null: replay.reset()
	timing_results=[{},{}]
	last_impact={}
	terminal_cpu_block=false
	cpu_defense.reset()
	overpass_attack_team=-1
	attack_tip=false
	stats_set_grade=2; stats_release_flight=0.0; stats_release_clock=-1.0
	attack_buffer_start=-1.0; attack_buffer_power=-1.0; winner_team=-1
	contact_navigation.reset()
	next_second_touch_read=0.0
	rally_lanes.reset(rotations,server,Tactics.designated_setter(self,server)==server_index(server))
	planned_visual_key=""
	rotation_context.reset()
	defensive_lanes.reset()
	defensive_coverage.reset()
	for wall in manual_walls: wall.reset()
	rally_serial += 1
	serve_target106.reset(self)
	test_rallies = 0
	incoming_kind = "serve"
	incoming_out = false
	out_of_system = 1
	setter_action = "set"
	hitter_action = "attack"
	scramble_ready.fill(0)
	airborne = false
	possession = server
	last_touch = server
	touches = [0, 0]
	toss_active = false
	serve_pending = false
	serve_motion_active = false
	serve_move=Vector2.ZERO; serve_adjusting=false
	serve_motion_player = -1
	serve_windup_left = 0
	dive_motions.clear()
	for i in 12:
		var p = players[i]
		p.motion_lock = 0
		p.swing_load=Vector2.ZERO
		p.d_approach=false
		p.middle_ready=false; p.middle_load=0; p.middle_load_age=0
		p.setting_yaw = PI if i<6 else 0.0
		p.second_contact97=Vector3.ZERO
		p.play("idle", 1, true)
		for action in ["receive","set","fast_set","attack","dive"]: p.select_variant(action)
		var base: Vector3 = Tactics.serve_position_for(self,i, int(i / 6), rotations[int(i / 6)], int(i / 6) == server)
		p.position = base
		p.target = base
		p.velocity = Vector3.ZERO
		p.rotation.y = PI if i < 6 else 0.0
		p.acceleration = Vector3.ZERO
		p.steering_ready = false
		if not continuous:p.reset_presentation()
		p.set_libero(Tactics.libero(i, rotations[int(i / 6)], int(i / 6) == server))
		p.tick(0,false,false)
	selected = server_index(0)
	var serving = players[server_index(server)]
	# The source stadium's first platform begins at depth 12.6 m. Keep both
	# feet in the clear free zone and use the final approach steps of each clip.
	serving.position.z = (1.0 if server == 0 else -1.0) * 11.9
	arena_visuals.get_node("TeamBenches").sync_identity()
	serving.target = serving.position
	serving.play("serve_idle", 1, true)
	serving.prepare_contact("serve_idle", 0)
	serving.play("serve_idle", 1, true)
	serving.tick(0, false)
	ball_pos = serving.serve_ball_in_hand()
	ball_vel = Vector3.ZERO
	set_phase("SERVE")
	block_time = -100
	block_checked = false
	block_rosters.clear()
	block_orders.clear()
	passing_sides.clear()
	blocking_team = -1
	block_commanded = false
	block_jumps.clear()
	traffic_blockers.clear()
	block_helper_x=0
	planned_hitter = -1
	set_origin = Vector3.ZERO
	court_shape.reset()
	attack_run.reset()
	middle_decoy.reset()
	marker.visible = false
	log_rally_event("formation", {"server":server,"rotation":rotations.duplicate()})
	if match_management!=null and match_management.active: match_management.update_condition_vector()
	if legend_controls_enabled():
		if continuous:
			for i in 12:
				legend_match.return_positions[i]=players[i].position
				players[i].position=previous_roots[i]
				players[i].velocity=previous_movement[i].velocity
				players[i].acceleration=previous_movement[i].acceleration
				players[i].rotation.y=previous_movement[i].yaw
			ball_pos=serving.serve_ball_in_hand()
		legend_match.on_reset()

func log_rally_event(kind: String, details: Dictionary = {}) -> void:
	var event := {"kind":kind,"time":clock_time,"rally":rally_serial,"team":possession}
	event.merge(details,true)
	rally_events.append(event)
	if rally_events.size() > 4096: rally_events.pop_front()
	if tutorial!=null and tutorial.active: tutorial.on_event(event)

func server_index(team: int) -> int:
	return Tactics.server(team, rotations[team])

func choose_receiver(team: int, point: Vector3, serve_receive: bool = false, excluded: int = -1) -> int:
	var best := -1
	var score := INF
	for i in range(team * 6, team * 6 + 6):
		if i == excluded: continue
		var r := Tactics.role_for(self,i)
		var stance: Vector3 = players[i].stance_for_contact("receive", point)
		var cost: float = players[i].position.distance_to(stance)
		if player_recovery_seconds(i) > maxf(0.05, flight_left - 0.2): cost += 50.0
		if serve_receive or incoming_kind in ["block","net","shank","spike","soft"]:
			var path:Vector3=stance-players[i].position
			path.y=0.
			var direction:=path.normalized()
			var closing:float=players[i].velocity.dot(direction)
			var backward:float=maxf(0.,-players[i].global_basis.z.dot(direction))
			var balance:float=absf(players[i].velocity.cross(direction).y)
			cost+=smoothstep(.15,.95,path.length())*(.28*backward+.055*balance-.115*clampf(closing,-3.,3.))
		if serve_receive:
			# Opposite stays out of reception, except the short Z4 ball in P1.
			if r=="OPP":
				var local: Vector3=point*(1.0 if team==0 else -1.0)
				if Tactics.wing_for(self,i)!=-1.0 or local.x> -2.5 or local.z>3.3: continue
			if r == "S": cost += 30.0
			elif r.begins_with("MB"): cost += 6.0
			elif r == "OPP" and not Tactics.front(i,rotations[team]): cost += 10.0
		if not serve_receive and incoming_kind in ["block","net","shank","tip"]:
			# Rank by arrival including time needed to land or regain footing.
			var recovery:=player_recovery_seconds(i)
			if block_pose_locked(i):
				recovery=maxf(recovery,players[i].contact_recovery_remaining())
			if not players[i].looping and players[i].clip_name in ["attack","power","float"]:
				recovery=maxf(recovery,players[i].contact_recovery_remaining())
			if recovery>maxf(.0,flight_left-.085):
				cost+=30.
			cost+=recovery*Reference.run_speed()
			if cost<score:
				score=cost
				best=i
			continue
		if players[i].clip_name == "block" and not players[i].looping: cost += 4.0
		var p = players[i]
		if p.clips.has(p.clip_name) and not p.looping:
			if p.clip_name in ["attack","float","power"] and p.animation_time<p.clips[p.clip_name].contact_time+0.55: cost += 10.0
			if p.clip_name in ["dive","recovery"] and p.animation_time<p.clips[p.clip_name].contact_time+0.65: cost += 8.0
		if cost < score:
			score = cost
			best = i
	return best

func early_p1_setter(index:int) -> bool:
	if phase!="SERVE" or not toss_active or toss_elapsed<.12: return false
	var team:=int(index/6)
	return team!=server and index==Tactics.designated_setter(self,team) and Tactics.slot(index,rotations[team])==3

func choose_setter(team: int, point: Vector3, available: float) -> int:
	var designated := Tactics.designated_setter(self,team)
	var speed := Reference.run_speed()*1.10
	var best := -1
	var best_cost := INF
	var primary_time := INF
	var setting_yaw := -PI/2 if team==0 else PI/2
	for i in range(team*6,team*6+6):
		if i == receiver: continue
		var specialist := i == designated or Tactics.libero(i,rotations[team],team==server)
		var action := "set" if specialist and pass_quality >= .32 else "receive"
		var yaw := setting_yaw if action=="set" else (PI if team==0 else 0.)
		var stance:Vector3 = point-Basis(Vector3.UP,yaw)*players[i].contact_local(action)
		stance.y=0.
		var route:float = contact_navigation.length_for(self,i,stance)
		var detour:float = maxf(0.,route-players[i].position.distance_to(stance))
		var arrival:float = preload("res://src/approach_planner.gd").seconds(players[i],stance,speed)
		var recovery:=player_recovery_seconds(i)
		if block_pose_locked(i):
			var blocker=players[i]
			recovery=maxf(recovery,(blocker.clips.block.recovery_end-blocker.animation_time)/maxf(.01,blocker.animation_speed))
		arrival += recovery+detour/speed
		if i == designated:
			primary_time = arrival
		var cost := arrival
		if not specialist:
			cost += .06 if arrival < available-.1 else .015
		if best < 0 or cost < best_cost:
			best_cost = cost
			best = i
	# Clean passes can hang for the setter's penetration from P1.
	# Keep the shortest-arrival rule for loose balls.
	var grace := .04 if pass_quality < .62 else lerpf(.30,.85,smoothstep(.62,.95,pass_quality))
	if designated != receiver and primary_time <= available+grace:
		return designated
	return best


func return_to_main_menu() -> void:
	if report100!=null:report100.reset()
	var from_legend: bool=legend_match!=null and legend_match.active
	if from_legend:legend_match.stop()
	if substitution_scene!=null: substitution_scene.cancel()
	if replay!=null: replay.reset()
	match_management.suspend()
	if network_match(): online_session.leave("Partita terminata" if match_finished else "Partita chiusa")
	started=false; paused=false; demo=false; gallery=false
	match_finished=false
	charging=false; armed=false; attack_buffer_start=-1; attack_buffer_power=-1
	if pause_menu!=null: pause_menu.surface.hide()
	if match_audio: match_audio.update_match_state(false,phase,false)
	for node in get_children():
		if node.get_script()==preload("res://src/start_menu.gd"):
			if from_legend:
				node.overlay.hide();node.clubs.hide();node.panel.show();node.play_hub.hide();node.career_menu.hide()
				node.legend_menu.on_match_abandoned();return
			node.overlay.hide(); node.clubs.hide(); node.panel.show(); node.play.grab_focus()
			return
	var menu=preload("res://src/start_menu.gd").new(); menu.game=self; add_child(menu)

func player_recovery_seconds(index: int) -> float:
	if dive_motions.has(index):
		var motion: Dictionary = dive_motions[index]
		var actor = players[index]
		var clip = actor.clips[motion.action]
		var flow = preload("res://src/defense_flow.gd")
		var boost: float = flow.rise_boost(actor.variant_names.get(motion.action,""))
		return flow.remaining(motion.start_time + motion.elapsed * 1.15, clip.recovery_end, clip.contact_time, boost)
	var player = players[index]
	if player.clip_name in ["dive", "recovery"] and not player.looping: return player.contact_recovery_remaining()
	if serve_motion_active and index == serve_motion_player: return maxf(0, (clips[serve_motion_action].recovery_end - serve_motion_time) / 1.15)
	return 0.0

func nearest(team: int, point: Vector3, exclude: int = -1) -> int:
	var best := team * 6
	var dist := INF
	for i in range(team * 6, team * 6 + 6):
		if i == exclude: continue
		var d: float = Vector2(players[i].position.x - point.x, players[i].position.z - point.z).length()
		if d < dist:
			dist = d
			best = i
	return best

func attacking_player(team: int, point: Vector3, pipe: bool, exclude: int) -> int:
	var best := -1
	var distance := INF
	for i in range(team * 6, team * 6 + 6):
		var front_row := Tactics.front(i, rotations[team])
		if Tactics.libero(i, rotations[team], team == server): continue
		if i == exclude or front_row == pipe: continue
		var candidate: float = players[i].position.distance_to(point)
		if candidate < distance:
			distance = candidate
			best = i
	return best if best >= 0 else nearest(team, point, exclude)

func launch(target: Vector3, seconds: float) -> void:
	shot_serial += 1
	flight_gravity = G
	flight_target = target
	flight_left = seconds
	var direction := signf(target.z - ball_pos.z)
	if phase in ["RECEIVE", "CPU_RECEIVE"]:
		flight_spin = Vector3(direction * (0.3 if test_rallies == 0 and serve_type == 0 else 20.0), aim.x * 2.0, 0.5)
	else:
		flight_spin = Vector3(0.3, 0.6, -0.2)
	if short_spin103 is Vector3:flight_spin=short_spin103
	short_spin103=null
	if attack_tip and incoming_kind=="soft":flight_spin=Vector3(direction*lerpf(2.0,5.0,incoming_power),aim.x*.6,.2)
	ball_vel = BallFlight.velocity_to(ball_pos, target, seconds, flight_spin, flight_gravity)
	airborne = true
	if phase in ["RECEIVE","CPU_RECEIVE"] and human_team(possession): receive_deadline = clock_time + seconds
	marker.position = Vector3(target.x, 0.04, target.z)
	marker.visible = true

func contact_height(action: String) -> float:
	if action in ["attack","block","power"]:return players[0].contact_local(action).y
	return clips[action].contact_offset.y if clips.has(action) else players[0].contact_local(action).y

func begin_serve_toss() -> void:
	match_management.lock_lineup()
	var preparation_action := "float" if serve_type==0 else "power"
	var serving=players[server_index(server)]
	var side:=1.0 if server==0 else -1.0
	if match_motion_enabled():
		serving.select_variant(preparation_action,RallyMoves.serve(preparation_action,service_counts[preparation_action]))
	if serving.clips.has(preparation_action):
		var clip=serving.clips[preparation_action]
		var advance: Vector3=Basis(Vector3.UP,serving.rotation.y)*(serving.action_root_motion(preparation_action,clip.takeoff_time)-serving.action_root_motion(preparation_action,serve_start_time(preparation_action)))
		var safe_depth:=maxf(9.30,9.18-advance.z*side)
		var orientation:=Basis(Vector3.UP,serving.rotation.y)
		var start:=serve_start_time(preparation_action)
		var origin:Vector3=serving.action_root_motion(preparation_action,start)
		for frame in range(floori(start*clip.fps),ceili(clip.contact_time*clip.fps)+1):
			var time:=clampf(frame/float(clip.fps),start,clip.contact_time)
			var pose:Array[Transform3D]=serving.normalized_pose(preparation_action,time,false)
			var root_offset:Vector3=serving.action_root_motion(preparation_action,time)-origin
			for joint in ["LeftToeBase","RightToeBase","LeftFoot","RightFoot"]:
				var foot:Vector3=pose[clip.names.find(joint)].origin*serving.height_scale90
				if foot.y<.13:
					safe_depth=maxf(safe_depth,9.10-(orientation*(root_offset+foot)).z*side)
		if serving.position.z*side<safe_depth-.04:
			charging=false; serve_adjusting=true; serve_move=Vector2.ZERO
			serve_adjust_target=Vector3(serving.position.x,0,side*safe_depth)
			return
	serve_adjusting=false
	charging = false
	toss_active = true
	serve_pending = true
	toss_elapsed = 0
	var action := "float" if serve_type == 0 else "power"
	var player = players[server_index(server)]
	if match_motion_enabled():
		service_counts[action]+=1
	serve_motion_active = clips.has(action)
	serve_motion_player = server_index(server)
	serve_motion_action = action
	serve_motion_origin = player.position
	serve_motion_start_time = serve_start_time(action)
	serve_motion_time = serve_motion_start_time
	serve_motion_yaw = player.rotation.y
	player.power_transfer_from=player.global_transform.affine_inverse()*(ball_pos-Vector3.UP*0.105)
	player.power_transfer_start=serve_motion_start_time
	var clip=player.clips[action]
	var preparation:float=(clip.contact_time-serve_motion_start_time)/1.15
	serve_toss_duration=(clip.contact_time-maxf(serve_motion_start_time,clip.toss_release_time))/1.15
	serve_windup_left = maxf(0, preparation - serve_toss_duration)
	player.prepare_contact(action, preparation)
	if serve_windup_left<=0.:
		release_serve_toss()
	else:
		player.apply_pose(0,true)
		ball_pos=player.serve_ball_in_hand()

func serve_start_time(action: String) -> float:
	if not clips.has(action): return 0.0
	var clip = players[server_index(server)].clips[action]
	var takeoff_depth: float = clip.root_motion(clip.takeoff_time).z
	for frame in clip.frames:
		var source_time: float = float(frame) / clip.fps
		if source_time >= clip.takeoff_time: break
		if takeoff_depth - clip.root_motion(source_time).z <= 2.5: return source_time
	return 0.0

func release_serve_toss() -> void:
	var player = players[serve_motion_player]
	player.apply_pose(0,true)
	toss_origin = player.serve_ball_in_hand()
	ball_pos = toss_origin
	var point: Vector3 = player.contact_world(serve_motion_action)
	if serve_motion_active:
		point = serve_motion_origin + Basis(Vector3.UP, serve_motion_yaw) * (player.action_root_motion(serve_motion_action, player.clips[serve_motion_action].contact_time) - player.action_root_motion(serve_motion_action, serve_motion_start_time) + player.contact_local(serve_motion_action))
	toss_velocity = (point - toss_origin) / serve_toss_duration + Vector3(0, G * serve_toss_duration * 0.5, 0)

func contact_feedback(index:int, kind:String, intensity:float) -> void:
	contact_serial+=1
	last_impact={"id":contact_serial,"actor":index,"kind":kind,"strength":clampf(intensity,.15,1.),"point":ball_pos}
	play_contact(last_impact)

func play_contact(hit:Dictionary) -> void:
	if match_audio:match_audio.contact(hit.kind,hit.point,hit.strength)
	if hit.actor>=0 and hit.actor<players.size():
		var p=players[hit.actor]
		var local:Vector3=p.global_basis.inverse()*(hit.point-p.position)
		p.balance.react(hit.kind,local.x,hit.strength)

func validate_contact(index: int, action: String, defer_sound:bool=false) -> bool:
	if legend_controls(index) and not legend_match.contact_allowed(index,action): return false
	var player = players[index]
	if player.contact_world(action).distance_to(ball_pos) > (0.55 if action in ["recovery","dive"] else (0.50 if legend_controls(index) and action in ["receive","attack","set","fast_set"] else 0.35)):
		log_rally_event("contact_rejected",{"actor":index,"action":action,"reason":"stance","expected":player.contact_world(action),"ball":ball_pos,"yaw":player.rotation.y,"stance":player.stance_for_contact(action,ball_pos)})
		return false
	player.reach_target = ball_pos
	player.reach_weight = 1
	player.reach_action = action
	player.prepare_contact(action, 0, true)
	var disguised: bool=player.variant_names.get(action,"") in ["set_disguise81","set_disguise_front","set_disguise_back"]
	var actual: Vector3 = player.current_hand(action=="dump" and not disguised)
	if player.triangle_second98(action):actual=player.current_hand(player.variant_names.dump=="dump_down96")+player.global_basis*Vector3(-.08,0,0)
	if player.variant_names.get(action,"")=="set_first96":actual=player.current_hand(player.left_handed)+Vector3.UP*.13
	if (action in ["receive", "set", "fast_set", "block"] and player.variant_names.get(action,"")!="set_first96") or disguised:
		actual = (actual + player.current_hand(true)) * 0.5 + Vector3(0, 0.07 if action != "block" else 0.0, 0)
	var distance := actual.distance_to(ball_pos)
	if not player.skeleton: distance = player.contact_world(action).distance_to(ball_pos)
	if distance > 0.18:
		log_rally_event("contact_rejected",{"actor":index,"action":action,"reason":"palm","gap":distance,"hand":actual,"ball":ball_pos,"yaw":player.rotation.y,"lean":player.body_lean})
		return false
	max_contact_gap = maxf(max_contact_gap, distance)
	contact_log.append({"action":action,"variant":player.variant_names.get(action,action), "player":index, "role":Tactics.role_for(self,index), "rotation":rotations[int(index / 6)], "gap":distance, "ball":ball_pos, "hands":actual, "time":clock_time})
	if contact_log.size() > 2048: contact_log.pop_front()
	if not defer_sound:
		var sound := "serve" if action in ["float","power"] else ("receive" if action in ["receive","recovery","dive"] else ("set" if action in ["set","fast_set","dump"] else action))
		if action=="attack" and attack_tip:sound="tip"
		if action=="receive" and player.variant_names.get(action)=="receive_open_hands":sound="set"
		contact_feedback(index,sound,.70)
	return true

func serve_ball(team: int, power: float) -> void:
	var layout: Dictionary=rotation_context.capture(self,team)
	log_rally_event("service_foot_snapshot",layout)
	last_touch = team
	possession = 1 - team
	var s := 1.0 if possession == 0 else -1.0
	var target := serve_aim_target(team,aim)
	var reticle: bool=serve_target106.enabled()
	if reticle:
		serve_target106.freeze(self,power)
		target=serve_target106.sample.sampled
	target.y = contact_height("receive")
	if cpu_team(team) and not reticle:
		target.x = rng.randf_range(-3.3, 3.3)
		target.z = s*rng.randf_range(5.2,8.0)
	var contact_quality := input_quality if human_team(team) and not demo else 0.92
	if use_player_stats: contact_quality=1.0 if PlayerStats.perfect(power,PlayerStats.green_low(self,true)) else clampf(1.0-absf(1.0-power)*.65,.35,.92)
	contact_quality=match_management.quality(server_index(team),contact_quality)
	var dispersion := 2.2 * (1.0 - contact_quality)
	if not reticle:
		target.x += rng.randf_range(-dispersion, dispersion)
		target.z += rng.randf_range(-dispersion, dispersion)
	if not validate_contact(server_index(team), "float" if serve_type == 0 else "power"):
		award(1 - team, "SERVIZIO ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â· CONTATTO MANCATO")
		return
	if not layout.legal:
		award(team,"FALLO DI POSIZIONE IN RICEZIONE")
		return
	match_management.touch(server_index(team),"serve")
	toss_active = false
	last_power = power
	incoming_power = power
	incoming_kind = "serve"
	last_serve_fault = ""
	var tired_serve: float=match_management.risk(server_index(team))*(1.0-smoothstep(.90,1.0,power))
	if not reticle and ((power > 1.0 and rng.randf() < Timing.serve_risk(power)) or (tired_serve>0 and rng.randf()<tired_serve)):
		last_serve_fault = "NET" if serve_fault_sequence%2==0 else "OUT"
		serve_fault_sequence+=1
		if last_serve_fault == "NET":
			fault_flight(Vector3(clampf(target.x,-3.8,3.8),rng.randf_range(1.1,1.8),-0.15 if team == 0 else 0.15), 0.58/maxf(.25,power))
		else:
			var outside:=Vector3(target.x,0.105,s*(11.0+minf(power-1,2)*4))
			fault_flight(outside,preload("res://src/winning_shot.gd").flight_seconds(self,outside,0.90/maxf(.25,power)))
		return
	receiver = choose_receiver(possession, target, true)
	select_receive_pose(receiver,target)
	players[receiver].target = players[receiver].stance_for_contact("receive", target)
	selected = receiver if possession == 0 else 1
	set_phase("RECEIVE" if possession == 0 else "CPU_RECEIVE")
	var seconds := Reference.serve_seconds(power,serve_type==0)
	winner_team=-1
	# Every serve is playable if a defender can reach its actual trajectory.
	target.y=0.105
	if not reticle:target.x=clampf(target.x,-3.8,3.8); target.z=s*clampf(absf(target.z)+minf(power,1.0)*(0.85 if serve_type==0 else 1.4),4.5,8.8)
	# Calibrate the full-power arc once, then retain the charge curve on
	# either side of gold. A clearance minimum must not flatten all powers.
	var full_seconds:=Reference.serve_seconds(1.0,serve_type==0)
	var nominal: Vector3=serve_target106.sample.desired if reticle else target
	var clearance: float=serve_target106.settings().nominal_clearance if reticle else 2.543
	var full_delivery: Dictionary=preload("res://src/serve_delivery105.gd").full(self,nominal,serve_type==0,clearance)
	seconds=full_delivery.seconds*seconds/full_seconds
	short_spin103=preload("res://src/serve_delivery105.gd").charged_spin(self,nominal,seconds,full_delivery.spin,power,clearance)
	if reticle:
		# Calibrate only the desired trajectory. Never rescue the dispersed one
		# from the net or clamp its endpoint into the court.
		log_rally_event("serve_target106",serve_target106.sample.duplicate(true))
	launch(target,seconds)
	if reticle:incoming_out=absf(target.x)>4.605 or absf(target.z)>9.105
	var contact:=BallFlight.intercept(ball_pos,ball_vel,flight_spin,contact_height("receive"),flight_gravity)
	if not contact.is_empty(): flight_target=contact.point; flight_left=contact.seconds; receive_deadline=clock_time+flight_left
	preload("res://src/receive_access.gd").sync_performance(self,true)
	cpu_defense.prepare(self)
	log_rally_event("float_serve" if serve_type==0 else "power_serve",{"seconds":seconds,"power":power})
	if replay!=null: replay.mark_shot("serve",team)

func serve_aim_target(team: int, direction: Vector2) -> Vector3:
	# Screen-left/right stay world-left/right from every service position.
	# Stick up sends the ball deeper, down shorter; target is court-relative,
	# never an angle added to the server's current lateral position.
	var side:=1.0 if team==1 else -1.0
	return Vector3(clampf(direction.x,-1,1)*3.4,contact_height("receive"),side*(6.0-clampf(direction.y,-1,1)*1.5))

func fault_flight(target: Vector3, seconds: float) -> void:
	# A bad charge produces a real trajectory. The point is awarded on contact
	# with the floor, preserving net collisions and post-point bounces.
	set_phase("LOOSE")
	launch(target, seconds)
	flight_left = 100
	marker.visible = false
	notice("SOVRACCARICO", 0.8)

func reachable(index: int, point: Vector3, reach: float = 1.4) -> bool:
	return Vector2(players[index].position.x - point.x, players[index].position.z - point.z).length() < reach

func receive_ball() -> void:
	var elite_serve_read: bool = incoming_kind == "serve" and (input_quality > .98 if human_team(possession) and armed else cpu_team(possession) and cpu_defense.timing_quality > .98 and cpu_defense.outcome in ["clean","reflex"])
	if cpu_team(possession) and cpu_defense.physical_miss:
		log_rally_event("cpu_unreachable_drive107");miss_contact();return
	if winner_team>=0 and not elite_serve_read:
		preload("res://src/winning_shot.gd").failed_save(self)
		return
	attack_buffer_start=-1.0; attack_buffer_power=-1.0
	if cpu_team(possession) and cpu_defense.frozen and incoming_kind in ["serve","spike","soft"]:
		log_rally_event("cpu_hesitation"); miss_contact(); return
	if human_team(possession) and not armed:
		miss_contact()
		return
	if incoming_out and cpu_team(possession):
		log_rally_event("leave_out")
		miss_contact()
		return
	var action := recovery_action if late_receive else "receive"
	if not validate_contact(receiver, action,true):
		if not late_receive and queue_recovery():
			return
		miss_contact()
		return
	if elite_serve_read:
		winner_team = -1
		if replay != null: replay.clear_shot()
	var q := RallyAI.reception_quality(self,input_quality)
	if cpu_team(possession) and incoming_kind in ["serve","spike","soft","block"]: q=cpu_defense.quality(q,incoming_power)
	if use_player_stats: q=PlayerStats.touch_quality(q,PlayerStats.rating(self,receiver,"ricezione" if incoming_kind=="serve" else "difesa"))
	q=match_management.quality(receiver,q)
	var drift := Vector3.ZERO
	if action == "receive" and not elite_serve_read and q > .08 and q <= .95:
		var actor = players[receiver]
		var offset:Vector3 = ball_pos-actor.position
		var lateral:Vector3 = actor.global_basis.x
		var reach := offset.dot(lateral)
		var momentum:float = actor.velocity.dot(lateral)
		var stretch := smoothstep(.34,1.05,absf(reach))
		var braking := smoothstep(1.7,6.,absf(momentum))
		var wrong_way := smoothstep(.1,2.4,-reach*momentum)
		var imbalance := clampf(.52*stretch+.28*braking+.35*wrong_way,0.,1.)
		q = maxf(.081,q-.16*imbalance)
		drift = lateral*(reach*.78+.11*momentum)*imbalance
		drift.z += (1. if possession==0 else -1.)*.86*imbalance
	if elite_serve_read: q = maxf(q, .98)
	if incoming_kind=="shank" and touches[possession]==1:
		setter=receiver; pass_quality=maxf(q,0.25); input_quality=pass_quality; out_of_system=-1
		phase="SET" if possession==0 else "CPU_SET"; armed=true; setter_dump=false; plan_attack(set_dir,false)
		# The rescue itself IS the second touch. Keep its actual one-hand
		# performance; do not replace it with a different two-hand PSA pose.
		setter_action=action
		set_ball(action); return
	# Only a validated first touch makes a sound. For a chase that became
	# a second touch set_ball already presented its contact above.
	var open:bool=action=="receive" and players[receiver].variant_names.get("receive")=="receive_open_hands"
	var dirty:=q<.36 or (drift.length()>.45 and q<.65)
	var intensity:=clampf(ball_vel.length()/26.,.22,1.)
	contact_feedback(receiver,"shank" if dirty else ("fingers" if open else "receive"),intensity)
	if dirty and q>=.08:
		var lateral:Vector3=players[receiver].global_basis.x
		var edge:float=(ball_pos-players[receiver].position).dot(lateral)
		var side_speed:float=ball_vel.dot(lateral)
		drift+=lateral*clampf(.96*edge+.053*side_speed,-.78,.78)*intensity
		drift.z+=(1. if possession==0 else -1.)*.32*intensity
	elif open and q<=.95:
		# High soft hands absorb pace instead of kicking a full forearm arc.
		drift*=.63
	match_management.touch(receiver,"reception" if incoming_kind=="serve" else "dig",q)
	if human_team(possession) and receive_offset>0.90 and rng.randf()<0.30:
		pass_quality=q; register_touch(receiver)
		var over:=Vector3(clampf(ball_pos.x+rng.randf_range(-0.7,0.7),-4.1,4.1),0.105,(-1 if possession==0 else 1)*rng.randf_range(1.0,4.0))
		incoming_kind="overpass"; incoming_power=0.18
		send_to_court(possession,over,1.4); log_rally_event("mistimed_overpass",{"offset":receive_offset}); return
	pass_quality = q
	register_touch(receiver)
	if phase=="POINT": return
	if touches[possession]==3:
		# A second-touch dump can rebound off our own net. This recovery is
		# the THIRD touch: send it across now, never schedule another set.
		var third_delivery: Dictionary=preload("res://src/recovery_delivery.gd").free_ball(self,possession)
		incoming_kind="free"; incoming_power=.2
		send_to_court(possession,third_delivery.target,third_delivery.seconds)
		log_rally_event("third_touch_recovery"); return
	if not elite_serve_read and cpu_team(possession) and cpu_defense.outcome=="overpass" and incoming_kind in ["serve","spike","soft"]:
		var over:=Vector3(rng.randf_range(-2.8,2.8),0.105,rng.randf_range(1.2,4.5))
		incoming_kind="overpass"; incoming_power=0.18; send_to_court(1,over,1.8); log_rally_event("cpu_overpass"); return
	if possession==1 and block_time<clock_time-0.6:
		# A new opposing construction must not inherit an earlier block latch.
		block_commanded=false
		manual_wall.jumped.clear()
		block_jumps.clear()
	players[receiver].prepare_contact(action,0)
	if action in ["dive","recovery"]: players[receiver].motion_lock = players[receiver].contact_recovery_remaining()
	log_rally_event("dig" if incoming_kind=="spike" else "reception",{"quality":q,"receiver":receiver,"incoming":incoming_kind,"recovery":late_receive})
	var side := 1.0 if possession == 0 else -1.0
	if q < 0.08:
		if incoming_kind=="serve" and cpu_team(possession) and cpu_defense.outcome=="shank" and touches[possession]==1:
			# A broken first pass can still be chased when the platform was on time.
			if cpu_defense.timing_quality>=.80 and players[receiver].velocity.length()<4.5:
				preload("res://src/scramble_recovery.gd").start(self,receiver)
				return
		if human_team(possession):
			TimingResult.put(self,possession,"RICEZIONE" if incoming_kind=="serve" else "DIFESA",q,"TIMING ERRATO" if input_quality<.16 else "CONTATTO SPORCO")
		if touches[possession]==1 and rng.randf()<0.30:
			preload("res://src/scramble_recovery.gd").start(self,receiver)
			return
		preload("res://src/defense_failure106.gd").shank(self)
		log_rally_event("shank")
		return
	if q<0.38 and touches[possession]==1 and incoming_kind=="spike" and rng.randf()<0.25:
		preload("res://src/scramble_recovery.gd").start(self,receiver); return
	if q < 0.50 and incoming_power > 0.68 and incoming_kind in ["serve","spike"] and rng.randf() < (0.50-q)*incoming_power*0.22:
		var attacker := possession
		incoming_kind = "overpass"
		incoming_power = 0.18
		var target := Tactics.world(1-attacker,rng.randf_range(-2.3,2.3),rng.randf_range(2.5,5.5))
		target.y = 0.105
		send_to_court(attacker,target,1.15)
		log_rally_event("overpass")
		return
	var dispersion := (1-q)*lerpf(2.6,6.0,clampf(inverse_lerp(0.65,0.1,q),0,1))
	var target := Vector3(rng.randf_range(-dispersion,dispersion),contact_height("set"),side*(1.5+rng.randf_range(0,dispersion)))
	target=preload("res://src/shot_variation.gd").pass_target(self,target,q)
	if drift != Vector3.ZERO:
		target.x = clampf(target.x+drift.x,-5.7,5.7)
		target.z = side*clampf(side*(target.z+drift.z),.62,8.6)
	# A truly perfect first ball gives the setter a tight, attackable contact.
	# Reserve it before launch: never pull an already flying ball to the tape.
	if q>.95:target.z=side*rng.randf_range(.68,.78)
	target=preload("res://src/setter_access.gd").clear_target(self,target)
	var seconds := Reference.receive_seconds(q,q<0.5)
	if open and not dirty and q<=.95:seconds*=.96
	setter = choose_setter(possession,target,seconds)
	players[setter].setting_yaw = -PI/2 if possession==0 else PI/2
	out_of_system = RallyAI.system_quality(target,Tactics.role_for(self,setter)=="S")
	if Tactics.role_for(self,setter) not in ["S","L"]: out_of_system=-1
	if q < 0.32: out_of_system = -1
	setter_action = "receive" if out_of_system < 0 else "set"
	target.y = contact_height(setter_action)
	players[setter].target = players[setter].stance_for_contact(setter_action,target)
	selected = setter if possession == 0 else 1
	fast_set = false
	set_phase("SET" if possession == 0 else "CPU_SET")
	launch(target,seconds)
	if out_of_system < 1: log_rally_event("out_of_system",{"setter":setter,"quality":q,"target":target})
	if cpu_team(possession):
		choose_cpu_play()
	else:
		if demo: set_dir = int(clock_time) % 4
		plan_attack(set_dir,int(clock_time)%3==0 if demo else false)
	# Finalize the first pass against the selected performance before any
	# movement tick. The generic set height can differ from the actual hands.
	var actual_action: String="dump" if setter_dump else ("receive" if out_of_system<0 else ("fast_set" if fast_set else "set"))
	var actual_target: Vector3=flight_target
	actual_target.y=players[setter].contact_local(actual_action).y
	# Reserve the feet of the selected athlete AND selected performance,
	# not the generic setter pose used before the recipient was chosen.
	actual_target=preload("res://src/setter_access.gd").clear_target(self,actual_target,setter,actual_action)
	flight_left=maxf(flight_left,preload("res://src/setter_access.gd").pass_seconds(self,actual_target,seconds,setter,actual_action))
	flight_target=actual_target
	ball_vel=BallFlight.velocity_to(ball_pos,actual_target,flight_left,flight_spin,flight_gravity)
	players[setter].target=players[setter].stance_for_contact(actual_action,actual_target)

func queue_recovery(anticipate: bool = false) -> bool:
	if cpu_team(possession) and cpu_defense.physical_miss:return false
	if legend_controls(receiver) and not legend_match.allow_requested_recovery: return false
	if anticipate:
		var extreme: Dictionary=preload("res://src/defense_context80.gd").plan(self,receiver)
		if extreme.is_empty() and preload("res://src/defense_read107.gd").chase(self,receiver):
			extreme = preload("res://src/contact_rescue.gd").proposal(self,receiver,.48)
		if not extreme.is_empty():
			preload("res://src/contact_rescue.gd").commit(self,extreme)
			late_receive=true;recovery_action="dive"
			if incoming_kind != "serve" or input_quality <= .98: input_quality *= .78
			log_rally_event("extreme_recovery",{"actor":receiver,"variant":extreme.variant,"seconds":extreme.seconds})
			return true
	# Remove the upright backward bagher entirely. Late saves now require a
	# feasible source-driven dive, with the same route/rotation validation.
	if not anticipate:
		var plan: Dictionary=preload("res://src/contact_rescue.gd").proposal(self,receiver,.4,human_team(possession))
		if plan.is_empty():return false
		preload("res://src/contact_rescue.gd").commit(self,plan)
		late_receive=true;recovery_action="dive"
		if incoming_kind != "serve" or input_quality <= .98: input_quality *= .78
		return true
	var action := "dive"
	var recovery := BallFlight.intercept(ball_pos,ball_vel,flight_spin,contact_height(action),flight_gravity)
	if recovery.is_empty() or recovery.seconds <= 0.005 or recovery.seconds > (0.45 if anticipate else 0.18): return false
	var player = players[receiver]
	var local_ball: Vector3 = player.global_basis.inverse() * (recovery.point-player.position)
	var dive_variant := AnimationVariety.diving(local_ball,incoming_kind,shot_serial)
	if anticipate:
		dive_variant = preload("res://src/motion_prototypes.gd").dive_variant(dive_variant,local_ball,ball_vel,recovery.point.y,recovery.seconds)
	if anticipate and incoming_kind in ["block","tip","net"] and local_ball.z>.45 and absf(local_ball.x)<.65 and recovery.seconds<.34 and player.source_clips.has("dive_hand75"):
		dive_variant="dive_hand75"
	player.select_variant("dive",dive_variant)
	if anticipate:
		# The selected low/lateral source need not have the generic dive's
		# hand height. Meet this same flight at its actual source contact.
		var exact: Dictionary=BallFlight.intercept(ball_pos,ball_vel,flight_spin,player.contact_local("dive").y,flight_gravity)
		if exact.is_empty() or exact.seconds<=.005 or exact.seconds>.45: return false
		recovery=exact
	var toward: Vector3 = recovery.point-player.position
	player.dive_yaw = atan2(toward.x,toward.z)-atan2(player.contact_local("dive").x,player.contact_local("dive").z)
	# A forward dive cannot rotate an upright body through a half-turn in the
	# last few frames. A ball already behind the defender uses the late save.
	if anticipate and absf(wrapf(player.dive_yaw-player.rotation.y,-PI,PI)) > deg_to_rad(110): return false
	var stance: Vector3 = player.stance_for_contact(action,recovery.point)
	if player.position.distance_to(stance) > recovery.seconds*(7.2 if anticipate else 4.8)+0.52: return false
	if anticipate and clips.has(action):
		var source_start: float=player.clips[action].contact_time-recovery.seconds*1.15
		dive_motions[receiver] = {"origin":player.position,"stance":stance,"start_time":source_start,"source_time":source_start,"duration":recovery.seconds,"elapsed":0.0,"yaw":player.dive_yaw,"initial_yaw":player.rotation.y,"action":action,"committed":source_start>=0}
		if source_start>=0: player.prepare_contact(action,recovery.seconds)
	late_receive = true
	recovery_action = action
	flight_target = recovery.point
	flight_left = recovery.seconds
	input_quality *= 0.78
	log_rally_event("emergency_reach",{"receiver":receiver,"seconds":flight_left})
	return true

func choose_cpu_play() -> void:
	if pass_quality > 0.65 and absf(flight_target.z)<2.6 and rng.randf()<0.10 and preload("res://src/setter_dump.gd").can_request(self):
		players[setter].select_variant("dump","dump_push54")
		setter_dump = true
		setter_action = "dump"
		var dump_contact := BallFlight.intercept(ball_pos,ball_vel,flight_spin,contact_height("dump"),flight_gravity)
		if not dump_contact.is_empty():
			flight_target = dump_contact.point
			flight_left = dump_contact.seconds
	var choice := 0
	var best_score := -INF
	for direction in 4:
		var candidate := Tactics.attacker_for(self,possession,direction,setter)
		if candidate < 0: continue
		var point := RallyAI.attack_contact(self,direction,candidate,flight_target)
		var x: float = point.x
		var score := 1.0 + rng.randf_range(-0.45, 0.45)
		if direction == 1: score += pass_quality * 0.65 - (1.5 if pass_quality < 0.75 else 0.0)
		if direction == 3: score += 0.4 if pass_quality > 0.85 else -0.8
		if direction == last_ai_direction: score -= 0.80
		score -= players[candidate].position.distance_to(point) * 0.13
		for defender in range((1 - possession) * 6, (1 - possession) * 6 + 6):
			if Tactics.front(defender, rotations[1 - possession]) and absf(players[defender].position.x - x) < 1.5: score -= 0.35
		if score > best_score:
			best_score = score
			choice = direction
	var quick := pass_quality > 0.85 and absf(flight_target.z) < 2.8 and rng.randf() < 0.45
	last_ai_direction = choice
	plan_attack(choice, quick)
	if not quick:preload("res://src/first_set102.gd").choose(self)

func plan_attack(direction: int, quick: bool) -> void:
	planned_direction = direction
	middle_wide = quick if direction==1 else true
	planned_fast = quick and pass_quality >= 0.45 and out_of_system == 1
	fast_set = planned_fast
	planned_hitter = Tactics.attacker_for(self,possession,planned_direction,setter)
	if planned_hitter < 0:
		for alternative in [0, 2, 1, 3]:
			var candidate := Tactics.attacker_for(self,possession,alternative,setter)
			if candidate >= 0:
				planned_direction = alternative
				planned_hitter = candidate
				planned_fast = false
				fast_set = false
				break
	# Choose a performance once for this play. Re-reading the setter's speed
	# every frame used to change contact offsets again during final braking.
	var visual_key:=str([shot_serial,setter,planned_hitter,planned_direction,middle_wide])
	if visual_key!=planned_visual_key:
		planned_visual_key=visual_key
		if planned_hitter>=0:
			var variant := AnimationVariety.attack(planned_direction,pass_quality,shot_serial)
			if planned_direction==1 and out_of_system>=0: variant="attack_middle79"
			if planned_direction in [0,2,3]:
				# Use the complete original running L-R-L, rather than a short
				# lateral adjustment as the main high-ball performance.
				variant="attack_pin_right" if planned_direction==2 else "attack_pin_left"
			if not Tactics.front(planned_hitter,rotations[possession]) and pass_quality>=0.66:
				# Back-row D/pipe use a forward L-R-L source. The outside-pin
				# clips contain a large lateral reach which put an opposite's
				# feet beyond the sideline before his hands reached the set.
				variant="attack_pin_right" if planned_direction==2 else "attack_pin_left"
			variant = preload("res://src/motion_prototypes.gd").attack_variant(variant,planned_direction,pass_quality,shot_serial)
			if match_motion_enabled():
				variant = MatchMotion.attack(variant,planned_direction,pass_quality,shot_serial,not Tactics.front(planned_hitter,rotations[possession]),middle_wide)
				variant = RallyMoves.alternate(variant,shot_serial,pass_quality<.76 or out_of_system>=0)
				if pass_quality>=.58:
					var lane:="pipe" if planned_direction==3 or not Tactics.front(planned_hitter,rotations[possession]) else ("mid" if planned_direction==1 else ("opp" if planned_direction==2 else "pin"))
					variant=Scramble.choose(variant,lane,shot_serial,pass_quality<.79 or out_of_system>=0)
			players[planned_hitter].select_variant("attack",variant)
		var back := planned_direction == 2
		var speed: float = players[setter].velocity.length()
		var normal := AnimationVariety.setting(back,speed,pass_quality,shot_serial)
		var quick_variant := AnimationVariety.fast_setting(back,speed,pass_quality,shot_serial,normal)
		if match_motion_enabled():
			normal = MatchMotion.setting(normal,back,speed,pass_quality,shot_serial,false)
			quick_variant = MatchMotion.setting(quick_variant,back,speed,pass_quality,shot_serial,true)
			normal = RallyMoves.alternate(normal,shot_serial,speed>1.6 or pass_quality<.73)
			quick_variant = RallyMoves.alternate(quick_variant,shot_serial,speed>1.6)
			normal=Scramble.choose(normal,"back" if back else "front",shot_serial,speed>1.6 or pass_quality<.73)
			quick_variant=Scramble.choose(quick_variant,"reverse" if back else "quick",shot_serial,speed>1.6)
		players[setter].select_variant("set",normal)
		players[setter].select_variant("fast_set",quick_variant)

func match_motion_enabled() -> bool:
	return preload("res://src/motion_prototypes.gd").enabled and clips.has("attack_match_first")

func select_receive_pose(index: int, point: Vector3) -> void:
	var player=players[index]
	var local: Vector3 = Basis(Vector3.UP,PI if index<6 else 0).inverse()*(point-player.position)
	var variant := AnimationVariety.receive(local,player.velocity.length(),incoming_kind,shot_serial)
	# Start a low lateral save on the leg nearest a hard drive. The
	# contact planner will measure this clip's true platform height.
	if incoming_kind=="spike" and incoming_power>.58 and absf(local.x)>.52 and local.y<1.46:
		variant = "receive_knee80" if local.x>0 else "receive_knee_right80"
	if match_motion_enabled():
		variant = MatchMotion.receive(variant,local,incoming_kind,incoming_power,shot_serial)
		variant = RallyMoves.alternate(variant,shot_serial,incoming_kind in ["block","net","shank","tip"] or absf(local.x)>.65 or player.velocity.length()>3.)
		if incoming_kind in ["block","spike","net","tip","shank","soft"] and local.y>=.65 and local.y<=1.62:
			var travel:Vector3=player.global_basis.inverse()*player.velocity
			var closing:=travel.dot(Vector3(local.x,0,local.z).normalized())
			if absf(local.x)<.35 and local.y>1.21 and incoming_power>.45:
				variant="receive_broken_chest"
			elif absf(local.x)<.38 and incoming_kind in ["block","net"] and flight_left<.36:
				variant="receive_broken_fists"
			elif absf(local.x)>.62 and (closing<-.35 or flight_left<.32):
				variant="receive_broken_brace_left" if local.x>0 else "receive_broken_brace_right"
			elif absf(local.x)>.62 and closing>1.5:
				variant="receive_broken_skid_left" if local.x>0 else "receive_broken_skid_right"
		variant=preload("res://src/compact_pass.gd").choose(local,incoming_kind,incoming_power,player.velocity.length(),shot_serial,variant)
		variant=Scramble.receive(variant,local,incoming_kind,incoming_power,player.velocity.length(),shot_serial)
		variant=preload("res://src/libero_sequences.gd").receive(variant,local,incoming_kind,incoming_power,player.velocity.length(),shot_serial)
	player.select_variant("receive",variant)

func second_touch_contact_action() -> String:
	if setter_disguise:return "dump"
	if setter_spike:return "attack"
	if setter_action=="dive" and dive_motions.has(setter) and dive_motions[setter].get("second_touch",false): return "dive"
	return "dump" if setter_dump else ("receive" if out_of_system<0 else ("fast_set" if fast_set else "set"))

func set_ball(contact_override: String = "") -> void:
	overpass_attack_team=-1
	attack_tip=false
	if setter_spike:
		preload("res://src/setter_spike79.gd").strike(self)
		return
	if setter_dump:
		dump_ball()
		return
	# Resolve the same planned play used during preparation, including its pose.
	if planned_hitter < 0: plan_attack(set_dir, fast_set)
	fast_set = planned_fast
	var q := input_quality if human_team(possession) else clampf(pass_quality * rng.randf_range(0.95, 1.0), 0, 1)
	var contact_action := contact_override if not contact_override.is_empty() else second_touch_contact_action()
	if (human_team(possession) and not armed) or not validate_contact(setter, contact_action):
		if contact_override.is_empty() and (cpu_team(possession) or armed) and preload("res://src/setter_access.gd").try_low_contact(self): return
		if contact_override.is_empty() and preload("res://src/contact_rescue.gd").try_second_touch(self): return
		miss_contact()
		return
	# Bad second-touch timing alters delivery, not whether commanded hands
	# can touch a physically reachable ball. Never create an endless high set.
	q=maxf(q,0.18)
	var release_timing:=q
	if fast_set and pass_quality < 0.45:
		fast_set = false
		notice("RICEZIONE DIFFICILE ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â· ALTA DI EMERGENZA")
	if use_player_stats:
		var penalty: float=(PlayerStats.settings().emergency_penalty if out_of_system<0 else 0.0)+(PlayerStats.settings().forearm_penalty if contact_action not in ["set","fast_set"] and not setter_disguise else 0.0)
		stats_set_grade=PlayerStats.set_grade(pass_quality,PlayerStats.rating(self,setter,"palleggio"),penalty)
		var graded: float=PlayerStats.settings().set_strength[stats_set_grade]
		q=minf(q,graded) if stats_set_grade==0 else graded
	q=match_management.quality(setter,q)
	set_quality = q
	destination = planned_direction
	committed_destination = destination
	register_touch(setter)
	if phase=="POINT": return
	match_management.touch(setter,"set")
	preload("res://src/first_set102.gd").contact(self,contact_action)
	if replay!=null: replay.clear_shot()
	if replay!=null: replay.mark_set()
	TimingResult.put(self,possession,"ALZATA",input_quality if human_team(possession) else q)
	players[setter].prepare_contact(contact_action, 0)
	var s := 1.0 if possession == 0 else -1.0
	set_origin = ball_pos
	hitter = planned_hitter
	if hitter < 0:
		miss_contact()
		return
	var target := RallyAI.attack_contact(self,destination,hitter,set_origin)
	hitter_action = "receive" if out_of_system < 0 and (q < 0.22 or absf(ball_pos.z)>8.0 or absf(ball_pos.x)>5.7) else "attack"
	if out_of_system<0:
		hitter_action="attack" if preload("res://src/recovery_delivery.gd").can_spike(self,hitter,q,set_origin) else "receive"
		if hitter_action=="receive": log_rally_event("third_touch_free_ball_choice",{"hitter":hitter,"quality":q,"origin":set_origin,"role":Tactics.role_for(self,hitter)})
		target=preload("res://src/recovery_delivery.gd").contact(self,hitter,target,set_origin)
	var late_middle: bool=destination==1 and middle_decoy.late_recipient==hitter
	if late_middle: hitter_action="receive"
	if cpu_team(possession) and not legend_controls(hitter) and hitter_action=="attack" and destination!=1 and absf(target.z)<3.0 and q>.55 and rng.randf()<.09:
		attack_tip=true
		var tip_pose: String=preload("res://src/shot_variation.gd").tip_variant(aim,shot_serial)
		if tip_pose in ["attack_wrist94","attack_shorttip96"]:players[hitter].wrist_tip_variant=tip_pose
		else:players[hitter].select_variant("attack",tip_pose)
	if hitter_action == "receive": target.z = s*4.6
	if late_middle:
		# Keep the completed fake and its landing. A late central command gets
		# a playable grounded recovery, never a restarted airborne attack.
		target=middle_decoy.recovery_contact(self)
	var delivery:=preload("res://src/set_delivery.gd").release(self,target,release_timing,contact_action not in ["set","fast_set"] and not setter_disguise)
	var nominal:=target
	target=Vector3(delivery.x,delivery.y,delivery.z)
	# Every recipient must receive at its SELECTED performance's real hand
	# height. Using the generic spike height for pins/D/pipe sent poor-pass
	# sets above the running animation's reachable palm.
	target.y = players[hitter].contact_local(hitter_action).y
	if destination==1 and hitter_action=="attack": target=middle_decoy.committed_contact(self,hitter,target)
	target = attack_run.emergency_contact(self,hitter,target)
	attack_run.set_error=Vector2(target.x-nominal.x,target.z-nominal.z)
	attack_run.imbalance=0.
	players[hitter].swing_load=Vector2.ZERO
	players[hitter].target = players[hitter].stance_for_contact(hitter_action, target)
	selected = hitter if possession == 0 else nearest(0, Vector3(target.x, 0, 0.6))
	var approach_distance: float = players[hitter].position.distance_to(players[hitter].target)
	var approach_time := maxf(approach_distance / 5.4 + 0.26,preload("res://src/approach_planner.gd").seconds(players[hitter],players[hitter].target,Reference.run_speed()*1.10))
	if hitter_action=="attack" and destination in [0,2,3]:
		# Reach the legal takeoff, then travel forward while airborne. Planning
		# a full stop at the hand-contact point erased the running jump.
		var takeoff:=attack_run.takeoff_stance(self,hitter,players[hitter].target)
		approach_time=attack_run.run_seconds(players[hitter],takeoff,Reference.run_speed()*1.10)+attack_run.air_seconds(players[hitter])
		if Tactics.front(hitter,rotations[possession]):
			var bodies: Array[Vector3]=[]
			for other in range(possession*6,possession*6+6):
				if other!=hitter:bodies.append(players[other].position)
			if contact_navigation.segment_clear(players[hitter].position,takeoff,bodies,1.0):
				# A clear running takeoff needs neither a full standing stop nor
				# the generic .38s stance wait. Crowded routes keep that allowance.
				approach_time+=.10
			else:
				approach_time=preload("res://src/approach_planner.gd").seconds(players[hitter],takeoff,Reference.run_speed()*1.10)+attack_run.air_seconds(players[hitter])
	if destination==1 and fast_set and approach_distance<0.65:
		# A middle already planted in his quick lane does not need a second
		# generic .38s plant after preparing during reception and the first pass.
		approach_time=maxf(0.30,approach_time-0.30)
	var flight := maxf(Reference.set_seconds(destination,fast_set,q,ball_pos.distance_to(target),out_of_system<0)+delivery.w,approach_time)
	if destination==1 and hitter_action=="attack":
		var first_tempo: float=middle_decoy.release_seconds(self,hitter,players[hitter].target)
		if first_tempo>=.12 and first_tempo<=.55: flight=first_tempo
	if late_middle:
		flight=maxf(flight,maxf(0,middle_decoy.finish_at-clock_time)+players[hitter].preparation_lead("receive",.38))
	if fast_set and flight > 1.1:
		# A rushed but unreachable quick is converted before launch, never rerouted
		# to a random nearby player after the ball has left the setter's hands.
		flight = maxf(1.18, flight)
		fast_set = false
		if not self_test: notice("ALTA DI SICUREZZA", 0.8)
		if legend_controls(setter):legend_match.contact_assist.put("set","set","armed","ALTA DI SICUREZZA ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â· ATTACCANTE NON PRONTO",q)
	block_count = Timing.blockers(false, fast_set, q, destination == 3)
	if possession == 0:
		var cpu_correct := rng.randf() < 0.70
		block_count = preload("res://src/recovery_delivery.gd").cpu_blockers(self,cpu_correct,flight,target)
	var early_wall := (possession==1 or network_match()) and block_commanded and phase in ["SET","CPU_SET"]
	# A middle who bit on the quick has already used this jump. Keep his
	# landing through the set/attack transition without latching the wings.
	var committed_middle:int=middle_read100.committed_player
	if not early_wall and committed_middle<0:
		block_time = -100
		block_quality = 0
	block_checked = false
	block_hand = 0
	attack_serial += 1
	if not early_wall:
		block_commanded = false
		block_jumps.clear()
		if committed_middle>=0:block_jumps[committed_middle]=attack_serial
	stats_release_flight=flight; stats_release_clock=clock_time
	set_phase("ATTACK" if possession == 0 else "CPU_ATTACK")
	if human_team(possession) and attack_buffer_start>=0 and clock_time-attack_buffer_start<1.5:
		if attack_buffer_power>=0: armed=true; charge=0.0 if use_player_stats else attack_buffer_power; input_quality=1.0
		else: charging=true; charge_button="action"; charge_start=clock_time if use_player_stats else attack_buffer_start
	attack_buffer_start=-1.0; attack_buffer_power=-1.0
	launch(target, flight)
	if not early_wall and not ((possession==1 or network_match()) and not demo):
		block_rosters.clear()
		block_orders.clear()
	block_anchor = target.x*0.88
	if possession == 1 or network_match(): block_count = manual_wall.members(self).size() if human_wall() else 2
	if hitter_action == "receive": block_count = 0
	blocking_team = 1 - possession
	play_log.append({"attack_id":attack_serial, "setter":setter, "hitter":hitter, "role":Tactics.role_for(self,hitter), "direction":destination, "target":target, "quick":fast_set, "flight_s":flight, "time":clock_time})
	log_rally_event("free_ball_preparation" if hitter_action=="receive" else ("quick_set" if fast_set else ("emergency_set" if out_of_system<0 else "high_set")),{"hitter":hitter,"setter":setter,"direction":destination,"seconds":flight,"system":out_of_system})
	if possession == 1: selected = manual_wall.line(self)[1] if human_wall() else (blocking_players(0)[1] if block_count>=2 else nearest(0,Vector3(0,0,5)))
	notice((players[hitter].role_label()+" ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â· ") + (["ZONA 4", "ZONA 3", "ZONA 2", "PIPE ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â· ZONA 6"][destination]) + (" / VELOCE" if fast_set else " / ALTA"), 0.8)

func dump_ball() -> void:
	var attacker := possession
	if (human_team(possession) and not armed) or not validate_contact(setter, "dump"):
		miss_contact()
		return
	register_touch(setter)
	if phase=="POINT": return
	match_management.touch(setter,"attack")
	# Back-row setters may dump only below the top of the net in the front zone.
	if not Tactics.front(setter, rotations[attacker]) and absf(players[setter].position.z) < 3.0 and ball_pos.y > preload("res://src/net_spec94.gd").TOP:
		award(1 - attacker, "ATTACCO IRREGOLARE DI SECONDA LINEA")
		return
	var delivery: Dictionary=preload("res://src/setter_second96.gd").trajectory(self) if setter_second96>0 else preload("res://src/setter_dump.gd").trajectory(ball_pos,aim,attacker,flight_spin)
	if setter_second96>0:flight_spin=delivery.spin
	if delivery.is_empty():
		# A touched ball must remain live; never replay the same second touch
		# through receive->set and accidentally count a fourth team contact.
		phase="LOOSE"; flight_left=100; ball_vel=Vector3(0,1.0,-1 if attacker==0 else 1)*2.0
		return
	incoming_kind = "dump"
	incoming_power = delivery.get("pressure",.35)
	send_to_court(attacker, delivery.target, delivery.seconds)
	log_rally_event("setter_dump")
	notice("COLPO DI SECONDA", 0.9)

func attack_ball() -> void:
	if human_team(possession) and charging:
		var owner:=input_team; input_team=possession; release_action(); input_team=owner
	var q := input_quality if human_team(possession) else 1.0
	if (human_team(possession) and not armed) or q < 0.12 or not validate_contact(hitter, hitter_action):
		miss_contact()
		return
	var attacker := possession
	register_touch(hitter)
	if phase=="POINT": return
	if hitter_action=="attack": match_management.touch(hitter,"attack")
	players[hitter].prepare_contact(hitter_action, 0)
	var crowded_contact:bool=attack_run.flying(hitter) and attack_run.rushed
	var off_balance:float=attack_run.imbalance if attack_run.flying(hitter) else 0.
	attack_run.finish(self,hitter)
	last_touch = attacker
	var direct_overpass:=overpass_attack_team==attacker
	var requested_power := 1.0 if direct_overpass else (charge if human_team(attacker) else RallyAI.cpu_attack_power(self))
	var power := clampf(requested_power, 0, 1)
	if out_of_system<0 and human_team(attacker): power*=0.72
	var precision := Timing.precision(power)
	if use_player_stats and PlayerStats.perfect(requested_power,PlayerStats.green_low(self,false)): precision=.99
	precision=match_management.precision(hitter,precision)
	last_power = requested_power
	last_precision = precision
	var spread := (1.0 - precision) * 3.0
	var s := -1.0 if attacker == 0 else 1.0
	# The eight stick sectors select floor targets, not an airborne point which
	# would continue past the chosen corner when no defender touches the ball.
	var target := Vector3(signf(aim.x) * 3.85 if absf(aim.x) > 0.3 else 0.0, 0.105, s * (8.0 if aim.y < -0.3 else (3.3 if aim.y > 0.3 else 5.0)))
	var soft := power < 0.18
	if crowded_contact and human_team(attacker) and not direct_overpass and not attack_tip and requested_power<=.55:
		soft=true
		target.z=s*clampf(absf(target.z),3.7,6.6)
	if cpu_team(attacker) or demo:
		var choice := RallyAI.attack_choice(self,attacker,power)
		target = choice.target
		soft = choice.soft
		power = choice.power
		if crowded_contact and not direct_overpass and not attack_tip and power<.92:
			power=minf(power,.56)
			soft=true
			target.z=s*clampf(absf(target.z),3.7,6.6)
	if direct_overpass:
		# A reachable overpass is a committed first-touch kill. Keep the
		# authored contact, normal full-power trajectory and physical scoring.
		soft=false
		power=1.0
		attack_tip=false
		target.z=s*maxf(5.0,absf(target.z))
	if off_balance>.01 and not soft and not attack_tip and not direct_overpass and hitter_action=="attack":
		# A hurried swing loses leverage; preserve the user's green-window verdict.
		power*=1.-.205*off_balance
		spread+=.55*off_balance
		target.x+=clampf(attack_run.set_error.x*.40,-.4,.4)*off_balance
	target += Vector3(rng.randf_range(-minf(spread,0.8),minf(spread,0.8)),0,rng.randf_range(-minf(spread,0.65),minf(spread,0.65)))
	target+=Vector3(rng.randf_range(-0.18,0.18),0,rng.randf_range(-0.22,0.22))
	target.x=clampf(target.x,-4.25,4.25); target.z=s*clampf(absf(target.z),2.8,8.8)
	if tutorial!=null and tutorial.active and tutorial.category=="block":
		target=tutorial.coach_attack_target(); soft=false
	var winning_attack: bool=PlayerStats.perfect(requested_power,PlayerStats.green_low(self,false)) if use_player_stats else Timing.winning_power(requested_power)
	winner_team=attacker if human_team(attacker) and not demo and winning_attack and hitter_action=="attack" else -1
	var tired_attack: float=0.0 if direct_overpass or hitter_action!="attack" else match_management.risk(hitter)*(1.0-smoothstep(.90,1.0,requested_power))
	if (requested_power > 1.00001 and rng.randf()<Timing.attack_risk(requested_power,attack_tip)) or (tired_attack>0 and rng.randf()<tired_attack):
		target.z = s * (10.8 + minf(requested_power - 1, 2) * 4)
		fault_flight(target, Reference.attack_seconds(1.0,0.0,false,false)/maxf(.25,requested_power))
		return
	incoming_kind = "free" if hitter_action=="receive" else ("soft" if soft else "spike")
	incoming_power = power
	var back_row := not Tactics.front(hitter,rotations[attacker])
	var angle := clampf((9.0-absf(target.z))/8.0,0,1)
	var seconds := Reference.attack_seconds(power,angle,back_row,soft)
	var close_down: bool=not attack_tip and not soft and hitter_action=="attack" and ((human_team(attacker) and aim.y>.3) or (cpu_team(attacker) and absf(target.z)<3.9))
	if not attack_tip and hitter_action=="attack":
		var delivery: Dictionary=preload("res://src/recovery_delivery.gd").spike(self,target,seconds,power)
		target=delivery.target; seconds=delivery.seconds
		if close_down:
			seconds=preload("res://src/winning_shot.gd").flight_seconds(self,target,seconds*.90,preload("res://src/net_spec94.gd").TOP+preload("res://src/net_spec94.gd").BALL_RADIUS+.018)
			incoming_power*=1.10
	if attack_tip:
		var tip: Dictionary=preload("res://src/tip_delivery94.gd").solve(self,target,power)
		incoming_kind="soft";incoming_power=tip.pressure;target=tip.target;seconds=tip.seconds
	else:
		var central102: Dictionary=preload("res://src/middle_delivery102.gd").solve(self,target,seconds,requested_power,soft)
		target=central102.target;seconds=central102.seconds
		if central102.boost>0:
			incoming_power*=1.0+central102.boost*.18
			log_rally_event("middle_power102",{"power":requested_power,"boost":central102.boost,"seconds":seconds,"target":target})
	short_spin103=null
	var driven_delivery: Dictionary=preload("res://src/attack_delivery104.gd").solve(self,target,seconds,power,soft)
	seconds=driven_delivery.seconds;short_spin103=driven_delivery.get("spin")
	if driven_delivery.has("spin"):log_rally_event("attack_delivery105",{"hitter":hitter,"variant":players[hitter].variant_names.get("attack","attack"),"origin":ball_pos,"target":target,"seconds":seconds,"power":power,"winning":winning_attack})
	if hitter_action == "receive":
		var delivery: Dictionary=preload("res://src/recovery_delivery.gd").free_ball(self,attacker)
		target=delivery.target; seconds=delivery.seconds
	elif requested_power>1.0: seconds/=requested_power
	if tutorial!=null and tutorial.active and tutorial.category=="block": seconds=tutorial.coach_seconds(target,seconds)
	send_to_court(attacker,target,seconds)
	if direct_overpass: log_rally_event("overpass_kill",{"hitter":hitter,"power":requested_power,"seconds":seconds})
	overpass_attack_team=-1
	log_rally_event(incoming_kind,{"power":power,"seconds":seconds,"target":target})
	if replay!=null:
		var perfect: bool=PlayerStats.perfect(requested_power,PlayerStats.green_low(self,false)) if use_player_stats else Timing.winning_power(requested_power)
		replay.mark_shot("attack" if hitter_action=="attack" and not attack_tip else "other",attacker,perfect)

func send_to_court(attacker: int, landing: Vector3, seconds: float) -> void:
	incoming_short_tip96=attack_tip and incoming_kind=="soft" and absf(landing.z)<=3.0
	short_tip_next96=0.0
	if attacker==0 and not network_match():
		manual_wall.reset()
		block_commanded=false
		# The defending CPU is already airborne. Only release the previous
		# human wall: clearing both teams here unlocked CPU roots mid-jump.
		for index in block_jumps.keys():
			if index<6: block_jumps.erase(index)
	# The net's geometry also checks the resulting ballistic arc, including pipe attacks.
	possession = 1 - attacker
	touches[possession] = 0
	var saved_block_time := block_time
	var saved_block_quality := block_quality
	set_phase("RECEIVE" if possession == 0 else "CPU_RECEIVE")
	block_time = saved_block_time
	block_quality = saved_block_quality
	if incoming_kind in ["free","overpass"]:
		# A returned pass needs genuine flight time to rise under normal gravity.
		# Never manufacture the arc by changing gravity for this shot.
		if incoming_kind == "overpass": seconds = maxf(seconds, 1.8)
	launch(landing,seconds)
	incoming_out = absf(landing.x)>4.605 or absf(landing.z)>9.105
	var intercept := BallFlight.intercept(ball_pos, ball_vel, flight_spin, contact_height("receive"),flight_gravity)
	if not intercept.is_empty():
		flight_target = intercept.point
		flight_left = intercept.seconds
		if human_team(possession): receive_deadline = clock_time + flight_left
	receiver = choose_receiver(possession, flight_target)
	select_receive_pose(receiver,flight_target)
	if match_motion_enabled() and not incoming_out:
		if (incoming_kind=="spike" and incoming_power>=.64) or incoming_kind=="overpass":
			try_high_defense(receiver)
	preload("res://src/receive_access.gd").sync_performance(self,true)
	cpu_defense.prepare(self)
	players[receiver].target = players[receiver].stance_for_contact("receive", flight_target)
	selected = receiver if possession == 0 else selected
	marker.position = Vector3(landing.x, 0.04, landing.z)
	block_checked = false
	if attacker == 0:
		block_quality = rng.randf_range(0.50, 1)
	if incoming_kind=="overpass" and human_team(possession) and not incoming_out:
		notice("CERCHIO ? ATTACCO DIRETTO    X ? PRIMO TOCCO",1.3)

func try_high_defense(index:int) -> bool:
	var label := "receive_open_hands"
	if not clips.has(label) or winner_team>=0 or late_receive:return false
	var defender=players[index]
	var offset:Vector3=clips[label].contact_offset*defender.height_scale90
	var hit:Dictionary=BallFlight.intercept(ball_pos,ball_vel,flight_spin,offset.y,flight_gravity)
	if hit.is_empty() or hit.seconds<.135 or hit.seconds>=flight_left:return false
	var side:=1. if possession==0 else -1.
	if hit.point.z*side<.55:return false
	var stance:Vector3=hit.point-Basis(Vector3.UP,PI if possession==0 else 0.)*offset
	var travel:Vector3=stance-defender.position
	travel.y=0.
	var budget:=float(hit.seconds)-player_recovery_seconds(index)-.085
	if budget<=0.:return false
	var speed:=maxf(0.,defender.velocity.dot(travel.normalized()))
	var reach:=preload("res://src/defense_read107.gd").travel(budget,speed,22.,Reference.run_speed()*1.1)
	if travel.length()>minf(1.45,.21+reach):return false
	if incoming_kind!="overpass" and travel.length()>.32 and travel.length()>=defender.position.distance_to(defender.stance_for_contact("receive",flight_target)):return false
	defender.select_variant("receive",label)
	return defender.variant_names.get("receive","")==label

func prepare_overpass_attack() -> bool:
	var contact := BallFlight.intercept(ball_pos,ball_vel,flight_spin,contact_height("attack"),flight_gravity)
	if contact.is_empty() or contact.seconds<0.25 or absf(contact.point.x)>4.65 or signf(contact.point.z)!=(1.0 if possession==0 else -1.0) or absf(contact.point.z)>3.0: return false
	var best := -1
	var distance := INF
	for i in range(possession*6,possession*6+6):
		if not Tactics.front(i,rotations[possession]): continue
		var stance: Vector3 = players[i].stance_for_contact("attack",contact.point)
		var gap: float = players[i].position.distance_to(stance)
		if gap<distance:
			distance = gap
			best = i
	if best<0 or distance>contact.seconds*4.8-0.3: return false
	hitter = best
	hitter_action = "attack"
	set_phase("ATTACK" if possession==0 else "CPU_ATTACK")
	overpass_attack_team=possession
	attack_tip=false
	out_of_system=1
	armed=true
	input_quality=1.0
	charge=1.0
	flight_target = contact.point
	flight_left = contact.seconds
	attack_serial += 1
	block_rosters.clear()
	block_orders.clear()
	block_jumps.clear()
	block_count = 2
	block_commanded = false
	block_time = -100
	block_anchor = contact.point.x
	blocking_team = 1-possession
	selected = hitter if possession==0 else (manual_wall.line(self)[1] if human_wall() else blocking_players(0)[1])
	log_rally_event("overpass_attack",{"hitter":hitter,"target":flight_target})
	return true

func register_touch(index: int) -> void:
	if has_meta("led_block82"):remove_meta("led_block82")
	if legend_controls_enabled(): legend_match.on_touch(index)
	touches[possession] += 1
	if replay!=null and touches[possession]>=2: replay.clear_shot()
	last_touch = possession
	test_contacts += 1
	test_rallies += 1
	max_rally = maxi(max_rally, test_rallies)
	if touches[possession] > 3:
		award(1 - possession, "QUATTRO TOCCHI")
	players[index].motion_lock = 0.12

func finish_contact_attempt(index: int) -> void:
	if index<0 or index>=players.size(): return
	var player=players[index]
	player.reach_weight=0
	# Source-driven dives retain their landing and recovery path.
	if dive_motions.has(index) or (player.clip_name in ["dive","recovery"] and player.contact_recovery_remaining()>0): return
	player.contact_scheduled=false
	player.target=player.position+player.velocity*0.12
	player.intent.reset(player.target)
	player.steering_target=player.target

func miss_contact() -> void:
	if self_test:
		print("MISS ", phase, " ball=", ball_pos, " receiver=", players[receiver].position, " setter=", players[setter].position, " armed=", armed, " quality=", input_quality)
	var missing_input := human_team(possession) and not armed
	var poor_timing := human_team(possession) and armed and input_quality < 0.16
	var actor: int=receiver if phase in ["RECEIVE","CPU_RECEIVE"] else (setter if phase in ["SET","CPU_SET"] else hitter)
	if legend_controls_enabled(): legend_match.on_missed(actor)
	if network_match(): log_rally_event("online_miss",{"phase":phase,"actor":actor,"armed":armed,"quality":input_quality,"root":players[actor].position,"hands":players[actor].current_hand(false),"ball":ball_pos,"target":flight_target})
	log_rally_event("missed_contact",{"phase":phase,"actor":actor,"armed":armed,"quality":input_quality,"root":players[actor].position,"ball":ball_pos,"target":flight_target,"action":setter_action if phase in ["SET","CPU_SET"] else "","variant":players[actor].variant_names.duplicate()})
	finish_contact_attempt(actor)
	preload("res://src/defense_visual77.gd").extreme_attempt(self,actor)
	# No magnetic rescue: let gravity carry the missed ball to the floor.
	phase = "LOOSE"
	flight_left = 100
	marker.visible = false
	notice("COLPO NON COMANDATO" if missing_input else ("TIMING ERRATO" if poor_timing else "PALLA FUORI PORTATA"), 1.1)

func award(team: int, reason: String) -> void:
	if phase == "POINT": return
	if incoming_kind=="serve" and not serve_target106.sample.is_empty():
		log_rally_event("serve_target106_result",{"winner":team,"reason":reason,"ball":ball_pos,"last_touch":last_touch,"seed":serve_target106.sample.seed})
	var led_kind: String=preload("res://src/arena_events82.gd").point_kind(self,team)
	if legend_controls_enabled(): legend_match.on_point(team,reason)
	if tutorial!=null and tutorial.active:
		tutorial.on_point(team,reason)
		return
	if self_test: print("POINT ", team, " ", reason, " phase=", phase, " ball=", ball_pos)
	match_management.point(team,reason)
	scores[team] += 1
	if server != team: rotations[team] = posmod(rotations[team] + 1, 6)
	server = team
	point_reason = reason
	var target_points:=15 if match_best_of>1 and sets[0]+sets[1]==match_best_of-1 else match_points
	if scores[team] >= target_points and scores[team] - scores[1 - team] >= 2:
		match_management.finish_set(scores)
		if report100!=null:report100.capture(scores)
		sets[team] += 1
		scores = [0, 0]
		point_reason = "SET " + team_names[team]
		if sets[team] >= int(match_best_of/2)+1:
			point_reason = "VITTORIA " + team_names[team]
			match_finished = true
			paused = false
			match_management.finish_match()
	set_phase("POINT")
	# A whistle ends scoring and contacts, not the physical trajectory.
	airborne = true
	ball_pos.y = maxf(0.105, ball_pos.y)
	if reason == "RETE": ball_vel.z *= -0.22
	point_formation.clear()
	for i in 12:
		var side := 1.0 if i < 6 else -1.0
		var actor = players[i]
		var own_point := int(i / 6) == team
		var gesture := posmod(i + rally_serial,6)
		var is_stuff: bool = has_meta("led_block82") and get_meta("led_block82").get("rally",-1)==rally_serial and get_meta("led_block82").get("team",-1)==team
		actor.point_gesture = (6 if is_stuff and block_jumps.has(i) else gesture) if own_point else 0
		var teammate: Vector3 = Vector3(0,0,side*3.3)-actor.position
		point_formation.append(actor.position+teammate.limit_length(.85 if own_point and gesture>2 else .25))
	marker.visible = false
	test_points += 1
	test_rallies = 0
	if replay!=null: replay.on_point(team)
	if match_audio:
		match_audio.point_event(team==home_team)
	if team==home_team and is_instance_valid(arena_visuals) and arena_visuals.has_method("crowd_react"): arena_visuals.crowd_react()
	preload("res://src/arena_events82.gd").show(self,led_kind,team)

func _physics_process(dt: float) -> void:
	if network_match() and not online_session.authority(): return
	if self_test:
		return
	else:
		render_smoother.before_tick(self)
		step(dt)
		render_smoother.after_tick(self)

func _process(_dt: float) -> void:
	if not self_test and camera!=null:serve_target106.visual(self)
	if not self_test:render_smoother.draw(self)
	if match_audio and match_audio.has_method("update_match_state"): match_audio.update_match_state(started,phase,paused and phase!="POINT")
	if camera and not self_test and not (replay!=null and replay.active) and not (substitution_scene!=null and substitution_scene.active): update_camera(_dt)
	if started and not (tutorial!=null and tutorial.active) and not gallery:
		marker.hide()
		for i in players.size():
			if players[i].indicator: players[i].indicator.visible=legend_match!=null and legend_match.active and legend_match.manual_available and i==legend_match.controlled_index
	if "--preview" in OS.get_cmdline_user_args() and clock_time > 5.5:
		get_viewport().get_texture().get_image().save_png("res://docs/preview.png")
		get_tree().quit()

func step(dt: float) -> void:
	if substitution_scene!=null and substitution_scene.active: return
	if replay!=null and replay.active: return
	# Substep to the exact contact event; never validate an overshot ball.
	if phase == "SERVE" and toss_active:
		var service_left := serve_windup_left + serve_toss_duration - toss_elapsed
		if serve_windup_left>0.00001: service_left=serve_windup_left
		if service_left > 0.00001 and service_left < dt:
			step(service_left)
			step(dt - service_left)
			return
	if airborne and flight_left > 0.00001 and flight_left < dt and phase != "POINT":
		var contact_dt := flight_left
		step(contact_dt)
		step(dt - contact_dt)
		return
	if gallery:
		for p in players: p.tick(dt, false)
		return
	if not started or paused: return
	if legend_controls_enabled(): legend_match.before_step(dt)
	match_management.tick(dt)
	if tutorial!=null and tutorial.active and tutorial.before_step(dt): return
	clock_time += dt
	phase_time += dt
	feedback_left -= dt
	receive_feedback_left=maxf(0,receive_feedback_left-dt)
	read_controls(dt)
	if demo:
		demo_input()
	if phase in ["SET","CPU_SET"] and (cpu_team(possession) or armed):
		preload("res://src/setter_access.gd").sync_performance(self)
		var read_second_touch:=clock_time>=next_second_touch_read
		var low_contact: bool=preload("res://src/setter_access.gd").try_low_contact(self)
		if read_second_touch and not low_contact: preload("res://src/contact_rescue.gd").try_second_touch(self)
	if phase in ["RECEIVE","CPU_RECEIVE"]:
		preload("res://src/short_tip_recovery96.gd").try_save(self)
		preload("res://src/receive_access.gd").sync_performance(self)
	if phase in ["RECEIVE","CPU_RECEIVE"] and not late_receive and not (incoming_out and cpu_team(possession)) and flight_left>0.001 and flight_left<0.42 and (cpu_team(possession) or armed):
		var stance: Vector3 = players[receiver].stance_for_contact("receive",flight_target)
		if players[receiver].position.distance_to(stance)>flight_left*Reference.run_speed()+0.12: queue_recovery(true)
	move_players(dt)
	if phase == "SERVE":
		var serving = players[server_index(server)]
		var adjusted_now:bool=serve_adjusting and serving.position.distance_to(serve_adjust_target)<.06
		if adjusted_now: begin_serve_toss()
		if toss_active and not adjusted_now:
			var toss_dt := dt
			if serve_windup_left > 0:
				toss_dt = maxf(0, dt - serve_windup_left)
				serve_windup_left = maxf(0, serve_windup_left - dt)
				serving.prepare_contact(serve_motion_action, serve_windup_left + serve_toss_duration)
				serving.apply_pose(0,true)
				ball_pos = serving.serve_ball_in_hand()
				if serve_windup_left <= 0: release_serve_toss()
			if serve_windup_left <= 0:
				toss_elapsed = minf(serve_toss_duration, toss_elapsed + toss_dt)
				ball_pos = toss_origin + toss_velocity * toss_elapsed + Vector3(0, -0.5 * G * toss_elapsed * toss_elapsed, 0)
				serving.prepare_contact(serve_motion_action, serve_toss_duration - toss_elapsed)
				if toss_elapsed >= serve_toss_duration and serve_pending:
					serve_ball(server, serve_power)
		elif not toss_active:
			ball_pos = serving.serve_ball_in_hand()
		if cpu_team(server) and phase_time > 0.65 and not toss_active and not serve_adjusting and (not legend_controls_enabled() or legend_match.cpu_serve_ready()):
			serve_type = 0 if serving.roster_identity.get("serve_preference","jump")=="float" else 1
			serve_power = PlayerStats.ai_power(self,server_index(server),"battuta") if use_player_stats else rng.randf_range(0.55,1.08)
			serve_power*=[.82,.92,1.][cpu_level()]
			serve_target106.cpu_lock(self,serve_power)
			begin_serve_toss()
	elif phase == "POINT":
		step_dead_ball(dt)
		if phase_time > 4.5:
			if report100!=null and (report100.opened or not report100.pending.is_empty()):return
			if match_finished: return_to_main_menu(); return
			reset_rally()
	elif airborne:
		var flight_dt:=dt
		# A palm on the floor must be sampled BEFORE floor contact, including
		# at 30 Hz. Integrate the remaining fraction after the actual touch.
		if preload("res://src/defense_context80.gd").pancake_active(self) and flight_left>0 and flight_left<dt:
			var to_contact:=flight_left
			var contact_state:=BallFlight.advance(ball_pos,ball_vel,flight_spin,to_contact,flight_gravity)
			if contact_state[0].y>.105:
				ball_pos=contact_state[0];ball_vel=contact_state[1];flight_left=0
				if phase in ["RECEIVE","CPU_RECEIVE"]:receive_ball()
				else:set_ball("dive")
				flight_dt=dt-to_contact
		var old := ball_pos
		var state := BallFlight.advance(ball_pos, ball_vel, flight_spin, flight_dt,flight_gravity)
		ball_pos = state[0]
		ball_vel = state[1]
		flight_left -= flight_dt
		if phase in ["RECEIVE","CPU_RECEIVE"] and not block_checked and incoming_kind in ["spike","soft","dump"] and minf(absf(old.z),absf(ball_pos.z))<1.35:
			try_block(old,flight_dt)
		if old.z * ball_pos.z < 0:
			var net_contact: Dictionary=preload("res://src/net_spec94.gd").crossing(old,ball_pos,ball_vel)
			if not net_contact.is_empty():
				ball_pos=net_contact.point
				if net_contact.under:
					award(1-last_touch,"SOTTO RETE")
				else:
					var tape_over: bool=net_contact.over
					ball_pos.z=-signf(old.z)*.106 if tape_over else signf(old.z)*.106
					var ribbon:bool=ball_pos.y>=preload("res://src/net_spec94.gd").TOP-preload("res://src/net_spec94.gd").TOP_BAND
					var near_side:=0 if ball_pos.z>0 else 1
					var reader:=nearest(near_side,Vector3(ball_pos.x,0,ball_pos.z))
					if reader>=0 and players[reader].position.distance_to(Vector3(ball_pos.x,0,ball_pos.z))>3.:reader=-1
					contact_feedback(reader,"tape" if ribbon else "mesh",absf(ball_vel.z)/22.)
					if is_instance_valid(dynamic_net):dynamic_net.impact(ball_pos,ball_vel)
					ball_vel=preload("res://src/net_dynamics.gd").response(ball_vel,ball_pos.y,ball_pos);flight_spin*=.45
					net_contacts+=1
					log_rally_event("net_tape_over" if tape_over else "net_rebound")
					if incoming_kind=="serve" and not tape_over:
						phase="LOOSE";flight_left=100;marker.visible=false
					else:resume_deflection("net")
		var scenery: Dictionary=arena_contacts.resolve(old,ball_pos,ball_vel,flight_dt) if arena_contacts!=null else {}
		if not scenery.is_empty() and phase!="POINT":
			ball_pos=scenery.position;ball_vel=scenery.velocity;flight_spin*=.5
			log_rally_event("scenery_contact",{"kind":scenery.kind})
			award(1-last_touch,"FUORI")
		if phase != "POINT" and ball_pos.y <= 0.105:
			var inside := absf(ball_pos.x) <= 4.605 and absf(ball_pos.z) <= 9.105
			var floor_team := 0 if ball_pos.z > 0 else 1
			award(1 - floor_team if inside else 1 - last_touch, "PALLA A TERRA" if inside else "FUORI")
		elif phase != "POINT" and flight_left <= 0.00001:
			if true:
				match phase:
					"RECEIVE", "CPU_RECEIVE":
						if human_team(possession) and not armed and clock_time < receive_deadline + (preload("res://src/legend_contact.gd").LATE_WINDOW if legend_controls(receiver) else Timing.LATE_RECEIVE_SECONDS):
							pass # Small explicit late-input window; never auto-save.
						else: receive_ball()
					"SET", "CPU_SET": set_ball()
					"ATTACK", "CPU_ATTACK": attack_ball()
	ball.position = ball_pos
	ball.quaternion = BallContact.spin_rotation(ball.quaternion, flight_spin, dt)
	shadow.position = Vector3(ball_pos.x, 0.034, ball_pos.z)
	shadow.scale = Vector3.ONE * (1.0 + maxf(ball_pos.y, 0) * 0.06)
	for i in 12: players[i].tick(dt, i == display_selected(), not self_test)

func step_dead_ball(dt: float) -> void:
	# Short substeps retain bounce height even after a hard downward spike.
	var remaining := dt
	while remaining > 0.000001:
		var h := minf(remaining, 1.0 / 240.0)
		remaining -= h
		var previous:=ball_pos
		var state := BallContact.floor_step(ball_pos,ball_vel,h)
		ball_pos = state.position
		ball_vel = state.velocity
		var scenery: Dictionary=arena_contacts.resolve(previous,ball_pos,ball_vel,h) if arena_contacts!=null else {}
		if not scenery.is_empty():ball_pos=scenery.position;ball_vel=scenery.velocity;flight_spin*=.75
		for impact in state.impacts:
			flight_spin *= 0.76
			dead_ball_bounces += 1
			if match_audio: match_audio.contact("bounce", ball_pos, clampf(impact / 12.0, 0.15, 0.9))
		if is_zero_approx(ball_vel.y) and ball_pos.y<=0.1051:
			flight_spin = flight_spin.lerp(Vector3.UP.cross(Vector3(ball_vel.x, 0, ball_vel.z)) / 0.105, 1.0 - exp(-h * 3.0))
		ball_vel.x *= exp(-0.06 * h)
		ball_vel.z *= exp(-0.06 * h)
		flight_spin *= exp(-0.20 * h)

func try_block(previous: Vector3=Vector3(INF,0,0), seconds: float=0.0) -> void:
	var defender := 1 - last_touch
	var good_jump := clock_time - block_time > 0.08 and clock_time - block_time < 0.85
	if not good_jump: return
	var extra_radius := .025
	if not is_finite(previous.x): previous=ball_pos
	var near := false
	var strength := 0.0
	var contact_side:=0.0
	var finger_contact:=false
	var contact_point:=ball_pos
	var contact_blocker:=-1
	for i in blocking_players(defender):
		var player = players[i]
		if player.clip_name != "block": continue
		player.apply_pose(0,true)
		var left: Vector3 = player.current_hand(true)
		var right: Vector3 = player.current_hand(false)
		var pair:=Geometry3D.get_closest_points_between_segments(previous,ball_pos,left,right)
		var nearest_point: Vector3=pair[1]
		var hit: Vector3=pair[0]
		var gap := nearest_point.distance_to(hit)
		var forearm:=false
		for arm in ["Left","Right"]:
			var hand: Vector3 = player.current_joint(arm+"Hand")
			var elbow: Vector3 = player.current_joint(arm+"ForeArm")
			var arm_pair:=Geometry3D.get_closest_points_between_segments(previous,ball_pos,hand,elbow)
			if arm_pair[1].y>preload("res://src/net_spec94.gd").TOP+.10 and arm_pair[0].distance_to(arm_pair[1])<gap:
				gap=arm_pair[0].distance_to(arm_pair[1]); hit=arm_pair[0]
				forearm=true
		var fingertip := false
		if gap >= .20:
			var fingertips := PackedVector3Array()
			for arm in ["Left","Right"]:
				if not player.clips.block.names.has(arm+"HandMiddle1"): continue
				var wrist: Vector3 = player.current_joint(arm+"Hand")
				var knuckle: Vector3 = player.current_joint(arm+"HandMiddle1")
				var tip := knuckle + (knuckle - wrist).limit_length(.085)
				if player.clips.block.names.has(arm+"HandMiddle3"):
					tip = player.current_joint(arm+"HandMiddle3")
				fingertips.append(tip)
				var finger_hit := Geometry3D.get_closest_points_between_segments(previous,ball_pos,knuckle,tip)
				var finger_gap := finger_hit[0].distance_to(finger_hit[1])
				if finger_gap < .15 and finger_gap < gap:
					gap = finger_gap
					hit = finger_hit[0]
					fingertip = true
			# A ball can brush the inside edges of two close hands even
			# when its centre misses both of the wrist/forearm segments.
			if fingertips.size() == 2 and fingertips[0].distance_to(fingertips[1]) <= .42:
				var finger_span := Geometry3D.get_closest_points_between_segments(previous,ball_pos,fingertips[0],fingertips[1])
				var span_gap := finger_span[0].distance_to(finger_span[1])
				if span_gap < .15 and span_gap < gap:
					gap = span_gap
					hit = finger_span[0]
					fingertip = true
		if "--trace-block" in OS.get_cmdline_user_args(): print("BLOCK a=",attack_serial," dt=",clock_time-block_time," ball=",ball_pos," player=",i," root=",player.position," left=",left," right=",right," elbow=",player.current_joint("RightForeArm")," gap=",gap)
		if gap < .20 + extra_radius and hit.y > preload("res://src/net_spec94.gd").TOP - .04:
			near = true
			var seal_alignment:=preload("res://src/block_contact.gd").alignment(hit,ball_vel,left,right,forearm)
			# The outer reach of the fingers can slow a ball but cannot seal it.
			if fingertip or gap >= .20: seal_alignment = minf(seal_alignment,.52)
			if strength<seal_alignment:
				var span:Vector3=right-left
				var crossing:=preload("res://src/block_contact.gd").palm_crossing(hit,ball_vel,left,right)
				contact_side=clampf((crossing.x-(left.x+right.x)*.5)/maxf(.15,absf(span.x)*.5),-1.25,1.25)
				finger_contact=fingertip
				contact_point=hit
				contact_blocker=i
			strength = maxf(strength,seal_alignment)
	if good_jump and near:
		var soft_contact100: bool=incoming_kind in ["soft","dump"]
		block_checked=true
		var tail: float=seconds*(1.0-clampf(previous.distance_to(contact_point)/maxf(0.00001,previous.distance_to(ball_pos)),0,1))
		ball_pos=contact_point
		if winner_team>=0:
			match_management.touch(contact_blocker,"block")
			var lateral := 1.0 if ball_pos.x > 0.0 or (is_zero_approx(ball_pos.x) and contact_side >= 0.0) else -1.0
			var court_side := signf(ball_pos.z) if absf(ball_pos.z) > .05 else (1.0 if defender == 0 else -1.0)
			var landing := Vector3(lateral * 6.4, .105, court_side * maxf(.8, absf(ball_pos.z) + .55))
			var duration := clampf(ball_pos.distance_to(landing) / maxf(12.0, ball_vel.length() * .8), .23, .58)
			flight_spin *= .25
			ball_vel = BallFlight.velocity_to(ball_pos, landing, duration, flight_spin, flight_gravity)
			last_touch=defender; phase="LOOSE"; flight_left=100; marker.visible=false
			log_rally_event("winning_shot_block_tool",{"defender":defender,"target":landing})
			contact_feedback(contact_blocker,"fingers" if finger_contact else "block",.30 if soft_contact100 else .90)
			advance_block_tail(tail)
			return
		if true:
			var response:=preload("res://src/block_response.gd").solve(ball_vel,defender,strength,block_quality,contact_side+block_hand*.22,Vector3(rng.randf_range(-1,1),rng.randf_range(-1,1),rng.randf_range(-1,1)),soft_contact100)
			if use_player_stats: response=PlayerStats.block(ball_vel,defender,strength,block_quality,contact_side+block_hand*.22,Vector3(rng.randf_range(-1,1),rng.randf_range(-1,1),rng.randf_range(-1,1)),PlayerStats.rating(self,contact_blocker,"muro"),rng.randf(),soft_contact100)
			if finger_contact and not soft_contact100 and response.kind=="block_touch":
				response=preload("res://src/block_response.gd").brush(ball_vel,defender,contact_side,response)
			var incoming := ball_vel
			ball_vel=response.velocity
			if response.kind=="stuff_block" and not soft_contact100: ball_vel=preload("res://src/block_contact.gd").pressed_velocity(ball_vel,ball_pos,defender,flight_gravity)
			flight_spin = flight_spin * 0.45 + Vector3(contact_side,0,-1 if defender==0 else 1).normalized().cross(incoming) * 0.35
			last_touch = defender
			match_management.touch(contact_blocker,"block")
			if response.kind=="stuff_block":set_meta("led_block82",{"team":defender,"rally":rally_serial})
			elif has_meta("led_block82"):remove_meta("led_block82")
			if replay!=null and response.kind=="stuff_block": replay.mark_shot("monster",defender)
			TimingResult.put(self,defender,"MURO",block_quality*strength)
			resume_deflection("block")
			# A sealed monster block is terminal for CPU attack coverage.
			# Keep its real flight and floor scoring; soft touches remain recoverable.
			if not use_player_stats and not soft_contact100 and response.kind=="stuff_block" and phase in ["RECEIVE","CPU_RECEIVE"] and cpu_team(possession):
				terminal_cpu_block=true
				phase="LOOSE"; flight_left=100; marker.visible=false
				log_rally_event("monster_block_no_cpu_cover",{"team":possession})
			# A hard stuff remains physically playable, but a hitter in
			# landing recovery cannot reset instantly into a perfect dig.
			if response.kind=="stuff_block" and phase in ["RECEIVE","CPU_RECEIVE"]:
				var recovery: float=players[receiver].contact_recovery_remaining() if players[receiver].clip_name=="attack" else player_recovery_seconds(receiver)
				scramble_ready[receiver]=maxf(scramble_ready[receiver],clock_time+minf(.32,recovery))
			log_rally_event(response.kind,{"strength":strength,"seal":response.seal,"edge":contact_side,"blocking_team":defender,"trajectory":response.get("detail",response.kind),"outgoing":ball_vel})
			notice("MONSTER BLOCK" if response.kind=="stuff_block" else ("TOCCO DI MANI" if response.kind=="block_tool" else "MURO ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â· PALLA GIOCABILE"), 1.0)
			var brush:bool=finger_contact or response.get("detail","") in ["outside_brush","finger_cushion","through_fingers"]
			contact_feedback(contact_blocker,"fingers" if brush else "block",.32 if soft_contact100 else clampf(incoming.length()/28.,.38,.95))
			advance_block_tail(tail)

func advance_block_tail(seconds: float) -> void:
	if seconds<=0: return
	var state:=BallFlight.advance(ball_pos,ball_vel,flight_spin,seconds,flight_gravity)
	ball_pos=state[0]; ball_vel=state[1]
	flight_left-=seconds
	if phase in ["RECEIVE","CPU_RECEIVE"] and human_team(possession): receive_deadline-=seconds

func resume_deflection(kind: String, excluded: int = -1) -> void:
	if terminal_cpu_block:
		phase="LOOSE"; flight_left=100; marker.visible=false
		return
	# Continue from current position and velocity; both a stuffed block and a
	# light touch can stay live on whichever side the real rebound reaches.
	flight_gravity = G
	var interception := BallFlight.intercept(ball_pos,ball_vel,flight_spin,contact_height("receive"),flight_gravity)
	if interception.is_empty() and kind == "shank":
		interception = BallFlight.intercept(ball_pos,ball_vel,flight_spin,.36,flight_gravity)
	if interception.is_empty() or interception.seconds<0.025 or absf(interception.point.x)>7.0 or absf(interception.point.z)>12.0:
		phase = "LOOSE"
		flight_left = 100
		marker.visible = false
		return
	possession = 0 if interception.point.z>0 else 1
	touches[possession] = 0 if kind in ["block","tip"] else touches[possession]
	if kind=="net" and preload("res://src/recovery_delivery.gd").prepare_third_attack(self): return
	set_phase("RECEIVE" if possession==0 else "CPU_RECEIVE")
	incoming_kind = kind
	incoming_power = clampf(ball_vel.length()/35.0,0,1)
	var floor_hit:=BallFlight.intercept(ball_pos,ball_vel,flight_spin,.105,flight_gravity)
	incoming_out = not floor_hit.is_empty() and (absf(floor_hit.point.x)>4.605 or absf(floor_hit.point.z)>9.105) and last_touch!=possession
	flight_target = interception.point
	flight_left = interception.seconds
	receive_deadline = clock_time+flight_left
	receiver = choose_receiver(possession,flight_target,false,excluded)
	select_receive_pose(receiver,flight_target)
	preload("res://src/receive_access.gd").sync_performance(self,true)
	selected = receiver if possession==0 else selected
	marker.position = Vector3(flight_target.x,0.04,flight_target.z)
	marker.visible = true
	var reaction: Array = Reference.data.reaction.tape if kind=="net" else Reference.data.reaction.block
	scramble_ready[receiver] = clock_time+rng.randf_range(reaction[0],reaction[1])
	if kind in ["block","net","shank","tip"]:
		var read_delay := minf(.035,flight_left*.12)
		scramble_ready[receiver]=minf(scramble_ready[receiver],clock_time+read_delay)
		rebound_support=Tactics.designated_setter(self,possession)
		if rebound_support==receiver or rebound_support<0 or player_recovery_seconds(rebound_support)>.25:
			rebound_support=choose_receiver(possession,Tactics.setter_position(possession),false,receiver)
	if kind == "block" and ball_vel.y > 1.6:
		# A rising touch gives the existing coverage a readable cue. A
		# dribble straight down still requires a player already in position.
		scramble_ready[receiver] = minf(scramble_ready[receiver],clock_time+.075+players[receiver].intent.individuality*.055)
	cpu_defense.prepare(self)
	if preload("res://src/defense_read107.gd").chase(self,receiver):
		scramble_ready[receiver]=minf(scramble_ready[receiver],clock_time+.035+players[receiver].intent.individuality*.025)

func human_wall() -> bool:
	if legend_controls_enabled(): return false
	return not demo and (phase in ["CPU_RECEIVE","CPU_SET","CPU_ATTACK"] or (network_match() and phase in ["RECEIVE","SET","ATTACK"]))

func manual_wall_active() -> bool:
	if legend_controls_enabled(): return false
	# The opponent's hit immediately switches to our RECEIVE phase. Preserve
	# the actual chosen hands through that flight and the contact at the net.
	return human_wall() or (not demo and blocking_team==0 and not manual_wall.jumped.is_empty() and clock_time-block_time<0.85)

func choose_block_lane(direction: Vector2) -> void:
	if human_wall(): manual_wall.read(self,direction,1.0/120.0)

func wall_attack_id() -> int:
	return attack_serial+1 if phase in (["RECEIVE","SET","CPU_RECEIVE","CPU_SET"] if network_match() else ["CPU_RECEIVE","CPU_SET"]) else attack_serial

func blocking_players(team: int) -> Array[int]:
	if network_match() and not manual_walls[team].jumped.is_empty(): return manual_walls[team].jumped.duplicate()
	if team==wall_team() and manual_wall_active(): return manual_wall.members(self)
	var count := block_count
	if block_rosters.has(team):
		var result: Array[int] = []
		for i in mini(count, block_rosters[team].size()): result.append(block_rosters[team][i])
		return legend_block_members(team,result)
	var candidates: Array[int] = []
	for i in range(team * 6, team * 6 + 6):
		if Tactics.front(i, rotations[team]): candidates.append(i)
	# Lead wing closes its own pin; middle joins, far wing only for a triple.
	var lane := block_anchor
	candidates.sort_custom(func(a, b): return absf(players[a].position.x - lane) < absf(players[b].position.x - lane))
	if candidates.size() == 3 and not Tactics.ROLES[candidates[0] % 6].begins_with("MB"):
		for k in range(1, 3):
			if Tactics.ROLES[candidates[k] % 6].begins_with("MB"):
				var middle: int = candidates[k]
				candidates.remove_at(k)
				candidates.insert(1, middle)
				break
	block_rosters[team] = candidates.duplicate()
	var order: Array[int] = candidates.duplicate()
	order.sort_custom(func(a, b): return players[a].position.x < players[b].position.x)
	block_orders[team] = order
	candidates.resize(mini(count, candidates.size()))
	return legend_block_members(team,candidates)

func legend_block_members(team: int, members: Array[int]) -> Array[int]:
	if not legend_controls_enabled() or team!=0: return members
	var index: int=legend_match.controlled_index
	if not legend_controls(index) or legend_match.source_motion.is_empty() or legend_match.source_motion.action!="block": return members
	if not Tactics.front(index,rotations[team]) or absf(players[index].position.z)>1.65: return members
	if not index in members: members.append(index)
	if not block_orders.has(team): block_orders[team]=members.duplicate()
	elif not index in block_orders[team]: block_orders[team].append(index)
	block_orders[team].sort_custom(func(a,b): return players[a].position.x<players[b].position.x)
	return members

func blocking_target(index: int, team: int) -> Vector3:
	if team==wall_team() and manual_wall_active(): return manual_wall.target(self,index)
	var active := blocking_players(team)
	var order: Array[int] = []
	for i in block_orders[team]:
		if i in active: order.append(i)
	return Tactics.block_target(index,order,block_helper_x if team==0 and human_wall() else block_anchor,team)

func can_jump_block(index: int, team: int) -> bool:
	if team==wall_team() and human_wall():
		return true # Manual jump timing also applies while still closing the wall.
	elif players[index].position.distance_to(blocking_target(index, team)) > 0.24: return false
	for other in blocking_players(team):
		if other == index: continue
		if absf(players[other].position.x - players[index].position.x) < 0.78 and absf(players[other].position.z) < 1.45: return false
	return true

func manual_wall_route(index: int, destination: Vector3) -> Vector3:
	destination.z=0.68 if wall_team()==0 else -0.68
	return manual_wall.route(self,index,destination)

func waiting_wall_target(index: int) -> Vector3:
	return manual_wall.waiting(self,index)

func request_block_jump(index: int, contact_in: float) -> bool:
	if phase not in (["ATTACK","CPU_ATTACK","SET","CPU_SET","RECEIVE","CPU_RECEIVE"] if network_match() or legend_controls_enabled() else ["ATTACK", "CPU_ATTACK","SET","CPU_SET","CPU_RECEIVE"]): return false
	var jump_id := wall_attack_id() if index<6 else attack_serial
	if block_jumps.get(index, -1) == jump_id: return false
	var p = players[index]
	if p.clip_name == "block" and not p.looping and p.clips.has("block") and p.animation_time < p.clips.block.recovery_end: return false
	block_jumps[index] = jump_id
	# An early read during the set belongs to the NEXT attack. The
	# diagnostic key must not merge it with a previous rally's last jump.
	# Keep the gameplay latch and its timing independent of reporting.
	var logged_attack:=attack_serial+1 if phase in ["SET","CPU_SET"] else jump_id
	block_jump_log.append({"rally":rally_serial,"attack_id":logged_attack, "player":index, "time":clock_time, "contact_in":contact_in})
	p.target = p.position
	p.steering_target = p.position
	var wall_clip:=AnimationVariety.blocking(p.global_basis.inverse()*p.velocity,index,attack_serial)
	if match_motion_enabled(): wall_clip=RallyMoves.alternate(wall_clip,attack_serial*13+index,p.velocity.length()>1.4)
	p.select_variant("block",wall_clip)
	p.velocity = Vector3.ZERO
	p.acceleration = Vector3.ZERO
	p.reach_action = "block"
	p.reach_target = Vector3(p.contact_world("block").x,3.08,0.035 if index<6 else -0.035)
	p.reach_weight = 1.0
	p.prepare_contact("block", contact_in)
	return true

func block_pose_locked(index: int) -> bool:
	var player=players[index]
	if network_match() and block_jumps.has(index): return player.clip_name=="block" and not player.looping and player.animation_time<player.clips.block.recovery_end
	# The grounded follow-through must not keep the root locked after landing.
	var jump_id:=wall_attack_id() if index<6 else attack_serial
	return block_jumps.get(index,-1)==jump_id and player.clip_name=="block" and not player.looping and player.animation_time<player.clips.block.recovery_end

func move_players(dt: float) -> void:
	defensive_lanes.update(self)
	middle_decoy.update(self)
	movement_snapshot.clear()
	for player in players: movement_snapshot.append({"position":player.position,"velocity":player.velocity})
	traffic_footprints.clear()
	for i in 12: traffic_footprints.append(compute_footprint_points(i))
	var action_actor := -1
	var action := ""
	match phase:
		"RECEIVE", "CPU_RECEIVE":
			action_actor = receiver
			action = recovery_action if late_receive else "receive"
		"SET", "CPU_SET":
			action_actor = setter
			action = second_touch_contact_action()
		"ATTACK", "CPU_ATTACK":
			action_actor = hitter
			action = hitter_action
	if phase in ["RECEIVE","CPU_RECEIVE"] and incoming_out and cpu_team(possession):
		# Read a clearly out rebound without chasing or starting a rescue.
		action_actor=-1; action=""; marker.visible=false
	var blockers: Array = blocking_players(1 - possession) if phase in ["ATTACK", "CPU_ATTACK"] else []
	if human_wall() and phase in ["RECEIVE","SET","CPU_RECEIVE","CPU_SET"]: blockers=blocking_players(wall_team())
	if blockers.is_empty() and blocking_team >= 0 and clock_time - block_time < 0.58 and phase in ["RECEIVE", "CPU_RECEIVE"]:
		blockers = blocking_players(blocking_team)
		blockers.erase(action_actor)
	traffic_blockers=blockers
	var nominal: Array[Vector3] = []
	for i in 12:
		var team := int(i/6)
		if i==action_actor: nominal.append(players[i].stance_for_contact(action,flight_target))
		elif attack_run.landing(i,clock_time): nominal.append(attack_run.landings[i].target)
		elif rebound_support>=0 and phase in ["RECEIVE","CPU_RECEIVE"] and team==possession and i!=receiver and i in [rebound_support,hitter] and player_recovery_seconds(i)<=.05:
			var side_sign:=1. if team==0 else -1.
			var cover_target:Vector3=Tactics.setter_position(team)
			if i!=rebound_support:
				cover_target=Vector3(clampf(flight_target.x*.65,-3.,3.),0.,side_sign*3.1)
			var away:Vector3=cover_target-players[receiver].stance_for_contact("receive",flight_target)
			away.y=0.
			if away.length()<1.55:
				cover_target.x+=(-1. if cover_target.x>0 else 1.)*(1.6-absf(away.x))
			nominal.append(cover_target)
		elif i==middle_decoy.index and not middle_decoy.real_attack: nominal.append(middle_decoy.target)
		elif i in blockers: nominal.append(blocking_target(i,team))
		elif phase=="SERVE":
			var ready: Vector3=Tactics.serve_position_for(self,i,team,rotations[team],team==server) if i!=server_index(server) else players[i].position
			if early_p1_setter(i):
				# The first step follows the sideline. Cutting straight towards
				# zone 3 would put the end of the step inside OH1's platform.
				var advance:=ready+Tactics.world(team,.02,-.40)
				ready=contact_navigation.route(self,i,advance)
			if legend_controls_enabled() and legend_match.return_positions.has(i): ready=legend_match.return_positions[i]
			nominal.append(ready)
		elif phase=="POINT" and point_formation.size()==12:
			var ready: Vector3=Tactics.serve_position_for(self,i,team,rotations[team],team==server)
			nominal.append(ready if phase_time>1.75 else point_formation[i])
		elif phase=="LOOSE": nominal.append(players[i].target)
		elif human_wall() and team==wall_team() and Tactics.front(i,rotations[team]): nominal.append(waiting_wall_target(i))
		else: nominal.append(tactical_target(i,Tactics.slot(i,rotations[team]),team,1.0 if team==0 else -1.0))
	if phase in ["ATTACK","CPU_ATTACK"] and action_actor>=0:
		nominal[action_actor]=attack_run.target(self,action_actor,nominal[action_actor])
	if phase in ["ATTACK","CPU_ATTACK"]:
		var floor_plan: Dictionary=defensive_coverage.plan(self,1-possession,flight_target,blockers)
		for index in floor_plan:
			if index!=action_actor and not index in blockers: nominal[index]=floor_plan[index]
	if action_actor>=0 and not incoming_out:
		defensive_coverage.coordinate(self,nominal,action_actor,blockers)
	var team_targets: Array[Vector3] = court_shape.arrange(self,nominal,action_actor,action,blockers)
	if tutorial!=null and tutorial.active: tutorial.practice_targets(team_targets)
	if phase in ["SET","CPU_SET"] and planned_direction==3: attack_run.prepare_pipe(self,team_targets)
	if phase in ["ATTACK","CPU_ATTACK"] and action=="attack": attack_run.clear_lane(self,team_targets,action_actor)
	if phase in ["ATTACK","CPU_ATTACK"] and phase_time<0.22:
		for index in defensive_coverage.targets:
			if defensive_coverage.assignments.get(index,"")=="short" and not index in blockers:
				var side:=1.0 if index<6 else -1.0
				team_targets[index].z=side*lerpf(0.68,3.05,smoothstep(0.10,0.22,phase_time))
	# Keep the floor defence through the incoming spike, rather than opening
	# all non-passers for attack while the ball has only just left the hitter.
	if phase in ["RECEIVE","CPU_RECEIVE"] and incoming_kind in ["spike","soft"] and defensive_coverage.defending_team==possession and defensive_coverage.attack_id==attack_serial:
		for index in defensive_coverage.targets:
			if index==action_actor or index in blockers: continue
			var cover: Vector3=defensive_coverage.targets[index]
			var receiver_stance: Vector3=players[action_actor].stance_for_contact(action,flight_target)
			if cover.distance_to(receiver_stance)<1.4:
				var away:=cover-receiver_stance
				if away.length()<0.01: away=Vector3.RIGHT if index%2==0 else Vector3.LEFT
				cover=receiver_stance+away.normalized()*1.4
			var read:=smoothstep(.085,.225,phase_time)
			var shift:=Vector3(flight_target.x-cover.x,0.,flight_target.z-cover.z)
			if cover.distance_to(receiver_stance)>2.1:
				cover+=shift.limit_length(.72)*read
			team_targets[index]=cover
	# After service contact, read the whole corridor to the setting zone.
	# Waiting for a lateral bypass near the sideline used to trap S in P1.
	var releasing:=-1
	var release_goal:=Vector3.ZERO
	if phase in ["RECEIVE","CPU_RECEIVE"] and action_actor>=0 and not incoming_out:
		var primary:=Tactics.designated_setter(self,possession)
		var clear_to_leave:=incoming_kind=="serve" or (incoming_kind in ["spike","soft"] and phase_time>.12 and flight_left<.28)
		if clear_to_leave and primary!=action_actor and primary not in blockers and not legend_controls(primary) and not attack_run.landing(primary,clock_time) and player_recovery_seconds(primary)<=.01 and not block_pose_locked(primary):
			release_goal=RallyAI.receiving_setter_base(self,primary,possession)
			releasing=primary
			var outside:bool=incoming_kind=="serve" and Tactics.slot(primary,rotations[possession])==3
			team_targets[primary]=contact_navigation.penetration(self,primary,release_goal,action_actor,nominal[action_actor],outside)
	if phase in ["SET","CPU_SET"] and action_actor>=0:
		team_targets[action_actor]=contact_navigation.route(self,action_actor,nominal[action_actor])
	if middle_decoy.index>=0 and not middle_decoy.jumped and phase in ["RECEIVE","CPU_RECEIVE","SET","CPU_SET"]:
		# A yielding sidestep is not the takeoff lane. Keep the ideal jump
		# destination separate, otherwise a feint can launch in S's corridor.
		# Read this route during reception too: in P6, waiting until the pass
		# left the platform trapped the middle on the wrong side of the setter.
		team_targets[middle_decoy.index]=middle_decoy.preparation_route(self,team_targets[middle_decoy.index])
	for i in 12:
		var p = players[i]
		p.defense_flow.read_play(self, i, blockers)
		p.pin_run104=(phase in ["ATTACK","CPU_ATTACK"] and i==action_actor and action=="attack" and destination in [0,2,3]) or (phase in ["SET","CPU_SET"] and i==planned_hitter and planned_direction in [0,2,3])
		p.middle_ready=i==middle_decoy.index and not middle_decoy.jumped and (phase in ["SET","CPU_SET"] or (phase in ["RECEIVE","CPU_RECEIVE"] and flight_left<.45))
		p.d_approach=p.pin_run104 and not Tactics.front(i,rotations[int(i/6)]) and ((i==hitter and destination==2 and phase in ["ATTACK","CPU_ATTACK"]) or (i==planned_hitter and planned_direction==2 and phase in ["SET","CPU_SET"]))
		if not p.pin_run104 and (p.looping or p.clip_name!="attack"):p.swing_load=Vector2.ZERO
		p.reach_weight = maxf(0, p.reach_weight - dt * 5)
		p.motion_lock = maxf(0, p.motion_lock - dt)
		# Serving uses exactly the exhibition positioning, bounds, braking,
		# safety retreat and toss. The legend adapter still supplies LS input.
		if legend_controls(i) and not (phase=="SERVE" and i==server_index(server)):
			legend_match.move_controlled(dt,blocking_target(i,int(i/6)) if i in blockers else team_targets[i],blockers)
			traffic_footprints[i]=compute_footprint_points(i)
			continue
		if serve_motion_active and i == serve_motion_player:
			advance_serve_body(dt)
			traffic_footprints[i] = compute_footprint_points(i)
			continue
		if dive_motions.has(i):
			advance_dive_body(i, dt, team_targets[i])
			traffic_footprints[i] = compute_footprint_points(i)
			continue
		if middle_decoy.holds(i):
			middle_decoy.advance_body(self,dt)
			traffic_footprints[i] = compute_footprint_points(i)
			continue
		var side := 1.0 if i < 6 else -1.0
		var zone := Tactics.slot(i, rotations[int(i / 6)])
		var base: Vector3 = Tactics.serve_position_for(self,i, int(i / 6), rotations[int(i / 6)],int(i / 6)==server)
		var team := int(i / 6)
		var serving_player := phase == "SERVE" and i == server_index(server)
		var minimum_depth:=9.3 if serving_player else .25
		if legend_controls_enabled() and serving_player: minimum_depth=minf(minimum_depth,maxf(.25,absf(p.position.z)))
		var depth_limit := 13.5 if serving_player else (11.5 if i==action_actor else 10.5)
		var width_limit := 4.35 if serving_player else (7.0 if i==action_actor else 5.7)
		# Return from a save outside the sidelines by running, never by clamping
		# the athlete's root back to the ordinary support rectangle in one frame.
		depth_limit = maxf(depth_limit, absf(p.position.z))
		width_limit = maxf(width_limit, absf(p.position.x))
		var preparing_hitter := phase in ["SET", "CPU_SET"] and i == planned_hitter
		var preparing_front: bool=team==possession and phase in ["RECEIVE","CPU_RECEIVE","SET","CPU_SET"] and i!=action_actor and Tactics.role_for(self,i) not in ["S","L"] and (Tactics.front(i,rotations[team]) or phase in ["SET","CPU_SET"])
		var preparing_setter: bool=early_p1_setter(i) or (phase in ["RECEIVE","CPU_RECEIVE"] and team==possession and i==Tactics.designated_setter(self,team) and i!=action_actor)
		var preparing_middle: bool=preparing_front and Tactics.role_for(self,i).begins_with("MB")
		var preparing_decoy: bool=i==middle_decoy.index and not middle_decoy.real_attack
		var landing_active: bool=i!=action_actor and not i in blockers and attack_run.landing(i,clock_time)
		var urgent: bool = i == action_actor or i in blockers or preparing_hitter or preparing_front or preparing_decoy or preparing_setter or landing_active or court_shape.setter_yields.has(i)
		var chasing_rebound: bool=preload("res://src/defense_read107.gd").chase(self,i)
		if i==setter and phase in ["SET","CPU_SET"] and flight_left>.07:
			var loose:bool=pass_quality<.62 or absf(flight_target.x)>3.6 or absf(flight_target.z)>5.6
			chasing_rebound=loose and p.position.distance_to(p.stance_for_contact(action,flight_target))>1.35
		p.defense_flow.chasing=chasing_rebound
		if legend_controls_enabled() and phase=="POINT" and phase_time>1.8: urgent=true
		if team!=possession and phase in ["ATTACK","CPU_ATTACK"] and defensive_coverage.assignments.get(i,"")=="short": urgent=true
		var assignment := "contact" if i == action_actor else ("approach" if preparing_hitter else ("block" if i in blockers else ("recover" if phase == "POINT" else "cover")))
		if preparing_setter: assignment="approach"

		if preparing_front: assignment="approach"
		if landing_active: assignment="approach"
		if i != action_actor and i!=releasing and court_shape.bypass.has(i): assignment = "yield"
		if i != action_actor and court_shape.setter_yields.has(i): assignment = "yield"
		if i != action_actor and attack_run.yielding.has(i) and phase in ["SET","CPU_SET","ATTACK","CPU_ATTACK"]: assignment="yield"; urgent=true
		if preparing_decoy: assignment="approach"
		if not p.steering_ready:
			p.intent.reset(p.position)
			p.steering_ready = true
		var floor_cover: bool = assignment=="cover" and (
			(team!=possession and phase in ["ATTACK", "CPU_ATTACK"]) or
			(team==possession and phase in ["RECEIVE", "CPU_RECEIVE"] and incoming_kind in ["spike","soft","block","net","shank","tip"]))
		p.intent.floor_cover = floor_cover
		p.intent.observe(phase + ":" + str(shot_serial), Tactics.role_for(self,i), assignment, clock_time)
		if rebound_support>=0 and phase in ["RECEIVE","CPU_RECEIVE"] and i in [receiver,rebound_support,hitter] and team==possession and not landing_active:
			p.intent.react_at=minf(p.intent.react_at,clock_time+maxf(0.,.025-phase_time))
		if i==receiver and phase in ["RECEIVE","CPU_RECEIVE"] and not late_receive and not cpu_defense.physical_miss:
			p.intent.react_at=minf(p.intent.react_at,clock_time+maxf(0.,minf(.065,flight_left*.14)-phase_time))
		if chasing_rebound:
			p.intent.delay=minf(p.intent.delay,.025)
			p.intent.react_at=minf(p.intent.react_at,clock_time+.025)
		if assignment=="approach" and (preparing_middle or preparing_front or preparing_setter) and not p.intent.reacted:
			p.intent.delay=minf(p.intent.delay,(.008 if preparing_middle else .017)+p.intent.individuality*.040)
			p.intent.react_at=clock_time+maxf(0,p.intent.delay-p.intent.cue_age)
		var chase_distance: float = p.position.distance_to(flight_target)
		p.effort = clampf(chase_distance / maxf(0.3, flight_left * 5.4), 0, 1.5) if airborne else 0.0
		p.visual_context = "quick" if fast_set and phase in ["SET", "CPU_SET", "ATTACK", "CPU_ATTACK"] else ("emergency" if (phase in ["SET", "CPU_SET"] and pass_quality < 0.65) or (i == action_actor and p.effort > 1.0) else "normal")
		p.target = team_targets[i]
		if preparing_front and out_of_system<1 and phase in ["SET","CPU_SET"] and setter!=Tactics.designated_setter(self,team) and not preparing_hitter:
			var adjustment:float=clampf((flight_target.x-p.target.x)*.075,-.30,.30)
			if absf(p.target.x-flight_target.x)>1.65:
				p.target.x+=adjustment
		if i in blockers:
			p.target = blocking_target(i, team)
			# Travel laterally behind the net lane, then step in beside the lead.
			if team==wall_team() and human_wall(): p.target=manual_wall_route(i,p.target)
			elif absf(p.position.x - p.target.x) > 0.8: p.target.z = side * 1.20
			var ai_wall: bool=(phase in ["ATTACK","CPU_ATTACK"] and not legend_controls(i)) if legend_controls_enabled() else (phase=="ATTACK" and team==1)
			if not network_match() and ai_wall and hitter_action=="attack" and flight_left < 0.34 and can_jump_block(i, team):
				if request_block_jump(i, flight_left + 0.035):
					if block_time < 0: block_time = clock_time
					block_quality = 0.85
			if block_pose_locked(i):
				p.target = p.steering_target
		# Each athlete perceives the same cue on an individual schedule. Direct
		# contact assistance remains immediate; support and reading are staggered.
		p.target=middle_read100.route(self,i,p.target)
		p.steering_target = p.intent.perceive(p.target, clock_time, dt)
		var movement: Vector3 = p.steering_target - p.position
		movement.y = 0
		var max_speed: float = Reference.run_speed()*1.10 if urgent else (1.6 if phase == "POINT" else p.intent.support_speed(p.visual_context == "emergency"))
		if i == action_actor and action=="dive": max_speed = 7.2
		var arrival_speed := movement.length() * 2.5
		var arrival_distance := movement.length()
		if i == action_actor and (court_shape.recovery_bypass.has(i) or phase in ["SET","CPU_SET"]):
			# The corner is a passing point, not the ball-contact destination.
			# Pace against the whole remaining route, retaining the same deadline.
			arrival_distance += p.steering_target.distance_to(p.stance_for_contact(action,flight_target))
		if urgent: arrival_speed = arrival_distance / maxf(0.055, flight_left - 0.12)
		if floor_cover and not urgent:
			# Drive off the first step, taper before the assigned lane.
			arrival_speed = minf(4.35 * arrival_distance, sqrt(17.0 * arrival_distance))
		if chasing_rebound and action=="receive":
			# Spend spare flight time on a plant, not a slow drift across
			# the entire route. Retain the normal speed and stopping limits.
			var drive:=smoothstep(.35,1.9,arrival_distance)*smoothstep(.19,.48,flight_left)
			arrival_speed*=1.+.32*drive
		if i==action_actor and phase in ["ATTACK","CPU_ATTACK"]:
			arrival_distance=attack_run.remaining(i,p.position,arrival_distance)
			arrival_speed=arrival_distance/maxf(0.055,flight_left-0.12)
			if action=="attack" and destination in [0,2,3] and not attack_run.flying(i):
				var run_left:=maxf(.045,flight_left-attack_run.air_seconds(p))
				arrival_speed=arrival_distance/run_left
				if p.d_approach:
					# Keep a short accelerating penultimate stride instead of drifting
					# at the average speed of the entire approach.
					arrival_speed*=lerpf(1.16,.85,smoothstep(.10,.52,run_left))
		if preparing_hitter: arrival_speed = movement.length() * 3.5
		if preparing_front: arrival_speed=movement.length()*3.5
		if preparing_hitter and p.d_approach:
			# A deep opposite is already in the runway. Pace the opening to
			# the release instead of sprinting past it and having to backpedal.
			var ahead:float=movement.z*side
			if ahead<0.:
				arrival_speed=minf(arrival_speed,arrival_distance/maxf(.28,flight_left-.18))
		if landing_active: arrival_speed=movement.length()*3.5
		if preparing_middle: arrival_speed=movement.length()*4.1
		if i==releasing:
			# A corner is not a stop. Budget the remaining leg toward the
			# setting area, keeping the same speed and collision constraints.
			arrival_distance+=p.steering_target.distance_to(release_goal)
			arrival_speed=maxf(arrival_speed,arrival_distance/maxf(.16,flight_left+.18))
		elif preparing_setter:
			# Do not accelerate penetration through the middle's first-tempo
			# lane. Keep the existing arrival pace until this crossing is clear.
			var middle_lane: Vector3=Tactics.world(team,0,1.95)
			var crossing:=Geometry3D.get_closest_point_to_segment(middle_lane,p.position,p.target)
			if crossing.distance_to(middle_lane)>1.35: arrival_speed=maxf(arrival_speed,movement.length()*3.7)
		if court_shape.setter_yields.has(i): arrival_speed=maxf(arrival_speed,movement.length()*4.5)
		if preparing_decoy: arrival_speed=movement.length()*4.5
		if human_wall() and i in blockers: arrival_speed=movement.length()*4.5
		if i==middle_decoy.index and middle_decoy.route_clear and middle_decoy.has_waypoint and phase in ["RECEIVE","CPU_RECEIVE","SET","CPU_SET"]:
			# A safe corner is a passing point. Braking to a stop there left
			# the middle circling S instead of completing his quick approach.
			arrival_distance+=p.steering_target.distance_to(middle_decoy.approach_goal)
			var preparation_budget: float=flight_left-.24
			if phase in ["RECEIVE","CPU_RECEIVE"]: preparation_budget+=Reference.receive_seconds(.75,false)
			arrival_speed=maxf(arrival_speed,arrival_distance/maxf(.10,preparation_budget))
		if chasing_rebound:
			max_speed*=1.09
			arrival_speed=minf(arrival_speed,sqrt(2.*28.*arrival_distance)*.9)
		elif p.d_approach and i==action_actor and action=="attack" and not attack_run.flying(i):
			arrival_speed=minf(arrival_speed,sqrt(4.+44.*arrival_distance))
		elif urgent and action!="dive":
			arrival_speed=minf(arrival_speed,sqrt(2.*22.*arrival_distance)*.72)
		var desired := movement.normalized() * minf(max_speed, arrival_speed)
		if movement.length() < (0.045 if urgent else p.intent.settle_distance()): desired = Vector3.ZERO
		# The contact route already clears every body; a second social-force
		# sidestep would steer it back into the very obstacles it avoided.
		var before_avoid:=desired
		var clear_middle_route: bool=i==middle_decoy.index and middle_decoy.route_clear and phase in ["RECEIVE","CPU_RECEIVE","SET","CPU_SET"]
		if i!=releasing and not early_p1_setter(i) and not clear_middle_route and (i!=action_actor or phase not in ["SET","CPU_SET"]): desired = avoid_teammates(i, desired, movement, max_speed)
		if i!=action_actor and court_shape.setter_yields.has(i) and phase in ["SET","CPU_SET"]:
			# Preserve the braking component toward the reserved contact spot,
			# even while the setter is still approaching from the other side.
			# Ordinary social avoidance only sees the setter's current body and
			# could steer the middle back into the endpoint he had just cleared.
			var reserved: Vector3=players[setter].stance_for_contact(action,flight_target)
			var away: Vector3=p.position-reserved; away.y=0
			var gap:=away.length()
			if gap>0.01 and gap<1.90:
				var outward:=away/gap
				var extra_inward:=minf(0,(desired-before_avoid).dot(outward))
				desired-=outward*extra_inward
		# Mild separation prevents two athletes occupying the same contact space.
		if i != action_actor:
			for j in range(team * 6, team * 6 + 6):
				if i == j: continue
				var delta: Vector3 = p.position - players[j].position
				delta.y = 0
				if delta.length() < 0.75 and delta.length() > 0.01: desired += delta.normalized() * (0.75 - delta.length()) * 3.0
		if serving_player:
			if serve_adjusting:
				p.target=serve_adjust_target
				desired=(serve_adjust_target-p.position)*5.0
				desired=desired.limit_length(2.5)
			elif legend_controls_enabled() and legend_match.return_positions.has(i) and p.position.distance_to(legend_match.return_positions[i])>.05:
				p.target=legend_match.return_positions[i]
				desired=(p.target-p.position)*4.0
				desired=desired.limit_length(Reference.run_speed())
			else:
				desired=Vector3(serve_move.x,0,serve_move.y)*2.8
				p.target=p.position+desired*.15
		desired *= p.recovery_speed_scale()
		if middle_decoy.holds(i): desired=Vector3.ZERO
		# Consume the reaction window once. Rounding the match clock to
		# float32 every frame used to re-arm it and brake a running setter.
		if chasing_rebound and scramble_ready[i]>clock_time and clock_time>=scramble_ready[i]-.04:
			scramble_ready[i]=clock_time
		if clock_time < scramble_ready[i]: desired = Vector3.ZERO
		if block_pose_locked(i):
			desired=Vector3.ZERO
		elif p.clip_name=="block" and not p.looping and p.animation_time>=p.clips.block.recovery_end and not urgent and floor_cover:
			# Coverage starts with the first free step, once the jump lock ends.
			desired=movement.limit_length(1.)*minf(max_speed,4.4*arrival_distance)
		var response: float = .045 if chasing_rebound else (.055 if urgent else p.intent.response_time())
		var accel_limit: float = 32.0 if chasing_rebound else (28.0 if urgent else 9.5 + p.intent.individuality * 3.5)
		var ramp: float = 150.0 if urgent else 50.0 + p.intent.individuality * 35.0
		if floor_cover and not urgent:
			accel_limit = 16.5 + p.intent.individuality * 2.0
			ramp = 124.0
		if floor_cover and not urgent and p.velocity.length()>1.4 and p.velocity.dot(desired)<0.:
			# Load the outside foot before accelerating into the return lane.
			accel_limit=21.
			ramp=180.
			response=.085
		if i==receiver and phase in ["RECEIVE","CPU_RECEIVE"] and not late_receive and not cpu_defense.physical_miss and clock_time>=scramble_ready[i]:
			var burst:=smoothstep(.65,2.1,arrival_distance)*(1.-smoothstep(.14,.32,phase_time))
			var redirect:=smoothstep(.6,2.4,arrival_distance)*(1.-smoothstep(-.25,.65,p.velocity.normalized().dot(desired.normalized())))
			burst=maxf(burst,.78*redirect)
			ramp*=1.+.52*burst
			accel_limit+=5.*burst
			response=lerpf(response,.041,burst)
		if rebound_support>=0 and team==possession and phase in ["RECEIVE","CPU_RECEIVE"] and not landing_active:
			if i!=receiver and i in [rebound_support,hitter] and player_recovery_seconds(i)<=.05:
				var cover_start:=1.-smoothstep(.10,.30,phase_time)
				ramp*=1.+.38*cover_start
				accel_limit+=3.*cover_start
		if preparing_setter and (i==releasing or early_p1_setter(i)):
			# Short penultimate strides need earlier braking. The ordinary
			# support ramp otherwise carries S past the reading position.
			ramp=360.
			desired=desired.limit_length(arrival_distance*5.)
		if preparing_hitter and p.d_approach:
			response=.091
			ramp=320.
		var wanted_accel: Vector3 = ((desired.limit_length(max_speed) - p.velocity) / response).limit_length(accel_limit)
		p.acceleration = wanted_accel if i == action_actor or (human_wall() and i in blockers) else p.acceleration.move_toward(wanted_accel, ramp * dt)
		# Limit the requested speed, not existing momentum. A player changing
		# from contact to cover used to lose several m/s in a single tick here.
		p.velocity = (p.velocity + p.acceleration * dt).limit_length(maxf(max_speed,p.velocity.length()))
		if desired.length() < 0.01 and p.velocity.length() < 0.10:
			p.velocity = Vector3.ZERO
			p.acceleration = Vector3.ZERO
		var safe_step: Vector3 = p.velocity * dt
		if i==action_actor and attack_run.flying(i):
			# Root travel belongs to gameplay, never to the visual skeleton.
			# The same collision checks below still protect the landing corridor.
			safe_step=attack_run.air_target-p.position
		for projection in 3:
			var bounded: Vector3 = p.position + safe_step
			bounded.x = clampf(bounded.x, -width_limit, width_limit)
			bounded.z = clampf(bounded.z, minimum_depth, depth_limit) if i < 6 else clampf(bounded.z, -depth_limit, -minimum_depth)
			var candidate:Vector3=bounded-p.position
			safe_step = collision_safe_step(i,candidate)
			# With no collision normal or boundary correction left there is
			# nothing new to project on the next two passes.
			if safe_step==candidate:break
		var endpoint: Vector3 = p.position + safe_step
		endpoint.x = clampf(endpoint.x, -width_limit, width_limit)
		endpoint.z = clampf(endpoint.z, minimum_depth, depth_limit) if i < 6 else clampf(endpoint.z, -depth_limit, -minimum_depth)
		safe_step = endpoint - p.position
		for other in range(team * 6, team * 6 + 6):
			if other != i and endpoint.distance_to(players[other].position) < Tactics.BODY_SPACE - 0.0001 and endpoint.distance_squared_to(players[other].position)<=p.position.distance_squared_to(players[other].position)+0.000001:
				# Animated landings can begin inside the standing clearance.
				# Permit a separating step; freezing even outward motion traps
				# both teammates forever in an overlap they cannot escape.
				safe_step = Vector3.ZERO
		p.position += safe_step
		if "--trace-defence" in OS.get_cmdline_user_args() and i==action_actor and action=="dive" and int(clock_time*120)%10==0:
			print("DIVE t=",clock_time," left=",flight_left," p=",p.position," target=",p.target," v=",p.velocity," desired=",desired," step=",safe_step," yaw=",p.rotation.y," goal_yaw=",p.dive_yaw," lock=",p.motion_lock)
		if safe_step.length() + 0.00001 < p.velocity.length() * dt:
			p.velocity = safe_step / maxf(dt, 0.00001)
			p.acceleration = Vector3.ZERO
		travel[i] += p.velocity.length() * dt
		if i != action_actor and not i in blockers and phase not in ["SERVE", "POINT", "LOOSE"]: support_travel[i] += p.velocity.length() * dt
		p.position.x = clampf(p.position.x, -width_limit, width_limit)
		p.position.z = clampf(p.position.z, minimum_depth, depth_limit) if i < 6 else clampf(p.position.z, -depth_limit, -minimum_depth)
		var facing := PI if team == 0 else 0.0
		if i==action_actor and action=="attack" and not attack_run.flying(i) and flight_left>0.42 and p.velocity.length()>1.25:
			facing=lerp_angle(facing,atan2(p.velocity.x,p.velocity.z),smoothstep(0.45,1.35,movement.length()))
		if i==action_actor and action=="dive": facing = p.dive_yaw
		if i==action_actor and action in ["set","fast_set"]: facing = p.setting_yaw
		if i==action_actor and action=="dump" and setter_second96>0:facing=p.setting_yaw
		if phase != "SERVE" and i != action_actor and not i in blockers:
			var look: Vector3 = ball_pos - p.position
			if phase == "POINT": look = Vector3(0, 0, side * 3.3) - p.position
			facing = atan2(look.x, look.z)
			if phase=="POINT" and p.velocity.length()>0.15 and movement.length()>0.18: facing=atan2(p.velocity.x,p.velocity.z)
			# Sprint facing the route, then open the shoulders to the ball on braking.
			var running_weight := smoothstep(2.25,3.6,p.velocity.length())*smoothstep(0.55,1.45,movement.length())
			facing = lerp_angle(facing,atan2(p.velocity.x,p.velocity.z),running_weight)
			if clock_time < p.intent.react_at: facing = p.rotation.y
		if attack_run.landing(i,clock_time) and i!=action_actor: facing=PI if team==0 else 0.0
		# A real first-tempo jumper prepares while S is still the action actor.
		# Turning back towards S's ball during takeoff invalidates the fixed
		# attack stance, even though the source arms are already in the air.
		if i==middle_decoy.index and middle_decoy.real_attack and phase in ["SET","CPU_SET"]:
			facing=PI if team==0 else 0.0
		var turn := wrapf(facing - p.rotation.y, -PI, PI)
		var turn_speed: float = (15.0 if action=="dive" else 7.0) if urgent else 3.1 + p.intent.individuality * 0.8
		p.rotation.y += clampf(turn * (8.0 if urgent else 5.0 + p.intent.individuality * 2.0), -turn_speed, turn_speed) * dt
		p.tracking_contact = i == action_actor or i in blockers or preparing_hitter
		p.look_target = Vector3(0, 1.7, side * 3.3) if phase == "POINT" else ball_pos
		p.ready_stance = (team == possession and phase in ["RECEIVE", "CPU_RECEIVE"] and (zone >= 3 or i == receiver)) or (team != possession and phase in ["ATTACK", "CPU_ATTACK"])
		p.block_ready_stance = team != possession and zone < 3 and absf(p.target.z)<2.0 and phase in ["RECEIVE", "CPU_RECEIVE", "SET", "CPU_SET", "ATTACK", "CPU_ATTACK"]
		if phase == "SERVE":
			var receiving_role:=Tactics.role_for(self,i)
			p.ready_stance=team!=server and (receiving_role.begins_with("OH") or receiving_role=="L")
		# Wings waiting to approach and setters waiting to penetrate stand tall;
		# only passers and floor defenders stay in the low defensive posture.
		if floor_cover and not p.block_ready_stance:
			p.ready_stance = true
		p.relaxed_stance = not p.ready_stance and i != action_actor and not i in blockers
		p.post_point=phase=="POINT"
		p.point_gesture_age = phase_time - .10 - float(posmod(i+3,6))*.09
		var prepare:=false
		if i==action_actor:
			var lead:float=(1.12 if fast_set else 1.55) if action=="attack" else .38
			lead+=p.intent.individuality*.055+(.04 if p.visual_context=="emergency" else 0.)
			prepare=flight_left<p.preparation_lead(action,lead) or (i==setter and setter_disguise and action=="dump")
			if phase in ["RECEIVE","CPU_RECEIVE"] and cpu_team(possession) and cpu_defense.physical_miss:
				prepare=false
			if prepare and action=="receive":
				# The late input window outlives the original interception.
				# Let the pass finish once. A later dive uses its own clock.
				var waiting:bool=phase in ["RECEIVE","CPU_RECEIVE"] and (clock_time<scramble_ready[i] or (flight_left<=0. and not armed))
				prepare=not waiting and p.pass_due(flight_target,flight_left,shot_serial)
		p.locomotion(p.velocity.length(),dt,prepare and action=="receive")
		# The first-tempo controller below shares one contact clock across
		# SET and ATTACK, so its takeoff can precede the setter's touch
		# without restarting the jump or entering recovery before the hit.
		if block_pose_locked(i):
			p.reach_action = "block"
			p.reach_target = Vector3(p.contact_world("block").x,3.08,side*0.035)
			p.reach_weight = 1.0
		if prepare:
			p.prepare_contact(action, maxf(0, flight_left - dt))
			p.reach_action = action
			p.reach_target = flight_target
			p.reach_weight = 1.0 - smoothstep(0.04, 0.22, flight_left)
		p.hand_adjust = block_hand if team == 0 and clock_time - block_time < 0.7 else 0
		traffic_footprints[i] = compute_footprint_points(i)
		if p.velocity.length() > 1.8 and p.step_cooldown <= 0 and not self_test:
			if match_audio: match_audio.movement(p.position, p.velocity.length(), p.velocity.x)
			p.step_cooldown = 0.32 + float(i % 3) * 0.025
	if not legend_controls(middle_decoy.index):
		middle_decoy.prepare_real(self,dt)
		middle_decoy.try_jump(self)
	middle_read100.update(self)
	for team in 2:
		for a in range(team * 6, team * 6 + 6):
			for b in range(a + 1, team * 6 + 6):
				var distance: float = players[a].position.distance_to(players[b].position)
				minimum_player_gap = minf(minimum_player_gap, distance)
				if a in blockers and b in blockers: minimum_block_gap = minf(minimum_block_gap, distance)
	traffic_footprints.clear()

func advance_serve_body(dt: float) -> void:
	var player = players[serve_motion_player]
	var clip = player.clips[serve_motion_action]
	# Hold the root at the exact strike frame until the toss resolves.
	var limit:float=clip.contact_time if toss_active else clip.duration
	serve_motion_time = minf(limit, serve_motion_time + dt * 1.15)
	var previous: Vector3 = player.position
	var destination: Vector3 = serve_motion_origin + Basis(Vector3.UP, serve_motion_yaw) * (player.action_root_motion(serve_motion_action, serve_motion_time) - player.action_root_motion(serve_motion_action, serve_motion_start_time))
	player.position += collision_safe_step(serve_motion_player, destination - player.position)
	player.rotation.y = serve_motion_yaw
	player.velocity = (player.position - previous) / maxf(dt, 0.00001)
	player.acceleration = Vector3.ZERO
	player.target = player.position
	player.animation_time = serve_motion_time
	player.contact_scheduled = true
	travel[serve_motion_player] += player.position.distance_to(previous)
	if serve_motion_time >= clip.duration - 0.001:
		serve_motion_active = false
		player.contact_scheduled = false
		player.motion_lock = 0

func advance_dive_body(index: int, dt: float, exit_target:Vector3=Vector3.INF) -> void:
	var player = players[index]
	var motion: Dictionary = dive_motions[index]
	var action: String = motion.action
	var clip = player.clips[action]
	var shortened: bool=player.variant_names.get(action,"") in ["dive_slide77","dive_slide_right77","defense_miss77","defense_miss_right77","dive_roll80","dive_roll_right80","dive_libero_side","dive_libero_side_right","dive_libero_slide","dive_lateral","dive_lateral_right","dive_brake","dive_guard_slide","dive_guard_side","dive_guard_side_right","dive_guard_roll","dive_guard_roll_right"]
	var finish: float=minf(clip.duration,clip.recovery_end+.08) if shortened else clip.duration
	motion.elapsed += dt
	var flow = preload("res://src/defense_flow.gd")
	var boost: float = flow.rise_boost(player.variant_names.get(action,""))
	var clock: float = motion.start_time + motion.elapsed * 1.15
	motion.source_time = minf(finish, flow.rise_time(clock, clip.contact_time, boost))
	if not motion.get("committed",true):
		if motion.source_time<0:
			# Walk/run into the plant while the ball is still too far away
			# for the source prefix. Never play an entire save, then rewind it
			# to contact when a slow shank finally reaches the hands.
			var root_delta: Vector3=Basis(Vector3.UP,motion.yaw)*(player.action_root_motion(action,clip.contact_time)-player.action_root_motion(action,0))
			var plant: Vector3=motion.stance-root_delta
			var delta: Vector3=plant-player.position; delta.y=0
			var before_velocity: Vector3=player.velocity
			player.velocity=flow.chase_velocity(before_velocity, delta, motion.source_time, dt)
			var step: Vector3=collision_safe_step(index,player.velocity*dt)
			player.position+=step; player.velocity=step/maxf(dt,.00001)
			player.acceleration=(player.velocity-before_velocity)/maxf(dt,.00001)
			travel[index]+=step.length()
			player.rotation.y=lerp_angle(player.rotation.y,motion.yaw,1-exp(-8*dt))
			player.target=plant; player.contact_scheduled=false
			player.ready_stance=true
			player.relaxed_stance=false
			player.block_ready_stance=false
			player.defense_flow.load_target=.85
			player.defense_flow.chasing=true
			player.look_target=ball_pos
			player.locomotion(player.velocity.length(),dt)
			return
		var previous_time: float=motion.source_time-dt*1.15
		motion.origin=player.position; motion.initial_yaw=player.rotation.y
		motion.start_time=previous_time; motion.elapsed=dt
		motion.duration=(clip.contact_time-previous_time)/1.15
		motion.committed=true
		player.prepare_contact(action,maxf(0,motion.duration-dt))
	var basis := Basis(Vector3.UP, motion.yaw)
	var start_root: Vector3 = player.action_root_motion(action, motion.start_time)
	var source_delta: Vector3 = basis * (player.action_root_motion(action, motion.source_time) - start_root)
	var contact_delta: Vector3 = basis * (player.action_root_motion(action, clip.contact_time) - start_root)
	var correction: Vector3 = motion.stance - motion.origin - contact_delta
	var progress: float = clampf(motion.elapsed / maxf(0.001, motion.duration), 0, 1)
	var destination: Vector3 = motion.origin + source_delta + correction * smoothstep(0, 1, progress)
	var remaining:float=flow.remaining(clock,finish,clip.contact_time,boost)
	var rising:bool=exit_target.is_finite() and remaining<.265 and motion.source_time>clip.contact_time+.25 and phase!="POINT"
	if rising:
		# Spend the end of the rise pushing over the supporting shoe. Retain
		# the floor slide and integrate the first step, including reversals.
		var step_dir:=exit_target-destination
		step_dir.y=0.
		var u:=1.-remaining/.265
		var carry:Vector3=motion.get("exit_step",Vector3.ZERO)
		carry+=step_dir.limit_length(1.)*(1.85*u*u*dt)
		motion.exit_step=carry
		destination+=carry
	destination.z = maxf(0.25, destination.z) if index < 6 else minf(-0.25, destination.z)
	var previous: Vector3 = player.position
	# A blocked source must not bank root travel and teleport through it when
	# the teammate clears. Keep the existing dive-speed limit through the rise.
	player.position += collision_safe_step(index, (destination - player.position).limit_length(7.2*dt))
	player.velocity = (player.position - previous) / maxf(dt, 0.00001)
	player.acceleration = Vector3.ZERO
	player.target = exit_target if rising else motion.stance
	player.rotation.y = lerp_angle(motion.initial_yaw, motion.yaw, smoothstep(0, minf(0.18,motion.duration), motion.elapsed))
	if rising:
		var step:Vector3=motion.exit_step
		var steer:=wrapf(atan2(step.x,step.z)-motion.yaw,-PI,PI)
		player.rotation.y+=clampf(steer,-.61,.61)*smoothstep(.0,.145,step.length())
	player.animation_time = motion.source_time
	player.contact_scheduled = true
	player.motion_lock = remaining
	travel[index] += player.position.distance_to(previous)
	if motion.source_time >= finish - 0.001:
		dive_motions.erase(index)
		player.motion_lock = 0
		player.contact_scheduled = false

func collision_safe_step(index: int, movement: Vector3) -> Vector3:
	var origins := footprint_points(index)
	var allowed := 1.0
	var original_length := movement.length()
	# First find a sliding direction. Re-projecting against a second neighbour
	# can reintroduce a collision with the first, so sweep only AFTER this pass.
	for iteration in 3:
		var before:=movement
		for j in range(int(index / 6) * 6, int(index / 6) * 6 + 6):
			if j == index: continue
			var clearance := pair_clearance(index,j)
			for origin in origins:
				for obstacle in footprint_points(j):
					var delta: Vector3 = origin - obstacle
					delta.y = 0
					if delta.length() < clearance + 0.04 and delta.length() > 0.001:
						var normal := delta.normalized()
						var inward := movement.dot(normal)
						if inward < 0: movement -= normal * inward
		if movement==before:break
	for j in range(int(index / 6) * 6, int(index / 6) * 6 + 6):
		if j == index: continue
		var clearance := pair_clearance(index,j)
		for origin in origins:
			for obstacle in footprint_points(j):
				var delta: Vector3 = origin - obstacle
				delta.y = 0
				var approaching := delta.dot(movement)
				if approaching >= 0 or movement.length_squared() < 0.0000001: continue
				var c := delta.length_squared() - clearance * clearance
				if c < 0:
					allowed = 0
					continue
				var discriminant := approaching * approaching - movement.length_squared() * c
				if discriminant >= 0:
					var t := (-approaching - sqrt(discriminant)) / movement.length_squared()
					if t >= 0 and t < allowed: allowed = maxf(0, t - 0.001)
	if allowed < 1.0 or movement.length() + 0.00001 < original_length: collision_stops += 1
	return movement * allowed

func pair_clearance(index: int, other: int) -> float:
	return Tactics.BODY_SPACE if index in traffic_blockers and other in traffic_blockers else 0.98

func footprint_points(index: int) -> Array[Vector3]:
	if traffic_footprints.size() == 12: return traffic_footprints[index]
	return compute_footprint_points(index)

func compute_footprint_points(index: int) -> Array[Vector3]:
	var player = players[index]
	var result: Array[Vector3] = [player.position]
	if not player.looping and player.clips.has(player.clip_name) and player.clip_name in ["receive","recovery"]:
		if player.animation_time<player.clips[player.clip_name].contact_time+0.3:
			var hands: Vector3=player.contact_local(player.clip_name)
			hands.y=0
			result.append(player.position+Basis(Vector3.UP,player.rotation.y)*hands*0.4)
	if dive_motions.has(index):
		var motion: Dictionary = dive_motions[index]
		var clip = player.clips[motion.action]
		if motion.source_time>clip.contact_time+0.08 and motion.source_time<clip.recovery_end-0.65:
			# A player lying on the floor occupies the torso and legs, not just
			# the upright root circle. Teammates must run around the prone body.
			var forward := Vector3(sin(player.rotation.y),0,cos(player.rotation.y))
			result.append(player.position+forward*0.9)
			result.append(player.position-forward*0.6)
	return result

func avoid_teammates(index: int, desired: Vector3, route: Vector3, max_speed: float) -> Vector3:
	if route.length() < 0.20: return desired
	var contact_actor := receiver if phase in ["RECEIVE","CPU_RECEIVE"] else (setter if phase in ["SET","CPU_SET"] else hitter)
	var forward := route.normalized()
	var tangent := Vector3(forward.z, 0, -forward.x)
	var lookahead := minf(route.length()+0.35, 3.0)
	for j in range(int(index / 6) * 6, int(index / 6) * 6 + 6):
		if j == index: continue
		if index in traffic_blockers and j in traffic_blockers:
			# Closing neighbours preserve their net lane. After a rotation the
			# actual middle may still be outside a pin: allow an ordinary safe
			# passing read until their physical and tactical orders agree.
			if not human_wall() or (players[index].position.x-players[j].position.x)*(blocking_target(index,int(index/6)).x-blocking_target(j,int(j/6)).x)>=0: continue
		var other_velocity: Vector3=movement_snapshot[j].velocity if movement_snapshot.size()==12 else players[j].velocity
		var closing:=desired-other_velocity
		var key := str(index) + ":" + str(j)
		var threat := 0.0
		var passing_lateral := 0.0
		# Read the entire current footprint: the root alone misses the torso
		# of a prone libero, precisely where the final setting steps must pass.
		for obstacle in footprint_points(j):
			var relative: Vector3 = obstacle - players[index].position
			relative.y = 0
			if index == contact_actor and court_shape.recovery_bypass.has(index):
				var nearest := Geometry3D.get_closest_point_to_segment(obstacle,players[index].position,players[index].position+route)
				if nearest.distance_to(obstacle) > 1.08: continue
			var meeting:=clampf(relative.dot(closing)/maxf(0.001,closing.length_squared()),0,0.55)
			var predicted_gap: float=(relative-closing*meeting).length()
			var ahead := relative.dot(forward)
			var lateral := relative.dot(tangent)
			if ahead < -0.25 or ahead > lookahead or (absf(lateral)>1.35 and predicted_gap>1.35): continue
			var sample_threat := clampf((1.0-absf(lateral)/1.35)*(1.0-maxf(0,ahead)/3.0),0,1)
			if meeting>0.01: sample_threat=maxf(sample_threat,clampf(1.0-predicted_gap/1.35,0,1)*(1.0-meeting/0.75))
			if sample_threat > threat:
				threat = sample_threat
				passing_lateral = lateral
		if threat <= 0:
			passing_sides.erase(key)
			continue
		if not passing_sides.has(key): passing_sides[key] = -1.0 if passing_lateral > 0.08 else 1.0
		# Read the impending meeting before touching the collision guard.
		# Ease the forward pace and take a small stable side step, instead of
		# arriving at full speed and having the root stopped by another body.
		desired-=forward*maxf(0,desired.dot(forward))*threat*(0.20 if index==contact_actor else 0.55)
		desired+=tangent*float(passing_sides[key])*max_speed*threat*0.55
	return desired.limit_length(max_speed)

func tactical_target(index: int, _zone: int, team: int, _side: float) -> Vector3:
	return RallyAI.target(self,index,team)

func demo_input() -> void:
	if phase == "SERVE" and server == 0:
		if phase_time > 0.45 and not toss_active and not charging:
			press_action("alternate" if int(clock_time) % 2 == 0 else "action")
		if charging and current_charge() >= 0.85: release_action()
	if phase == "RECEIVE" and not armed and ball_pos.distance_to(players[receiver].contact_world("receive"))<4.5: press_action()
	if phase == "SET" and not armed:
		press_action("alternate" if planned_fast else "action")
	if phase == "ATTACK" and not armed:
		if not charging and flight_left <= 0.55: press_action()
		if charging and (current_charge() >= 0.65 or flight_left <= 0.01): release_action()
	if phase == "CPU_ATTACK":
		block_count = Timing.blockers(true, fast_set, set_quality, committed_destination == 3)
		if flight_left < 0.22 and not block_commanded:
			press_action()
			block_quality = 0.9

func run_tests() -> void:
	for source_name in preload("res://src/psa_animation_library.gd").CLIPS:
		assert(clips.has(source_name), "Every original source animation must load")
	var button := InputEventJoypadButton.new()
	button.device = 9
	button.button_index = JOY_BUTTON_A
	button.pressed = true
	assert(InputMap.event_is_action(button, "action"), "Xbox A / PS Cross must map across controller IDs")
	button.button_index = JOY_BUTTON_X
	assert(InputMap.event_is_action(button, "alternate"))
	button.button_index = JOY_BUTTON_B
	assert(InputMap.event_is_action(button, "dump"))
	var key := InputEventKey.new()
	key.physical_keycode = KEY_SPACE
	key.pressed = true
	assert(InputMap.event_is_action(key, "action"))
	var inspect_pose: Array[Transform3D] = clips.idle.pose(0.0, true)
	for bone in ["Hips", "Head", "LeftArm", "LeftForeArm", "LeftHand", "LeftUpLeg", "LeftLeg", "LeftFoot"]:
		var idx: int = clips.idle.names.find(bone)
		print("POSE ", bone, " index=", idx, " p=", inspect_pose[idx].origin if idx >= 0 else Vector3.ZERO)
	for clip in clips.values():
		assert(clip.frames > 0 and clip.names.size() == 145)
		var pose: Array[Transform3D] = clip.pose(clip.duration * 0.5, false)
		for transform in pose:
			assert(transform.origin.is_finite() and transform.basis.is_finite())
	assert(inspect_pose[clips.idle.names.find("Head")].origin.z > 100)
	assert(inspect_pose[clips.idle.names.find("LeftFoot")].origin.z < 35)
	assert(models.size() == 6 and models.body.triangle_count > 1000)
	assert(is_equal_approx(Timing.precision(0), 1.0))
	assert(is_equal_approx(Timing.precision(1), 0.7))
	assert(is_equal_approx(Timing.precision(0.5), 1.0))
	assert(is_equal_approx(Timing.precision(0.9), 0.8))
	assert(Timing.blockers(true, false, 1, false) == 2)
	assert(Timing.blockers(false, true, 1, false) == 1)
	assert(Timing.blockers(true, false, 0.8, false) == 2)
	assert(Timing.blockers(false, false, 1, true) == 1)
	assert(timing.quality(0) > timing.quality(0.3))
	assert(timing.quality(0.8) == 0, "Early presses must never become perfect again")
	assert(timing.quality(0.20) < timing.quality(0.08))
	assert(timing.quality(-0.03) > timing.quality(-0.09))
	for direction in 4:
		var normal_time := 0.0
		for quick in [false, true]:
			for player in players: player.play("idle",1,true)
			touches = [0, 0]
			rotations = [0, 0]
			possession = 0
			phase = "SET"
			setter = 5
			ball_pos = Vector3(0, contact_height("fast_set" if quick else "set"), 1.5)
			armed = true
			input_quality = 1.0
			pass_quality = 1.0
			fast_set = quick
			set_dir = direction
			plan_attack(direction, quick)
			players[setter].rotation.y = players[setter].setting_yaw
			players[setter].position = players[setter].stance_for_contact("fast_set" if quick else "set", ball_pos)
			var landing := RallyAI.attack_contact(self,direction,planned_hitter,ball_pos)
			landing.y = contact_height("attack")
			players[planned_hitter].position = players[planned_hitter].stance_for_contact("attack", landing)
			set_ball()
			assert(phase == "ATTACK")
			assert(flight_target.distance_to(landing) < 0.01)
			if quick: assert(flight_left < normal_time)
			else: normal_time = flight_left
			if direction == 3: assert(flight_target.z > 3.0)
	# Exercise contextual inputs and the actual serve fault/scoring branch.
	phase = "RECEIVE"
	armed = false
	flight_left = 0.02
	receive_deadline = clock_time + flight_left
	players[receiver].position = players[receiver].stance_for_contact("receive",ball_pos)
	press_action()
	assert(armed and input_quality > 0.9)
	test_charge_and_context_controls()
	test_manual_reception()
	test_bounce_and_animation()
	test_tactical_spacing()
	test_planned_attacks_and_jump_lifecycle()
	test_reference_cases()
	scores = [0, 0]
	rotations = [0, 0]
	server = 0
	test_points = 0
	test_contacts = 0
	test_rallies = 0
	max_rally = 0
	max_contact_gap = 0
	minimum_player_gap = INF
	minimum_block_gap = INF
	collision_stops = 0
	contact_log.clear()
	play_log.clear()
	block_jump_log.clear()
	support_travel.fill(0)
	clock_time = 0
	attack_serial = 0
	shot_serial = 0
	rally_serial = 0
	last_shots = [-1,-1]
	last_ai_direction = -1
	rally_events.clear()
	rng.seed = 194260
	reset_rally()
	print("SELF TEST PASS: source meshes, four set zones, contextual Cross/Square/Circle, charge and real fault flights, arrival accuracy, block formations")

func test_reference_cases() -> void:
	server = 0
	rotations = [0,0]
	reset_rally()
	started = true
	demo = false
	possession = 0
	receiver = 4
	incoming_kind = "soft"
	incoming_power = 0.1
	set_phase("RECEIVE")
	armed = true
	input_quality = 0.24
	ball_pos = Vector3(0,contact_height("receive"),5.2)
	players[receiver].position = players[receiver].stance_for_contact("receive",ball_pos)
	receive_ball()
	assert(phase=="SET" and out_of_system<0 and setter_action=="receive")
	ball_pos = flight_target
	players[setter].position = players[setter].stance_for_contact("receive",ball_pos)
	armed = true
	input_quality = pass_quality
	set_ball()
	assert(phase=="ATTACK" and hitter_action=="receive" and block_count==0)
	ball_pos = flight_target
	players[hitter].position = players[hitter].stance_for_contact("receive",ball_pos)
	armed = true
	input_quality = 1
	charge = 0.1
	attack_ball()
	assert(phase=="CPU_RECEIVE" and incoming_kind=="free")
	# An overpass can be attacked on the first team touch, before a set.
	reset_rally()
	possession = 0
	last_touch = 0
	ball_pos = Vector3(0,contact_height("receive"),3.5)
	incoming_kind = "overpass"
	incoming_power = 0.1
	send_to_court(0,Vector3(0,0.105,-2.0),1.15)
	assert(phase=="CPU_ATTACK" and touches[1]==0 and Tactics.front(hitter,rotations[1]))
	# The tape can keep a ball alive on the opposite side, without a point.
	reset_rally()
	set_phase("CPU_RECEIVE")
	possession = 1
	last_touch = 0
	incoming_kind = "spike"
	ball_pos = Vector3(0,2.48,0.12)
	ball_vel = Vector3(0,0,-15)
	flight_spin = Vector3.ZERO
	flight_gravity = G
	flight_left = 0.3
	airborne = true
	var before_score := scores.duplicate()
	var before_net := net_contacts
	step(1.0/60.0)
	assert(net_contacts==before_net+1 and scores==before_score and ball_vel.z<0)
	assert(phase in ["CPU_RECEIVE","LOOSE"])
	# A fourth touch must finish once; callers cannot overwrite POINT.
	reset_rally()
	possession = 0
	receiver = 4
	set_phase("RECEIVE")
	armed = true
	input_quality = 1
	touches[0] = 3
	ball_pos = Vector3(0,contact_height("receive"),5.2)
	players[receiver].position = players[receiver].stance_for_contact("receive",ball_pos)
	var before: int = scores[1]
	receive_ball()
	assert(phase=="POINT" and scores[1]==before+1)
	for frame in 60: step(1.0/120.0)
	assert(phase=="POINT" and scores[1]==before+1)
	print("REFERENCE CASES PASS: out-of-system bump set / legal free third ball / first-touch overpass attack / live tape / exactly one point on fourth touch")

func test_planned_attacks_and_jump_lifecycle() -> void:
	var plays := 0
	for team in 2:
		for rotation in 6:
			for direction in 4:
				rotations = [rotation, rotation]
				server = team
				reset_rally()
				possession = team
				setter = team * 6 + 5
				players[setter].play("idle",1,true)
				phase = "SET" if team == 0 else "CPU_SET"
				fast_set = false
				pass_quality = 1
				armed = true
				input_quality = 1
				ball_pos = Tactics.world(team, 1.15, 1.5)
				ball_pos.y = contact_height("set")
				plan_attack(direction, false)
				players[setter].rotation.y = players[setter].setting_yaw
				players[setter].position = players[setter].stance_for_contact("set", ball_pos)
				var committed := planned_hitter
				set_ball()
				assert(hitter == committed and destination == direction)
				assert(hitter == Tactics.attacker_for(self,team,direction,setter))
				assert(not Tactics.libero(hitter, rotation, team == server))
				assert(absf(flight_target.x - RallyAI.attack_contact(self,direction,hitter,ball_pos).x) < 0.81)
				if not Tactics.front(hitter, rotation): assert(absf(flight_target.z) > 3.0)
				var predicted := BallFlight.advance(ball_pos, ball_vel, flight_spin, flight_left,flight_gravity)
				assert(predicted[0].distance_to(flight_target) < 0.01, "Spin-aware prediction must meet the planned hitter")
				plays += 1
	rotations = [0, 0]
	server = 0
	reset_rally()
	possession = 0
	phase = "ATTACK"
	block_count = 2
	block_anchor = 0
	blocking_team = 1
	attack_serial += 1
	var active := blocking_players(1)
	var before := block_jump_log.size()
	for i in active:
		players[i].position = blocking_target(i, 1)
		assert(request_block_jump(i, 0.12))
		assert(not request_block_jump(i, 0.12))
	phase = "CPU_RECEIVE"
	receiver = 9
	flight_target = Vector3(0, contact_height("receive"), -6)
	for frame in 90:
		flight_left = 0.42 - frame / 120.0
		clock_time += 1.0 / 120.0
		move_players(1.0 / 120.0)
		for i in active:
			var prior: float = players[i].animation_time
			players[i].tick(1.0 / 120.0, false, false)
			if players[i].clip_name == "block": assert(players[i].animation_time >= prior)
			assert(not request_block_jump(i, 0.12), "Next receive deadline must not restart the block")
	assert(block_jump_log.size() - before == active.size())
	for fps in [30,60,120]:
		var origin := Vector3(1,3.2,1)
		var target := Vector3(-2,1.2,-6)
		var spin := Vector3(-20,3,1)
		var velocity := BallFlight.velocity_to(origin, target, 0.8, spin)
		for frame in int(0.8 * fps):
			var state := BallFlight.advance(origin, velocity, spin, 1.0 / fps)
			origin = state[0]
			velocity = state[1]
		assert(origin.distance_to(target) < 0.01)
	# A real net collision changes motion, rather than freezing/scoring the ball.
	server = 0
	reset_rally()
	phase = "CPU_RECEIVE"
	possession = 1
	last_touch = 0
	test_rallies = 0
	ball_pos = Vector3(0, 1.6, 0.12)
	ball_vel = Vector3(0, 0, -15)
	flight_spin = Vector3.ZERO
	flight_left = 0.3
	airborne = true
	var before_net := net_contacts
	var prior_score := scores.duplicate()
	step(1.0 / 60.0)
	assert(net_contacts == before_net + 1 and phase in ["LOOSE","RECEIVE","CPU_RECEIVE"])
	assert(ball_vel.z > 0 and scores == prior_score)
	# Exercise collision against the actual animated hands, with no ball snap.
	reset_rally()
	phase = "ATTACK"
	possession = 0
	last_touch = 0
	block_anchor = 0
	block_count = 1
	blocking_team = 1
	attack_serial += 1
	var blocker: int = blocking_players(1)[0]
	players[blocker].position = blocking_target(blocker, 1)
	assert(request_block_jump(blocker, 0))
	ball_pos = (players[blocker].current_hand(true) + players[blocker].current_hand(false)) * 0.5
	var hit_position := ball_pos
	ball_vel = Vector3(0, -1, -15)
	flight_spin = Vector3(-15, 0, 0)
	block_time = clock_time - 0.2
	block_quality = 0.7
	try_block()
	assert(last_touch == 1 and ball_vel.z > 0 and ball_pos.distance_to(hit_position) < 0.0001)
	assert(flight_spin.is_finite() and flight_target.is_finite())
	print("PLAY LIFECYCLE PASS: ", plays, " role-specific planned sets / one takeoff per attack / no animation rewind after dig / shared spin prediction 30,60,120 Hz")
	print("BALL COLLISION PASS: real animated hands / deterministic rebound / spin transfer / net deflection without premature score")

func test_tactical_spacing() -> void:
	var previous_demo := demo
	demo=true # Exercise automatic one-, two- and three-man formations here.
	var scenarios := 0
	var smallest := INF
	for team in 2:
		for rotation in 6:
			rotations = [rotation, rotation]
			assert(Tactics.slot(server_index(team), rotation) == 3)
			assert(Tactics.slot(team * 6 + 5, rotation) == posmod(Tactics.INITIAL_SLOTS[5] + rotation, 6))
			var front_count := 0
			for i in range(team * 6, team * 6 + 6):
				if Tactics.front(i, rotation): front_count += 1
				assert(Tactics.serve_position(i, team, rotation).distance_to(Tactics.serve_position(i % 6 + (1 - team) * 6, 1 - team, rotation) * -1) < 0.001)
			assert(front_count == 3)
			for direction in 4:
				var attacker := Tactics.attacker(team, rotation, direction, team * 6 + 5)
				assert(attacker >= 0 and not Tactics.libero(attacker, rotation, false))
				if direction < 2: assert(Tactics.front(attacker, rotation))
				if direction == 3: assert(not Tactics.front(attacker, rotation))
			for attack_x in [-4.3, 0.0, 4.3]:
				for count in [1, 2, 3]:
					server = 1 - team
					reset_rally()
					possession = 1 - team
					set_phase("ATTACK" if possession == 0 else "CPU_ATTACK")
					destination = 0
					hitter = Tactics.attacker(possession, rotation, 0, possession * 6 + 5)
					flight_target = Vector3(attack_x, contact_height("attack"), -1.05 if team == 0 else 1.05)
					block_anchor = attack_x
					block_count = count
					blocking_team = team
					var active := blocking_players(team)
					assert(active.size() == count)
					for i in active:
						assert(Tactics.front(i, rotation) and not Tactics.libero(i, rotation, team == server))
						for j in active:
							if j != i: assert(blocking_target(i, team).distance_to(blocking_target(j, team)) > 0.89)
					for frame in 150:
						flight_left = maxf(0.01, 1.25 - frame / 120.0)
						move_players(1.0 / 120.0)
						for a in active:
							for b in active:
								if a == b: continue
								var distance: float = players[a].position.distance_to(players[b].position)
								smallest = minf(smallest, distance)
								assert(distance >= 0.775, "Blockers must never intersect while travelling or jumping")
					scenarios += 1
	print("TACTICS PASS: ", scenarios, " blocking scenarios / six rotations / both teams / minimum blocker spacing=", smallest, " / stable setter, legal attackers, mirrored zones")
	demo=previous_demo

func send_test_button(button: int, pressed: bool = true) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 9
	event.button_index = button
	event.pressed = pressed
	_unhandled_input(event)

func test_charge_and_context_controls() -> void:
	started = true
	demo = false
	paused = false
	server = 0
	reset_rally()
	var serving: int = server_index(0)
	var original: Vector3 = players[serving].position
	Input.action_press("down")
	for frame in 120: step(1.0 / 120.0)
	Input.action_release("down")
	assert(players[serving].position.distance_to(original) < 0.01 and aim.y > 0.9 and set_dir == 3, "Left-direction controls aim without moving the server")
	Input.action_press("up")
	step(1.0 / 120.0)
	Input.action_release("up")
	assert(aim.y < -0.9 and set_dir == 1 and players[serving].position.distance_to(original) < 0.01)
	for fps in [30, 60, 120]:
		for button in [JOY_BUTTON_A, JOY_BUTTON_X]:
			reset_rally()
			send_test_button(button)
			assert(charging and not toss_active)
			assert(serve_type == (1 if button == JOY_BUTTON_A else 0))
			var before: Array = scores.duplicate()
			for frame in int(2.0 * fps): step(1.0 / fps)
			assert(phase == "SERVE" and charging and current_charge() > 1.8)
			assert(scores == before, "Holding beyond max must not end the point or stop the bar")
			# Test the exact max with the actual release event.
			charge_start = clock_time - Timing.SERVE_CHARGE_SECONDS
			send_test_button(button, false)
			assert(toss_active and not charging and is_equal_approx(serve_power, 1.0))
			var serve_start: Vector3 = players[server_index(0)].position
			for frame in int(5.0 * fps):
				step(1.0 / fps)
				if phase != "SERVE": break
			assert(phase == "CPU_RECEIVE" and last_serve_fault.is_empty(), "Both max-power serve animations must contact the ball")
			assert(players[server_index(0)].position.distance_to(serve_start) > 0.4, "Jump and float serve must advance their actor with the source steps")
	# Guaranteed excess risk still travels physically and scores only on landing.
	var faults: Dictionary = {}
	for attempt in 12:
		server = 0
		reset_rally()
		send_test_button(JOY_BUTTON_A)
		charge_start = clock_time - Timing.SERVE_CHARGE_SECONDS * 1.5
		send_test_button(JOY_BUTTON_A, false)
		var before: int = scores[1]
		for frame in 600:
			step(1.0 / 120.0)
			if phase != "SERVE": break
		assert(not last_serve_fault.is_empty() and scores[1] == before)
		faults[last_serve_fault] = true
		for frame in 240:
			step(1.0 / 120.0)
			if phase == "POINT": break
		assert(phase == "POINT" and scores[1] == before + 1)
	assert(faults.has("NET") and faults.has("OUT"))
	assert(Timing.serve_risk(1.0) == 0 and Timing.serve_risk(1.1) < Timing.serve_risk(1.3))
	# Normal, quick and second ball use the real contextual buttons.
	for button in [JOY_BUTTON_A, JOY_BUTTON_X, JOY_BUTTON_B]:
		for direction in 4:
			reset_rally()
			possession = 0
			setter = 5
			pass_quality = 1.0
			set_dir = direction
			set_phase("SET")
			var action := "dump" if button == JOY_BUTTON_B else ("fast_set" if button == JOY_BUTTON_X else "set")
			var target := Vector3(0, contact_height(action), 1.5)
			players[setter].position = players[setter].stance_for_contact(action, target)
			ball_pos = Vector3(0, contact_height("receive"), 5.2)
			launch(target, 1.0)
			plan_attack(direction, button == JOY_BUTTON_X)
			var hit_target := RallyAI.attack_contact(self,direction,planned_hitter,target)
			hit_target.y = contact_height("attack")
			players[planned_hitter].position = players[planned_hitter].stance_for_contact("attack", hit_target)
			send_test_button(button)
			assert(armed and setter_dump == (button == JOY_BUTTON_B))
			for frame in 160:
				step(1.0 / 120.0)
				if phase != "SET": break
			assert(phase == ("CPU_RECEIVE" if button == JOY_BUTTON_B else "ATTACK"), "Every set command must complete its intended real contact")
			if button != JOY_BUTTON_B:
				assert(destination == direction and fast_set == (button == JOY_BUTTON_X))
	# Attack tap, 90%, 100%, and overcharge: no extra release-timing penalty.
	for requested in [0.02, 0.9, 1.0, 1.2, -1.0]:
		reset_rally()
		possession = 0
		hitter = 0
		set_phase("ATTACK")
		var target := Vector3(-3.4, contact_height("attack"), 1.05)
		players[hitter].position = players[hitter].stance_for_contact("attack", target)
		ball_pos = Vector3(0,contact_height("set"),1.5)
		aim = Vector2(-1,-1).normalized()
		launch(target, 1.3)
		send_test_button(JOY_BUTTON_A)
		send_test_button(JOY_BUTTON_X, false)
		assert(charging, "Releasing Square must not end a Cross charge")
		if requested >= 0:
			charge_start = clock_time - requested * Timing.ATTACK_CHARGE_SECONDS
			send_test_button(JOY_BUTTON_A, false)
			assert(armed and is_equal_approx(charge, requested) and input_quality == 1)
		for frame in 160:
			step(1.0 / 120.0)
			if phase != "ATTACK": break
		assert(is_equal_approx(last_power, requested) if requested >= 0 else last_power > 1.0, "Still-held attack must use the real charge at contact")
		if requested > 1 or requested < 0:
			assert(phase == "LOOSE" and absf(flight_target.z) > 9.105)
		else:
			assert(phase == "CPU_RECEIVE" and is_equal_approx(last_precision, Timing.precision(requested)))
			if requested < 0.1:
				var landing := BallFlight.intercept(ball_pos, ball_vel, flight_spin, 0.105,flight_gravity)
				assert(landing.point.distance_to(Vector3(-3.85,0.105,-8)) < 0.03, "A tap must land at the selected corner")
	# The auxiliary blocker is continuously directed by the stick, with safe slots.
	reset_rally()
	set_phase("CPU_ATTACK")
	possession = 1
	attack_serial += 1
	block_count = 2
	block_anchor = -3.4
	manual_wall.right_joined=true
	var active := blocking_players(0)
	block_helper_x = 3.4
	var right := blocking_target(active[1],0)
	block_helper_x = -3.4
	var left := blocking_target(active[1],0)
	assert(right.x - left.x > 3.0)
	assert(left.distance_to(blocking_target(active[0],0)) >= 0.89)
	for i in active: players[i].position = blocking_target(i,0)
	send_test_button(JOY_BUTTON_A)
	var jump_count := block_jump_log.size()
	send_test_button(JOY_BUTTON_A)
	assert(block_commanded and block_jump_log.size() == jump_count)
	reset_rally()
	print("CONTROL SYSTEM PASS: Cross/Square serve; unbounded charge; max and excess; 12 set commands; dump; attack tap/90/100/excess; auxiliary block and single jump; 30/60/120 Hz")

func test_manual_reception() -> void:
	for fps in [30, 60, 120]:
		for mode in ["early", "perfect", "late", "none"]:
			reset_rally()
			started = true
			demo = false
			paused = false
			possession = 0
			receiver = 4
			selected = receiver
			last_touch = 1
			set_phase("RECEIVE")
			var target := Vector3(0, contact_height("receive"), 5.2)
			players[receiver].position = players[receiver].stance_for_contact("receive", target)
			players[receiver].rotation.y = PI
			ball_pos = Vector3(0, 3.2, -5)
			serve_type = 1
			launch(target, 0.85)
			send_test_button(JOY_BUTTON_X)
			assert(not armed, "Square must not act as reception after the remap")
			var sent := false
			var threshold := 0.62 if mode == "early" else (-0.025 if mode == "late" else 0.025)
			for frame in 180:
				if mode != "none" and not sent and receive_deadline - clock_time <= threshold:
					send_test_button(JOY_BUTTON_A)
					assert(armed, "Cross reception must accept the arrival or late window")
					if mode == "early": assert(input_quality < 0.8)
					if mode == "perfect": assert(input_quality > 0.97)
					if mode == "late": assert(late_receive and input_quality < 0.8)
					sent = true
				step(1.0 / fps)
				if phase != "RECEIVE": break
			if mode == "none":
				assert(phase == "LOOSE" or phase == "POINT", "No input must never auto-save")
			else:
				assert(phase == "SET" or (mode=="early" and phase=="LOOSE") or (mode=="late" and phase in ["CPU_RECEIVE","CPU_ATTACK"]), "Manual Cross reception must physically return the ball at every frame rate")
				if mode == "perfect":
					assert(pass_quality > 0.97 and absf(flight_target.x) <= 1.51 and flight_target.z >= 0.65 and flight_target.z <= 3.01, "Perfect reception must target central zone 3")
				if mode == "late":
					assert(contact_log.back().action == "recovery")
	ball_pos = Vector3(5.5, contact_height("receive"), 9)
	players[receiver].position = Vector3(-4, 0, 2)
	assert(not validate_contact(receiver, "receive"))
	print("MANUAL INPUT PASS: Cross arrival accuracy, early/near/late/no input, central zone 3 and source recovery, 30/60/120 Hz; unreachable ball rejected")

func test_bounce_and_animation() -> void:
	var original_enabled: bool = match_audio.enabled
	match_audio.enabled = false
	var ending_heights: Array[float] = []
	for fps in [30, 60, 120]:
		ball_pos = Vector3(0, 3, 4)
		ball_vel = Vector3(2, -4, 1)
		var before_bounces := dead_ball_bounces
		var before_scores := scores.duplicate()
		for frame in fps * 3: step_dead_ball(1.0 / fps)
		assert(dead_ball_bounces - before_bounces >= 2, "Dead ball must continue bouncing after the whistle")
		assert(scores == before_scores and ball_pos.x > 2.0 and ball_pos.y >= 0.105)
		ending_heights.append(ball_pos.y)
	assert(absf(ending_heights.max() - ending_heights.min()) < 0.025, "Bounce must remain stable across frame rates")
	var p = players[0]
	# Exercise the rendered rig: locomotion, transition, feet IK and landing.
	for frame in 150:
		p.velocity = Vector3(2, 0, -2) if frame < 70 else Vector3.ZERO
		p.position += p.velocity / 60.0
		p.look_target = Vector3(1, 3, -3)
		p.locomotion(p.velocity.length(), 1.0 / 60.0)
		p.tick(1.0 / 60.0, false, true)
		for transform in p.last_pose: assert(transform.origin.is_finite() and transform.basis.is_finite())
	assert(p.foot_corrections > 0, "Foot planting must execute on the actual skinned athlete")
	# A local-space blend must preserve limb lengths when directions change.
	var clip = clips.run
	var a: Array[Transform3D] = clip.pose(0, false)
	var b: Array[Transform3D] = clip.pose(clip.duration * 0.5, false)
	var blended: Array[Transform3D] = p.blend_hierarchy(a, b, 0.5, clip.parents)
	for bone in ["LeftLeg", "RightLeg", "LeftForeArm", "RightForeArm"]:
		var index: int = clip.names.find(bone)
		var parent: int = clip.parents[index]
		var expected: float = (a[index].origin.distance_to(a[parent].origin) + b[index].origin.distance_to(b[parent].origin)) * 0.5
		assert(absf(blended[index].origin.distance_to(blended[parent].origin) - expected) < 0.05, "Blending must preserve limb length")
	p.prepare_contact("attack", 0)
	for frame in 24:
		p.locomotion(0, 1.0 / 60.0)
		p.tick(1.0 / 60.0, false, true)
	assert(p.clip_name == "attack", "Attack must retain its landing instead of cutting straight to idle")
	match_audio.enabled = original_enabled
	print("MOTION PASS: local limb lengths, planted feet, head tracking, full attack landing; post-point bouncing at 30/60/120 Hz")

func _exit_tree() -> void:
	var assets = preload("res://src/source_assets.gd")
	assets.textures.clear()
	assets.files.clear()
	assets.scenes.clear()

	# Release process-wide render caches before RenderingServer shuts down.
	var pools:Dictionary={
		"athlete_surfaces109":["variants","collar_panels","sources"],
		"visual_materials85":["surfaces","fabrics"],
		"crowd":["meshes","lod_meshes","rigs"],
		"club_kits":["print_meshes","prints","materials","fabrics"],
		"player_appearance":["meshes","materials"],
		"player_wear90":["meshes","materials","outfits"],"texture_quality":["records"],"motion_prototypes":["generated"],
		"league_branding":["textures"],"coach_suit103":["meshes"],
		"localization":["catalogue","fragments","templates","cache"],"kit_preview":["cache"],"condition99":["textures"]
	}
	for entry in pools:
		var path:String="res://src/"+entry+".gd"
		if not ResourceLoader.has_cached(path):continue
		var script=load(path)
		for key in pools[entry]:script.get(key).clear()
	preload("res://src/athlete_surfaces109.gd").ocular_material=null

	preload("res://src/psa_animation_library.gd").cached=null
	preload("res://src/psa_animation_library.gd").cached_bank={}
	preload("res://src/motion_prototypes.gd").combined=null
	preload("res://src/motion_prototypes.gd").combined_bank={}
	preload("res://src/motion_prototypes.gd").combined_base=null
	preload("res://src/sideline_animation.gd").library=null
	preload("res://src/league_branding.gd").condensed=null
	preload("res://src/set_disguise_motion81.gd").overhead=null
