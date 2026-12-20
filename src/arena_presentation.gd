extends Node3D
## Arena render layer. Decorations are instanced outside the scenery collision scan.
const Assets = preload("res://src/source_assets.gd")
const STAND_LAYER := 4
const ATHLETE_LAYER := 2
const SoleOcclusion = preload("res://src/sole_occlusion.gd")
static var refined := not "--graphics-v109" in OS.get_cmdline_user_args()
var base
var arena
var features: Array[MultiMeshInstance3D] = []
var strips: Array[MultiMeshInstance3D] = []
var stands: Array[OmniLight3D] = []
var floor_sets: Array[StandardMaterial3D] = []
var sole_occlusion: SoleOcclusion
var lens := CameraAttributesPractical.new()
var lacquer := ShaderMaterial.new()
var portrait_fills: Array[SpotLight3D] = []

func configure(graphics) -> void:
	set_process(false)
	name = "ArenaPresentation"
	base = graphics
	arena = base.arena
	floor_sets.assign([arena.court_material, arena.attack_zone_material, arena.home_half.material_override])
	configure_bowl()
	build_fixtures()
	build_concourse()
	var shadow_material := ShaderMaterial.new()
	shadow_material.shader = load("res://src/ball_contact_shadow.gdshader")
	arena.shadow.material_override = shadow_material
	if refined:
		lacquer.shader = load("res://src/court_lacquer.gdshader")
		lacquer.set_shader_parameter("finish",Assets.texture("maple110_normal.png"))
		build_gallery()
		process_priority = 99
		refine_architecture()
		build_end_lighting()
		sole_occlusion = SoleOcclusion.new()
		add_child(sole_occlusion)
		sole_occlusion.setup(arena.get_parent())
	set_quality(base.settings)

func refine_architecture() -> void:
	var finish := ShaderMaterial.new()
	finish.shader = load("res://src/arena_acoustic_finish.gdshader")
	var original: Shader = load("res://src/stadium_shell85.gdshader")
	for mesh in arena.descendants(arena):
		var material: Material = mesh.material_override
		if material is ShaderMaterial and material.shader == original:
			mesh.material_override = finish
		elif material is StandardMaterial3D and material.emission_enabled and mesh.global_position.y > 10.0:
			# The older ceiling LED lenses are emissive, so they should not
			# project opaque bars through the opposing court light.
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var reveals: Array[Transform3D] = []
	var grilles: Array[Transform3D] = []
	var landing_edges: Array[Transform3D] = []
	for side in [-1, 1]:
		var x: float = side * 15.55
		# Visible entrance construction is behind the last row of the lower bowl.
		reveals.append(base.scaled_box(Vector3(x, 3.29, -23.36), Vector3(3.18,.42,.14)))
		for jamb in [-1, 1]:
			reveals.append(base.scaled_box(Vector3(x + jamb*1.51,1.65,-23.34),Vector3(.10,3.3,.18)))
		for slat in 16:
			grilles.append(base.scaled_box(Vector3(x + (slat-7.5)*.19, 3.3, -23.27), Vector3(.024,.27,.03)))
		for bay in 8:
			landing_edges.append(base.scaled_box(Vector3(side*21.83,5.59,(bay-3.5)*4.2),Vector3(.027,.035,4.1)))
	features.append(batch("EntranceReveals", base.material("1a2633", .48,.42), reveals))
	features.append(batch("PerforatedEntranceTrim", base.material("566778", .58,.32), grilles))
	strips.append(batch("ConcourseUnderlights", emitter("e8b98d", 1.15), landing_edges))

func build_end_lighting() -> void:
	for side in [-1, 1]:
		var fill := SpotLight3D.new()
		fill.name = "EndCourtBounce"
		fill.position = Vector3(side*5.3, 4.5, side*11.2)
		fill.spot_range = 23.0
		fill.spot_angle = 46.0
		fill.spot_attenuation = 1.3
		fill.light_specular = .46
		fill.light_cull_mask = ATHLETE_LAYER
		fill.light_color = Color("e1efff") if side < 0 else Color("fff1db")
		add_child(fill)
		fill.look_at(Vector3(0,1.4,side*1.8))
		portrait_fills.append(fill)

