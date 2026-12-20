extends SceneTree
const League=preload("res://src/league.gd")
const Kits=preload("res://src/club_kits.gd")
var game
var label:="before"
var metadata: Dictionary={}
func _initialize():call_deferred("run")
func settle(frames: int=24):
	for i in frames:await process_frame
	await RenderingServer.frame_post_draw
func shot(name: String,eye: Vector3,focus: Vector3,fov: float):
	game.camera.position=eye;game.camera.look_at(focus);game.camera.fov=fov
	await settle()
	var path: String="res://docs/graphics89-"+label+"-"+name+".png"
	root.get_texture().get_image().save_png(path)
	metadata[name]={"eye":str(eye),"focus":str(focus),"fov":fov,"path":path}
	if "--compare-portraits" in OS.get_cmdline_user_args():
		var skeleton:Skeleton3D=game.players[0].skeleton
		var bones: Array=[]
		for i in skeleton.get_bone_count():bones.append(skeleton.get_bone_pose(i))
		metadata[name]["pose"]=hash(var_to_bytes(bones))
		var pair:="original-"+name
		if metadata.has(pair):
			for parameter in ["eye","focus","fov","pose"]:
				assert(metadata[name][parameter]==metadata[pair][parameter],"A/B mismatch "+name+" "+parameter)
