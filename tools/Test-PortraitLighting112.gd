extends "res://tools/Capture-Graphics89.gd"
# Run with -- --check-flashes. Exercise new face shaders with the actual
# match lights and skinned rig. All roster overrides live in this scene only.
func check_flashes():
	var actor=game.players[0]
	actor.position=Vector3(0,0,6.4)
	actor.rotation=Vector3.ZERO
	var adapter=actor.get_meta("visual_quality89")
	var head=adapter.portrait.pieces.head
	var eyes=adapter.portrait.pieces.eyes
	var skeleton:Skeleton3D=actor.skeleton
	var bone:=skeleton.find_bone("Head")
	var inverse:=skeleton.get_bone_global_rest(bone).affine_inverse()
	var styles:=["rasati","sfumati","corti","riga","mossi","ricci","afro","pelato"]
	var tones:=["chiara","olivastra","ambrata","chiara","scura","olivastra","ebano","rosa"]
	var colours:=["nero","nero","marrone","castano chiaro","nero","biondo","nero","marrone"]
	var max_average:=0.
	var max_white:=0.
	var max_delta:=0.
	var frames_tested:=0
	var stats:=[]
	var previous:float
	for variant in 8:
		var id:="study"
		for k in 10:
			id="study"+str(k)
			if posmod(id.hash(),8)==variant:break
		var look:={"skin_tone":tones[variant],"hair_style":styles[variant],"hair_color":colours[variant],"beard":["piena","corta","nessuna"][variant%3]}
		actor.roster_identity=actor.roster_identity.duplicate(true)
		actor.roster_identity.database_id=id
		actor.libero_active=false
		actor.set_meta("visual_appearance89",look)
		adapter.apply()
		assert(head.mesh.resource_path.ends_with("face%d.res"%variant))
		assert(eyes.visible and head.visible)
		actor.play("run" if variant%2==0 else "ready",1.,true)
		actor.blend_left=0.
		var peak:=0.
		previous=-1.
		for frame in 36:
			actor.animation_time=frame/60.
			actor.apply_pose(1./60.)
			var space:=skeleton.global_transform*skeleton.get_bone_global_pose(bone)*inverse
			var focus:=space*Vector3(0.,1.746,.038)
			var theta:=(frame-18)*.051
			var axis:=space.basis.orthonormalized()
			game.camera.position=focus+axis*Vector3(sin(theta),.135*sin(frame*.19),cos(theta))*.81
			game.camera.look_at(focus,axis.y)
			game.camera.fov=27.
			await settle(4 if frame==0 else 1)
			var screen:=root.get_texture().get_image()
			if frame==18:screen.save_png("res://docs/graphics89-"+label+"-study%d.png"%variant)
			# Central square stays on the face even at the ends of the arc.
			var centre:=screen.get_size()/2
			var region:=screen.get_region(Rect2i(centre-Vector2i(70,70),Vector2i(140,140)))
			var white:=0
			var average:=0.
			for y in range(0,140,2):
				for x in range(0,140,2):
					var c:=region.get_pixel(x,y)
					if minf(c.r,minf(c.g,c.b))>.957:white+=1
					average+=c.get_luminance()
			average/=4900.
			peak=maxf(peak,average)
			max_average=maxf(max_average,average)
			max_white=maxf(max_white,white/4900.)
			if previous>=0.:max_delta=maxf(max_delta,average-previous)
			previous=average
			frames_tested+=1
		stats.append(peak)
		print("FACE LIGHT ",variant," peak ",peak)
	for style in ["treccine","lunghi","frangia","rasati"]:
		actor.set_meta("visual_appearance89",{"skin_tone":"olivastra","hair_style":style,"hair_color":"marrone","beard":"corta"})
		adapter.apply()
		actor.play("ready",1.,true)
		actor.blend_left=0.
		actor.apply_pose(0.)
		var space:=skeleton.global_transform*skeleton.get_bone_global_pose(bone)*inverse
		var focus:=space*Vector3(0.,1.766,-.031)
		var axis:=space.basis.orthonormalized()
		await shot(style,focus+axis*Vector3(.68,.30,-.45),focus,31)
	var results:={"frames":frames_tested,"peak_mean":max_average,"peak_white_ratio":max_white,"max_jump":max_delta,"peaks":stats}
	print("LIGHT TEST ",results)
	FileAccess.open("res://docs/"+label+".json",FileAccess.WRITE).store_string(JSON.stringify(results,"  "))
	if max_average>.85 or max_white>.05 or max_delta>.23 or frames_tested!=288:
		quit(1)
		return
	RenderingServer.frame_post_draw.connect(finish_capture,CONNECT_ONE_SHOT)