func configure_bowl() -> void:
	var seat_texture: Texture2D = Assets.texture("T_Furn_PublicChairC_BaseColor.png")
	for node in arena.get_children():
		if node is MultiMeshInstance3D:
			var mat = node.material_override
			if node.has_meta("spectators") or (mat is StandardMaterial3D and mat.albedo_texture == seat_texture and seat_texture != null):
				node.layers = STAND_LAYER
		elif node is MeshInstance3D:
			var mat = node.material_override
			if mat is StandardMaterial3D:
				if mat.albedo_color.is_equal_approx(Color("505968")):
					mat.albedo_color = Color("333a46")
					node.layers = STAND_LAYER
				elif mat.albedo_color.is_equal_approx(Color("9ba3aa")):
					mat.albedo_color = Color("65717b")
					node.layers = STAND_LAYER
	for side in [-1, 1]:
		for z in [-10.0, 10.0]:
			var wash := OmniLight3D.new()
			wash.position = Vector3(side * 15.0, 7.3, z)
			wash.omni_range = 13.0
			wash.omni_attenuation = 1.6
			wash.light_cull_mask = STAND_LAYER
			wash.light_color = Color("d2e2ff") if z < 0 else Color("ffcba1")
			add_child(wash)
			stands.append(wash)
	var back_wash := OmniLight3D.new()
	back_wash.position = Vector3(0.0, 5.6, -20.5)
	back_wash.omni_range = 16.0
	back_wash.light_cull_mask = STAND_LAYER
	back_wash.light_color = Color("b7d8fc")
	add_child(back_wash)
	stands.append(back_wash)

func batch(label: String, material: Material, transforms: Array[Transform3D]) -> MultiMeshInstance3D:
	return base.instances(label, BoxMesh.new(), material, transforms)

