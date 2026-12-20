extends "res://tools/Capture-Graphics89.gd"
# Exercise both the lead and the general adapter with every database entry.
# The scene is discarded. No roster or league save method is called.
func check_flashes():
	var db=League.new()
	var count:=0
	var switches:=0
	var by_face:={}
	var by_cut:={}
	for club in db.teams:
		var team_kit:=Kits.selection(club.id,"home")
		var libero_kit:=Kits.selection(club.id,"home",true)
		var libero:Dictionary=db.lineup(club)[6]
		for person in club.roster:
			for player in [game.players[0],game.players[1]]:
				player.set_libero(false)
				player.set_roster_identity(person,libero,team_kit,libero_kit)
				var adapter=player.get_meta("visual_quality89")
				var portrait=adapter.portrait
				var head=portrait.pieces.head.mesh
				var cloth=player.body_parts.cloth.mesh
				var skin=player.body_parts.body.material_override
				var tone=skin.get_shader_parameter("tint")
				assert(portrait.active and not player.body_parts.head.visible)
				assert(portrait.pieces.head.material_override.get_shader_parameter("tint")==tone)
				assert(portrait.field.hair.visible==portrait.pieces.hair.visible)
				assert(not player.body_parts.hair.visible)
				assert(head!=null and cloth!=null and portrait.pieces.eyes.visible)
				assert(player.cloth_material.get_shader_parameter("identity")==Kits.identity_print(player,person))
				if player==game.players[0]:
					by_face[head.resource_path.get_file()]=true
					if portrait.pieces.hair.visible:by_cut[portrait.pieces.hair.mesh.resource_path.get_file()]=true
				player.set_libero(true)
				assert(player.cloth_material.get_shader_parameter("identity")==Kits.identity_print(player,libero))
				player.set_libero(false)
				assert(portrait.pieces.head.mesh==head and player.body_parts.cloth.mesh==cloth)
				assert(player.body_parts.body.material_override.get_shader_parameter("tint")==tone)
				switches+=2
			count+=1
		await settle(3)
		print("TESTED ",club.id," count ",count)
	var bench_count:=0
	var benches=game.arena_visuals.get_node_or_null("TeamBenches")
	if benches:
		for entry in benches.actors:
			if entry.coach:continue
			var actor=entry.actor
			assert(actor.has_meta("visual_quality89"))
			assert(actor.get_meta("visual_quality89").portrait.active)
			bench_count+=1
	print("ROSTER TEST ",count," libero switches ",switches," reserves ",bench_count," faces ",by_face.keys()," hairstyles ",by_cut.keys())
	assert(count>150 and bench_count>0 and by_face.size()==8 and by_cut.size()==9)
	RenderingServer.frame_post_draw.connect(finish_capture,CONNECT_ONE_SHOT)