func run():
	if "--compare-portraits" in OS.get_cmdline_user_args():
		preload("res://src/portrait111.gd").preview_enabled=true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--label="):label=arg.trim_prefix("--label=")
	root.mode=Window.MODE_WINDOWED;root.position=Vector2i(19000,19000);root.size=Vector2i(1920,1080);root.content_scale_size=root.size
	game=load("res://src/main.tscn").instantiate();root.add_child(game);game.set_process(false);game.set_physics_process(false);game.self_test=true;game.started=true;game.paused=false;game.demo=false;game.match_audio.enabled=false
	for child in game.get_children():
		if child is CanvasLayer:child.hide()
		if child.get_script()==load("res://src/start_menu.gd"):child.queue_free()
	game.preferences.data.merge(game.preferences.PRESETS[3],true);game.preferences.apply(game.preferences.data,false)
	if "--no-sss" in OS.get_cmdline_user_args():game.preferences.data["material_detail"]=1;game.preferences.apply(game.preferences.data,false)
	Engine.max_fps=30;DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for p in game.players:p.set_process(false);p.render_at_draw=false
	var db=League.new();var clubs: Array=[];var squads: Array=[]
	for id in ["acqua-santanna-cuneo","cucine-lube-civitanova"]:
		var team: Dictionary=db.teams.filter(func(t):return t.id==id)[0];clubs.append(team);squads.append(db.lineup(team))
	for side in 2:
		game.team_names[side]=clubs[side].name
		for i in 6:game.players[side*6+i].set_roster_identity(squads[side][i],squads[side][6],Kits.selection(clubs[side].id,"home" if side==0 else "away"),Kits.selection(clubs[side].id,"home" if side==0 else "away",true))
	game.set_home_club(clubs[0].id,0)
	if "--prototype-skin01" in OS.get_cmdline_user_args():
		var assets=load("res://src/source_assets.gd")
		var face: StandardMaterial3D=game.players[0].body_parts.head.material_override
		face.albedo_texture=assets.texture("T_Char_Head_Caucasian_M_01_Base.png")
		face.normal_texture=assets.texture("T_Char_Head_Caucasian_M_01_Normal.png")
		face.roughness_texture=assets.texture("T_Char_Head_Caucasian_M_01_Rough.png")
	if "--check-flashes" in OS.get_cmdline_user_args():
		Engine.max_fps=0
		game.rotations=[0,0]
		game.server=1
		game.reset_rally()
		await settle(8)
		await check_flashes()
		return
	await settle(60)
	if "--no-soft-shadow" in OS.get_cmdline_user_args():
		var visuals=game.arena_visuals.get_node_or_null("VisualUpgrade85")
		if visuals!=null and visuals.get("key_light")!=null:visuals.key_light.light_angular_distance=0
	game.replay.enabled=true;game.replay.testing=true;game.replay.set_process(false)
	game.rotations=[0,0];game.server=1;game.rng.seed=40001;game.shot_serial=0;game.reset_rally();game.possession=0;game.receiver=4;game.set_dir=0
	game.players[4].position=game.Tactics.world(0,0,5.5);game.players[5].position=game.Tactics.world(0,1.65,2)
	game.ball_pos=game.players[4].contact_world("receive");game.phase="RECEIVE";game.armed=true;game.input_quality=1;game.incoming_kind="spike";game.incoming_power=.3
	game.receive_ball();game.press_action("action")
	for step in 240:
		if game.phase=="ATTACK":game.armed=true;game.charge=.85;game.input_quality=1
		game.step(1.0/120)
		for p in game.players:p.apply_pose(0)
		game.replay.capture(true)
		if game.phase=="ATTACK" and game.flight_left<.16:break
	game.ball.position=game.ball_pos
	metadata={"resolution":str(root.size),"teams":game.team_names,"seed":40001,"phase":game.phase,"clock":game.clock_time,"ball":str(game.ball_pos),"velocity":str(game.ball_vel),"rng":str(game.rng.state),"players":game.players.map(func(p):return {"transform":str(p.transform),"clip":p.clip_name,"time":p.animation_time,"jersey":p.roster_identity.get("jersey_number",0)})}
	var graphics=game.arena_visuals.get_node("VisualUpgrade85")
	var environment: Environment=graphics.world.environment
	metadata.quality={"preset":"Ultra","textures":game.preferences.data.textures,"msaa":root.msaa_3d}
	metadata.pilot_albedo_resolution=str(game.players[0].body_parts.head.material_override.albedo_texture.get_size())
	metadata.lighting={"environment_energy":environment.ambient_light_energy,"ambient_color":str(environment.ambient_light_color),"exposure":environment.tonemap_exposure,"tonemap":environment.tonemap_mode,"key_energy":graphics.key_light.light_energy,"key_color":str(graphics.key_light.light_color),"key_transform":str(graphics.key_light.global_transform),"court_lights":graphics.court_lights.map(func(l):return [l.light_energy,str(l.light_color),str(l.global_transform)])}
	var bone_poses: Array=[]
	for bone in game.players[0].skeleton.get_bone_count():bone_poses.append(game.players[0].skeleton.get_bone_pose(bone))
	metadata.pose_hash=hash(var_to_bytes(bone_poses))
	await shot("wide",Vector3(0,9.8,18.4),Vector3(0,.7,-.5),48)
	await shot("reference",preload("res://src/view_controls.gd").origin(3),Vector3(0,.7,-.5),42)
	var p=game.players[0];var head: Vector3=p.current_joint("Head")
	if "--compare-portraits" in OS.get_cmdline_user_args():
		preload("res://src/portrait111.gd").preview_enabled=false
		for player in game.players:
			var adapter=player.get_meta("visual_quality89")
			assert(adapter.portrait.active and adapter.portrait.pieces.head.visible)
			adapter.apply()
			assert(player.body_parts.head.visible and not adapter.portrait.pieces.head.visible)
		await shot("original-face",head+p.global_basis*Vector3(.19,.0,1.04),head+Vector3(0,.01,0),30)
		await shot("original-player",head+p.global_basis*Vector3(.85,.05,2.25),head+Vector3(0,-.18,0),34)
		await shot("original-reference",preload("res://src/view_controls.gd").origin(3),Vector3(0,.7,-.5),42)
		await shot("original-back",head+p.global_basis*Vector3(.32,.08,-1.62),head+Vector3(0,-.34,0),35)
		await shot("original-body",p.position+p.global_basis*Vector3(.8,1.1,4.3),p.position+Vector3(0,1.0,0),34)
		preload("res://src/portrait111.gd").preview_enabled=true
		for player in game.players:
			var adapter=player.get_meta("visual_quality89")
			adapter.apply()
			assert(not player.body_parts.head.visible and adapter.portrait.pieces.head.visible)
		p.get_meta("visual_quality89").portrait.pieces.head.blink_due=3.
	await shot("face",head+p.global_basis*Vector3(.19,.0,1.04),head+Vector3(0,.01,0),30)
	if "--compare-portraits" in OS.get_cmdline_user_args():
		var face=p.get_meta("visual_quality89").portrait.pieces.head
		face.set_process(false)
		face.show_expression(1.,0.,0.)
		await shot("blink",head+p.global_basis*Vector3(.19,.0,1.04),head+Vector3(0,.01,0),30)
		face.show_expression(0.,1.,0.)
		await shot("exert",head+p.global_basis*Vector3(.19,.0,1.04),head+Vector3(0,.01,0),30)
		face.show_expression(0.,0.,1.)
		await shot("point",head+p.global_basis*Vector3(.19,.0,1.04),head+Vector3(0,.01,0),30)
		face.show_expression(0.,0.,0.)
		face.set_process(true)
		for index in [1,3,7,9]:
			var other=game.players[index]
			var point:Vector3=other.current_joint("Head")
			await shot("player%d"%index,point+other.global_basis*Vector3(.25,.0,1.18),point,32)
		for distance in [6.8,7.2]:
			await shot("lod%d"%int(distance*10.),head+p.global_basis*Vector3(.19,.0,distance),head,6.0)
	await shot("body",p.position+p.global_basis*Vector3(.8,1.1,4.3),p.position+Vector3(0,1.0,0),34)
	await shot("player",head+p.global_basis*Vector3(.85,.05,2.25),head+Vector3(0,-.18,0),34)
	await shot("back",head+p.global_basis*Vector3(.32,.08,-1.62),head+Vector3(0,-.34,0),35)
	await shot("profile",head+p.global_basis*Vector3(.85,.0,.3),head+Vector3(0,-.05,0),29)
	await shot("court-net",Vector3(9.4,5.6,6.8),Vector3(0,1.2,0),55)
	await shot("crowd",Vector3(5,4.2,-12.0),Vector3(1.0,2.8,-21),59)
	if game.replay.begin():game.replay.show_frame(game.replay.clip[-1].time)
	var target: Vector3=game.players[game.hitter].current_joint("Head")
	await shot("replay",target+Vector3(5.6,1.5,3.5),target+Vector3(0,-.4,0),44)
	await shot("arena",Vector3(14,11,19),Vector3(0,6,-2),68)
	var hand: Vector3=p.current_joint("LeftHand")
	await shot("hands",hand+p.global_basis*Vector3(.35,.23,.65),hand,30)
	var quality=p.get_meta("visual_quality89")
	if quality.portrait.active:
		quality.portrait.pieces.head.material_override=StandardMaterial3D.new()
		quality.portrait.pieces.head.material_override.albedo_color=Color("999999")
		for part in ["beard","hair"]:quality.portrait.pieces[part].hide()
	var clay:=StandardMaterial3D.new();clay.albedo_color=Color("999999");clay.roughness=.75
	p.body_parts.head.material_override=clay;p.body_parts.hair.hide()
	if p.body_parts.has("beard"):p.body_parts.beard.hide()
	await shot("clay",head+p.global_basis*Vector3(.19,.0,1.04),head+Vector3(0,.01,0),30)
	FileAccess.open("res://docs/graphics89-"+label+"-capture.json",FileAccess.WRITE).store_string(JSON.stringify(metadata,"  "))
	game.replay.reset()
	game.self_test=false
	game.replay.testing=false
	RenderingServer.frame_post_draw.connect(finish_capture,CONNECT_ONE_SHOT)