func emitter(color: String, power: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = base.material(color, .32)
	material.emission_enabled = true
	material.emission = Color(color)
	material.emission_energy_multiplier = power
	return material

func build_fixtures() -> void:
	var frames: Array[Transform3D] = []
	var lenses: Array[Transform3D] = []
	var rails: Array[Transform3D] = []
	var safety_lights: Array[Transform3D] = []
	var cladding: Array[Transform3D] = []
	var hangers: Array[Transform3D] = []
	for side in [-1, 1]:
		for z in [-11.0, -4.0, 4.0, 11.0]:
			frames.append(base.scaled_box(Vector3(side * 8.2, 11.35, z), Vector3(2.65, .24, .92)))
			for dx in [-.96, .96]:
				hangers.append(base.scaled_box(Vector3(side * 8.2 + dx, 13.18, z), Vector3(.07, 3.65, .07)))
			for cell in 6:
				lenses.append(base.scaled_box(Vector3(side * 8.2 + (cell - 2.5) * .39, 11.22, z), Vector3(.35, .024, .71)))
		rails.append(base.scaled_box(Vector3(side * 9.41, 1.11, 0), Vector3(.17, .07, 24.16)))
		rails.append(base.scaled_box(Vector3(0, 1.11, side * 14.61), Vector3(18.65, .07, .17)))
		for segment in 12:
			var z := (segment - 5.5) * 2.0
			safety_lights.append(base.scaled_box(Vector3(side * 9.31, 1.102, z), Vector3(.025, .025, 1.93)))
			safety_lights.append(base.scaled_box(Vector3((segment - 5.5) * 1.53, 1.102, side * 14.51), Vector3(1.46, .025, .025)))
		for bay in 9:
			cladding.append(base.scaled_box(Vector3(side * 21.9, 5.91, (bay - 4) * 3.8), Vector3(.09, .68, 3.72)))
	for row in 9:
		for x in [-6.5, 6.5]:
			safety_lights.append(base.scaled_box(Vector3(x, float(row) * .52 + .257, -18.06 - float(row) * .9), Vector3(1.02, .012, .033)))
	features.append(batch("FloodlightHousings", base.material("17242e", .45, .62), frames))
	features.append(batch("FloodlightSuspension", base.material("34414f", .51, .62), hangers))
	strips.append(batch("FloodlightOptics", emitter("e5f2ff", 4.2), lenses))
	features.append(batch("BumperRail", base.material("14212d", .52, .38), rails))
	strips.append(batch("StepAndRinkLights", emitter("6ec8ee", 1.45), safety_lights))
	features.append(batch("ConcourseAcousticCladding", base.material("263745", .76), cladding))

func build_concourse() -> void:
	var panels: Array[Transform3D] = []
	var frames: Array[Transform3D] = []
	var ribs: Array[Transform3D] = []
	var lamps: Array[Transform3D] = []
	for section in 13:
		var x := (section - 6.0) * 2.8
		panels.append(base.scaled_box(Vector3(x, 7.15, -27.52), Vector3(2.76, 3.62, .14)))
		ribs.append(base.scaled_box(Vector3(x - 1.4, 7.15, -27.38), Vector3(.07, 3.67, .10)))
		lamps.append(base.scaled_box(Vector3(x, 5.47, -27.36), Vector3(2.72, .035, .035)))
	for side in [-1, 1]:
		var x: float = side * 15.55
		panels.append(base.scaled_box(Vector3(x, 2.03, -23.55), Vector3(3.78, 3.9, .14)))
		frames.append(base.scaled_box(Vector3(x, 3.83, -23.03), Vector3(3.84, .18, 1.06)))
		for dx in [-1.88, 1.88]:
			frames.append(base.scaled_box(Vector3(x + dx, 1.96, -23.03), Vector3(.14, 3.82, 1.06)))
			lamps.append(base.scaled_box(Vector3(x + dx * .96, 2.0, -22.48), Vector3(.047, 3.5, .037)))
		panels.append(base.scaled_box(Vector3(x, 1.4, -23.45), Vector3(2.98, 2.65, .1)))
	features.append(batch("EndConcoursePanels", base.material("253647", .76), panels))
	features.append(batch("TunnelPortals", base.material("152634", .43, .44), frames))
	features.append(batch("ConcourseRibs", base.material("435669", .54, .58), ribs))
	strips.append(batch("ConcourseLamps", emitter("b9deff", 1.8), lamps))

func set_quality(values: Dictionary) -> void:
	var lighting := clampi(int(values.get("arena_lighting", 2)), 0, 3)
	var materials := clampi(int(values.get("material_detail", 2)), 0, 3)
	var reflections := int(values.get("reflections", 1)) > 0
	var env: Environment = base.world.environment
	var forward := RenderingServer.get_current_rendering_method() == "forward_plus"
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = float(values.get("exposure", 1.0))
	env.ambient_light_color = Color("c8d6ec")
	env.ambient_light_energy = [.53, .41, .35, .32][lighting]
	env.ambient_light_sky_contribution = 0.0
	env.ssao_radius = .46
	env.ssao_intensity = 1.35
	env.ssao_power = 1.28
	env.ssao_light_affect = .24
	env.ssil_radius = 2.1
	env.ssil_intensity = .75
	env.ssr_max_steps = 48 if lighting < 3 else 72
	env.ssr_depth_tolerance = .13
	env.ssr_fade_in = .15
	env.ssr_fade_out = 2.35
	env.ssr_enabled = forward and reflections and bool(values.get("ssr", false))
	env.glow_intensity = .24
	env.glow_hdr_threshold = 1.18
	env.glow_bloom = .045
	env.fog_light_color = Color("29425b")
	env.fog_density = .00075
	env.volumetric_fog_enabled = forward and lighting >= 3
	env.volumetric_fog_density = .0026
	env.volumetric_fog_albedo = Color("adc9e4")
	env.volumetric_fog_length = 39.0
	env.volumetric_fog_ambient_inject = .14
	var key: DirectionalLight3D = base.key_light
	key.rotation_degrees = Vector3(-63, -34, 0)
	key.light_color = Color("fff0d9")
	key.light_energy = [1.18, 1.03, 1.13, 1.17][lighting]
	key.light_cull_mask = 1 | ATHLETE_LAYER
	if lighting == 0:
		key.light_cull_mask |= STAND_LAYER
	key.shadow_opacity = .93
	key.shadow_blur = 2.2 if lighting >= 2 else 1.15
	key.light_volumetric_fog_energy = 0.0
	for i in base.court_lights.size():
		var light: SpotLight3D = base.court_lights[i]
		light.position = Vector3(-8.2 if i < 2 else 8.2, 11.15, -4.0 if i % 2 == 0 else 4.0)
		light.look_at(Vector3(light.position.x * .19, 0, light.position.z * .94))
		light.spot_angle = 38.0
		light.spot_range = 22.5
		light.spot_attenuation = 1.4
		light.light_energy = [0.0, 2.25, 3.35, 3.62][lighting]
		light.light_color = Color("e0efff") if i % 2 == 0 else Color("fff6e7")
		light.light_cull_mask = 1 | ATHLETE_LAYER
		light.light_volumetric_fog_energy = .66
		light.shadow_enabled = false
	for fill in base.bounce_lights:
		fill.light_energy = .29
		fill.light_color = Color("d6e8ff")
	for wash in stands:
		wash.visible = lighting > 0
		wash.light_energy = 1.11 if lighting >= 2 else 1.05
		wash.light_volumetric_fog_energy = 0.0
	for feature in features:
		feature.visible = materials >= 1
	for strip in strips:
		strip.visible = lighting >= 1
	base.probe.intensity = .9 if lighting >= 2 else .52
	base.probe.cull_mask = 1 | STAND_LAYER
	for material in floor_sets:
		apply_surface(material, "maple110" if refined else "maple", materials, Vector3(1.0 / 4.8, 1, 1.0 / 6.1))
	apply_surface(arena.free_zone_material, "vinyl", materials, Vector3(.66, 1, .66))
	if refined:
		set_refined_lighting(values, env, key, lighting, materials, forward)

func set_refined_lighting(values: Dictionary, env: Environment, key: DirectionalLight3D, lighting: int, materials: int, forward: bool) -> void:
	var shadows := int(values.get("shadows", 2))
	env.ambient_light_color = Color("e3eaf1")
	env.ambient_light_energy = [.53, .435, .36, .33][lighting]
	env.ssao_radius = .39
	env.ssao_power = 1.35
	env.ssao_light_affect = .31
	env.ssil_radius = 1.65
	env.ssil_intensity = .83
	env.volumetric_fog_density = .0032
	env.volumetric_fog_albedo = Color("cbe0ed")
	key.rotation_degrees = Vector3(-74, -27, 0)
	key.light_color = Color("fff3e5")
	key.light_energy = [1.21, 1.06, 1.03, .9][lighting]
	key.shadow_opacity = .85
	key.shadow_blur = 2.55 if lighting >= 2 else 1.15
	key.shadow_normal_bias = .47
	key.shadow_caster_mask = key.light_cull_mask
	for i in base.court_lights.size():
		var light: SpotLight3D = base.court_lights[i]
		var area_shadow: bool = forward and shadows >= 3 and lighting == 3 and i in [0,3]
		light.light_size = .30 if area_shadow else 0.0
		light.shadow_enabled = area_shadow
		light.shadow_caster_mask = light.light_cull_mask
		light.shadow_bias = .075
		light.shadow_normal_bias = .68
		light.shadow_opacity = .61
		light.light_specular = .57
		light.light_color = Color("e5f0ff") if i < 2 else Color("ffedda")
		light.light_energy = [0.0,2.25,3.65,3.8][lighting]
	for fill in portrait_fills:
		fill.visible = lighting >= 2
		fill.light_energy = 2.25 if lighting >= 3 else 1.68
		fill.light_volumetric_fog_energy = 0.0
	sole_occlusion.set_enabled(materials >= 2 and shadows > 0 and DisplayServer.get_name() != "headless")
	arena.dynamic_net.material.set_shader_parameter("textile_finish", materials >= 1)
	arena.ball.material_override.set_shader_parameter("competition_finish", materials >= 1)
	var equipment = arena.get_node_or_null("NetEquipment")
	if equipment != null:
		equipment.set_visual_detail(materials)
	broadcast_finish(values,lighting,materials,env,key)

func apply_surface(material: StandardMaterial3D, surface: String, level: int, scale: Vector3) -> void:
	material.uv1_triplanar = level > 0
	material.uv1_world_triplanar = level > 0
	material.uv1_scale = scale
	material.uv1_triplanar_sharpness = 8.0
	material.albedo_texture = Assets.texture(surface + ".png") if level > 0 else null
	material.normal_texture = Assets.texture(surface + "_normal.png") if level >= 2 else null
	material.roughness_texture = Assets.texture(surface + "_rough.png") if level >= 2 else null
	material.normal_enabled = level >= 2 and material.normal_texture != null
	var wood := surface.begins_with("maple")
	material.normal_scale = .19 if wood else .14
	material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	material.roughness = .42 if level >= 2 else .7
	material.metallic_specular = .47 if level >= 2 else .3
	material.clearcoat_enabled = level >= 2 and wood
	material.clearcoat = .43 if surface == "maple110" else .21
	material.clearcoat_roughness = .23 if surface == "maple110" else .32

func build_gallery() -> void:
	var mesh: Mesh = load("res://assets/art/gallery.res")
	var placements: Array[Transform3D] = []
	for bay in range(-5,6):
		placements.append(Transform3D(Basis.IDENTITY, Vector3(bay*3.2,5.82,-26.35)))
		for side in [-1,1]:
			placements.append(Transform3D(Basis(Vector3.UP,-side*PI*.5), Vector3(side*20.9,6.12,bay*3.2)))
	features.append(base.instances("PressGallery",mesh,null,placements))
	var lights: Array[Transform3D] = []
	var rails: Array[Transform3D] = []
	for x in [-6.5,6.5]:
		for step in 9:
			var at := Vector3(x,step*.52+.2,-18.04-step*.9)
			for side in [-1,1]:
				lights.append(base.scaled_box(at+Vector3(side*.43,0,.03),Vector3(.19,.035,.04)))
				rails.append(base.scaled_box(at+Vector3(side*.43,-.035,0),Vector3(.28,.155,.05)))
	features.append(batch("AisleSockets",base.material("172130",.5),rails))
	strips.append(batch("AisleGuideLights",emitter("ffcb83",2.5),lights))

func broadcast_finish(values: Dictionary, lighting: int, materials: int, env: Environment, key: DirectionalLight3D) -> void:
	var polished := materials >= 2 and int(values.get("reflections",1)) > 0
	for surface in floor_sets:
		surface.next_pass = lacquer if polished else null
		if polished:
			surface.roughness = .51
			surface.clearcoat = .29
			surface.clearcoat_roughness = .35
	arena.free_zone_material.next_pass = lacquer if polished else null
	if polished:
		arena.free_zone_material.roughness = .56
	var focus_enabled := materials >= 2 and lighting >= 2 and RenderingServer.get_current_rendering_method() == "forward_plus"
	set_process(focus_enabled)
	if not focus_enabled and arena.get_parent().camera.attributes == lens:
		arena.get_parent().camera.attributes = null
	if lighting < 2: return
	env.ambient_light_color = Color("bed2eb")
	env.ambient_light_energy = .235
	env.tonemap_exposure = float(values.get("exposure",1.0))*1.12
	env.glow_intensity = .44
	env.ssao_radius = .53
	env.ssao_intensity = 1.65
	key.rotation_degrees = Vector3(-61,-36,0)
	key.light_energy = .92
	key.shadow_opacity = .72
	key.shadow_blur = 3.0
	for light in base.court_lights:
		light.spot_angle = 33.0
		light.light_energy = 6.35
		light.light_specular = .36
	for i in base.bounce_lights.size():
		var fill: DirectionalLight3D = base.bounce_lights[i]
		fill.rotation_degrees = Vector3(-24,32 if i==0 else 212,0)
		fill.light_color = Color("ffe6cd") if i==0 else Color("c1ddff")
		fill.light_energy = .40 if i==0 else .84
	for wash in stands:
		wash.light_energy = 1.1
func _process(_delta: float) -> void:
	var game = arena.get_parent()
	var camera: Camera3D = game.camera
	if camera == null or not camera.current: return
	var forward := -camera.global_basis.z
	var center_depth := forward.dot(Vector3.UP-camera.global_position)
	var close_up := camera.fov < 36.0 and camera.position.y < 3.2 and absf(camera.position.z)<11.0
	var far_edge := center_depth + absf(forward.x)*5.5 + absf(forward.z)*10.0 + absf(forward.y)*1.6
	if close_up:
		# Use the subject nearest the optical axis. A player behind the
		# camera or just beyond the frame must never pull focus.
		var best_score := INF
		var axis := camera.global_basis.transposed()
		var half_height := tan(deg_to_rad(camera.fov*.5))
		var viewport_size := camera.get_viewport().get_visible_rect().size
		var aspect := viewport_size.x / maxf(viewport_size.y,1.)
		for athlete in game.players:
			if not athlete.is_visible_in_tree():continue
			var head:Vector3 = athlete.current_joint("Head")
			var hip:Vector3 = athlete.global_position + Vector3.UP*athlete.height_scale90
			var local_head:Vector3 = axis*(head-camera.global_position)
			var local_hip:Vector3 = axis*(hip-camera.global_position)
			var aim := Geometry3D.get_closest_point_to_segment(Vector3(0,0,local_head.z),local_hip,local_head)
			if aim.z >= -.05:continue
			var screen := Vector2(aim.x/aspect,aim.y)/(-aim.z*half_height)
			if absf(screen.x)>1. or absf(screen.y)>1.:continue
			var score := screen.length_squared()-.014*aim.z
			if score < best_score:
				best_score = score
				far_edge = maxf(-local_head.z,-local_hip.z)+.82
	lens.dof_blur_far_enabled = true
	lens.dof_blur_far_distance = maxf(1.0,far_edge)
	lens.dof_blur_far_transition = 4.5 if close_up else 9.0
	lens.dof_blur_amount = .145 if close_up else .024
	if camera.attributes == null: camera.attributes = lens