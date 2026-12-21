extends "res://tools/Capture-Graphics89.gd"
# Keep the size on screen nearly constant across a lens change. Move through
# the real culling threshold on either side of the player's bounding box.
func check_flashes():
	var actor=game.players[0]
	for p in game.players:p.visible=p==actor
	game.ball.hide()
	actor.position=Vector3(0,0,2.4)
	actor.rotation=Vector3.ZERO
	actor.play("relaxed",1.,true)
	actor.animation_time=.25
	actor.blend_left=0.
	actor.apply_pose(0.)
	var portrait=actor.get_meta("visual_quality89").portrait
	var face=portrait.pieces.head
	var skeleton:Skeleton3D=actor.skeleton
	var bone:=skeleton.find_bone("Head")
	var space:=skeleton.global_transform*skeleton.get_bone_global_pose(bone)*skeleton.get_bone_global_rest(bone).affine_inverse()
	var focus:=space*Vector3(0.,1.76,.045)
	var centre:Vector3=face.global_transform*face.custom_aabb.get_center()
	var forward:=Vector3(.28,0.,1.).normalized()
	game.ball.global_position=focus+Vector3(0.,.75,2.)
	var samples:=0
	var mismatch:=0
	var peak_step:=0.
	var contact_sheet:=Image.create(6*128,4*128,false,Image.FORMAT_RGBA8)
	for row in 4:
		game.camera.fov=[64.,46.,32.,23.][row]
		var factor:=clampf(.42/tan(deg_to_rad(game.camera.fov)*.5),.5,10.)
		var prev:Image
		var distances:=[-.45,-.08,-.012,.012,.08,.45]
		for col in distances.size():
			var distance:float=portrait.PORTRAIT_DISTANCE*factor+distances[col]
			game.camera.position=centre+forward*distance
			game.camera.look_at(focus)
			await settle(8 if col==0 else 4)
			var screen:=root.get_texture().get_image()
			var centre_pixel:=screen.get_size()/2
			var roi:=screen.get_region(Rect2i(centre_pixel-Vector2i(64,64),Vector2i(128,128)))
			roi.convert(Image.FORMAT_RGBA8)
			contact_sheet.blit_rect(roi,Rect2i(0,0,128,128),Vector2i(col*128,row*128))
			for part in ["head","eyes","hair"]:
				if not is_equal_approx(portrait.pieces[part].visibility_range_end,portrait.field[part].visibility_range_begin):mismatch+=1
				if portrait.pieces[part].custom_aabb!=portrait.field[part].custom_aabb:mismatch+=1
			if prev!=null:
				var delta:=0.
				for y in range(49,79):
					for x in range(54,74):
						delta+=absf(roi.get_pixel(x,y).get_luminance()-prev.get_pixel(x,y).get_luminance())
				peak_step=maxf(peak_step,delta/600.)
			prev=roi
			samples+=1
		print("LENS ",game.camera.fov," threshold ",face.visibility_range_end," eye tracking ",face.ball==game.ball)
	contact_sheet.save_png("res://docs/"+label+".png")
	print("ZOOM frames ",samples," misaligned ranges ",mismatch," peak difference ",peak_step)
	if mismatch>0 or peak_step>.21 or face.ball!=game.ball:
		quit(1)
		return
	RenderingServer.frame_post_draw.connect(finish_capture,CONNECT_ONE_SHOT)