func finish_capture():
	print("GRAPHICS89 CAPTURE PASS ",label)
	quit(0)


# Sample a disk inside each visible head across moving camera frames.
func check_flashes():
	var sample_count:=0
	var bright_frames:=0
	var saturation:=0
	var worst:=0.
	var max_spike:=0.
	for mode in [0,2,3]:
		game.camera_mode=mode
		game.set_camera()
		var views=preload("res://src/view_controls.gd")
		var pos=views.framed_origin(mode,"SERVE")
		game.camera.position=pos
		game.camera.look_at(Vector3(0,1.,0.))
		game.camera.fov=views.field_of_view(mode,"SERVE")
		await settle(6)
		var prev:Dictionary={}
		for step in 60:
			game.camera.position.x=pos.x+.3*sin(step*.08)
			for p in game.players:
				p.animation_time+=1./60.
				p.apply_pose(0.)
			await settle(1)
			var screen:=root.get_texture().get_image()
			if step==22:screen.save_png("res://docs/graphics89-"+label+"-cam"+str(mode)+".png")
			for p in game.players:
				var skeleton:Skeleton3D=p.skeleton
				var head:Transform3D=skeleton.global_transform*skeleton.get_bone_global_pose(skeleton.find_bone("Head"))
				var center:Vector3=head.origin+Vector3.UP*.071*p.height_scale90
				var uv:Vector2=game.camera.unproject_position(center)
				var radius:=clampi(roundi(uv.distance_to(game.camera.unproject_position(center+Vector3.UP*.052))),2,14)
				var sum:=0.
				var bright:=0
				var count:=0
				for y in range(-radius,radius+1):
					for x in range(-radius,radius+1):
						if x*x+y*y>radius*radius:continue
						var pt:=Vector2i(uv)+Vector2i(x,y)
						if not Rect2i(Vector2i.ZERO,screen.get_size()).has_point(pt):continue
						var color:=screen.get_pixelv(pt)
						if minf(color.r,minf(color.g,color.b))>.957:bright+=1
						sum+=color.get_luminance()
						count+=1
				if count==0:continue
				var luma:=sum/count
				max_spike=maxf(max_spike,luma-prev.get(p,luma))
				prev[p]=luma
				worst=maxf(worst,luma)
				sample_count+=1
				saturation+=bright
				if bright>count*.25:
					bright_frames+=1
					if bright_frames<4:print("HOT ",mode," ",step," ",p.name," ",uv)
	print("HEADS samples=",sample_count," areas_over_25pct_white=",bright_frames," clipped_pixels=",saturation," max_luma=",worst," max_jump=",max_spike)
	for preset in [0,2,1,3]:
		game.preferences.data.merge(game.preferences.PRESETS[preset],true)
		game.preferences.apply(game.preferences.data,false)
		await settle(4)
		var visible:=0
		for p in game.players:
			var adapter=p.get_meta("visual_quality89")
			if adapter.portrait.active:visible+=1
			assert(adapter.portrait.active!=p.body_parts.head.visible)
		print("QUALITY ",preset," new portraits ",visible)
		assert(visible == (12 if preset>=2 else 0))
	assert(sample_count>1500 and bright_frames==0)
	print("HEAD TEST DONE")
	RenderingServer.frame_post_draw.connect(finish_capture,CONNECT_ONE_SHOT)
