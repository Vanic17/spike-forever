extends RefCounted
## Shared weighted meshes: no procedural geometry, file IO or per-bone work in
## the frame loop. Stable identity choices also cover reserves and replays.
const Assets=preload("res://src/source_assets.gd")
static var meshes: Dictionary={}
static var materials: Dictionary={}
static var outfits: Dictionary={}
static func mesh(key: String) -> Mesh:
	if not meshes.has(key):meshes[key]=load("res://assets/art/wear90/"+key+".res")
	return meshes[key]
static func fabric(color: Color) -> StandardMaterial3D:
	var key:=color.to_html()
	if materials.has(key):return materials[key]
	var m=StandardMaterial3D.new();m.albedo_color=color;m.roughness=.91
	m.normal_texture=Assets.texture("T_Char_Cloth_MyTeam_Normal.png");m.normal_enabled=m.normal_texture!=null;m.normal_scale=.25
	materials[key]=m;return m
static func apply(actor) -> void:
	if actor.skeleton==null or not actor.body_parts.has("head"):return
	var person: Dictionary=actor.libero_identity if actor.libero_active else actor.roster_identity
	var identity: String=str(person.get("database_id",person.get("id","")))
	if identity.contains("|"):identity=identity.get_slice("|",1)
	if identity.is_empty():identity="athlete-%s-%s"%[actor.team,actor.number]
	var seed: int=absi(identity.hash());var sock_type: int=seed%3
	var protected: bool=actor.libero_active or person.get("role","")=="libero" or seed%12!=0
	var kit: Dictionary=actor.libero_kit if actor.libero_active else actor.kit_identity
	var primary:=Color(kit.get("primary_hex_approx","#17458a"))
	var sock_color:=Color("eceee9") if seed%3!=0 else Color("20252b")
	var pad_color: Color=Color("20252b") if seed%4<2 else (Color("e6e8e4") if primary.get_luminance()>.45 else primary.lightened(.09))
	var adapter=actor.get_meta("visual_quality89") if actor.has_meta("visual_quality89") else null
	var fitted:bool=adapter!=null and "portrait" in adapter and adapter.portrait.active
	var key: String=str(fitted)+":"+identity+":"+str(actor.libero_active)+":"+str(protected)+":"+primary.to_html()
	if actor.get_meta("wear90_key","")!=key:
		var nodes: Array=actor.get_meta("wear90_nodes",[])
		for node in nodes:node.get_parent().remove_child(node);node.queue_free()
		nodes=[];var pieces: Array=[]
		for side in ["Left","Right"]:
			pieces.append([side+"_sock"+str(sock_type),sock_color])
			if protected:
				var long_sleeve: bool=seed%5==0 or (seed%5==1 and side=="Left") or (seed%5==2 and side=="Right")
				pieces.append([side+("_sleeve" if long_sleeve else "_pad"),pad_color])
		var outfit_key: String=str(fitted)+str(pieces)
		if not outfits.has(outfit_key):outfits[outfit_key]=fitted_shells(pieces) if fitted else combine(pieces)
		var node=MeshInstance3D.new();node.name="Legwear90";node.mesh=outfits[outfit_key]
		actor.visual_root.add_child(node);node.skin=actor.body_parts.body.skin;node.skeleton=node.get_path_to(actor.skeleton)
		if fitted:
			if not materials.has("knit112"):
				var knit:=ShaderMaterial.new()
				knit.shader=load("res://src/athlete_legwear112.gdshader")
				materials["knit112"]=knit
			node.material_override=materials["knit112"]
		else:
			node.material_override=fabric(Color.WHITE)
		node.layers=actor.body_parts.head.layers;node.extra_cull_margin=3
		nodes.append(node);actor.set_meta("wear90_pieces",pieces.map(func(piece):return piece[0]))
		actor.set_meta("wear90_nodes",nodes);actor.set_meta("wear90_key",key)
	for node in actor.get_meta("wear90_nodes",[]):node.layers=actor.body_parts.head.layers
	var shoes=actor.body_parts.get("shoes")
	if shoes==null:return
	shoes.mesh=mesh("shoe"+str(seed%4))
	var material_key: String="shoe:"+str(seed%12)
	if not materials.has(material_key):
		var m=StandardMaterial3D.new();m.roughness=.64
		m.albedo_texture=Assets.texture(["SK_Char_Shoe_M_01_Base02.png","SK_Char_Shoe_M_01_Base05.png","SK_Char_Shoe_M_01_Base08.png"][seed%3])
		m.albedo_color=[Color("fafaf5"),Color("727d89"),Color("cdda59"),Color("e8a681")][(seed/3)%4]
		m.normal_texture=Assets.texture("SK_Char_Shoe_M_01_Normal.png");m.normal_enabled=m.normal_texture!=null
		if preload("res://src/athlete_surfaces109.gd").enabled:
			var packed:=Assets.texture("T_Char_Shoes_M_01_AORM.png")
			m.roughness=.88
			m.roughness_texture=packed
			m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			m.ao_texture=packed
			m.ao_enabled=packed!=null
			m.ao_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
			m.metallic_specular=.30
			m.normal_scale=.67
		materials[material_key]=m
	shoes.material_override=materials[material_key]
	actor.set_meta("shoe_model90",seed%4)
# Join the already indexed shells without expanding every triangle, copying
# the tangent frames once. No skeleton or mesh work during frame updates.
static func fitted_shells(pieces:Array)->ArrayMesh:
	var a:=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=PackedVector3Array()
	a[Mesh.ARRAY_NORMAL]=PackedVector3Array()
	a[Mesh.ARRAY_TANGENT]=PackedFloat32Array()
	a[Mesh.ARRAY_TEX_UV]=PackedVector2Array()
	a[Mesh.ARRAY_TEX_UV2]=PackedVector2Array()
	a[Mesh.ARRAY_COLOR]=PackedColorArray()
	a[Mesh.ARRAY_BONES]=PackedInt32Array()
	a[Mesh.ARRAY_WEIGHTS]=PackedFloat32Array()
	a[Mesh.ARRAY_INDEX]=PackedInt32Array()
	for piece in pieces:
		var path:String="res://assets/art/players112/"+piece[0]+".res"
		if not meshes.has(path):meshes[path]=load(path)
		var src:Array=meshes[path].surface_get_arrays(0)
		var start:int=a[Mesh.ARRAY_VERTEX].size()
		for idx in src[Mesh.ARRAY_INDEX]:
			a[Mesh.ARRAY_INDEX].append(start+idx)
		for slot in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TANGENT,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS]:
			a[slot].append_array(src[slot])
		var colours:=PackedColorArray()
		colours.resize(src[Mesh.ARRAY_VERTEX].size())
		colours.fill(piece[1].srgb_to_linear())
		a[Mesh.ARRAY_COLOR].append_array(colours)
	var result:=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	return result

static func combine(pieces: Array) -> Mesh:
	# One draw per athlete for both socks and both pads, rather than four
	# separately skinned render instances. Preserve all source skin weights.
	var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for piece in pieces:
		var source: Mesh=mesh(piece[0]);var color: Color=piece[1].srgb_to_linear()
		for surface in source.get_surface_count():
			var a=source.surface_get_arrays(surface)
			for index in a[Mesh.ARRAY_INDEX]:
				st.set_color(color);st.set_normal(a[Mesh.ARRAY_NORMAL][index]);st.set_uv(a[Mesh.ARRAY_TEX_UV][index])
				st.set_bones(PackedInt32Array(a[Mesh.ARRAY_BONES].slice(index*4,index*4+4)))
				st.set_weights(PackedFloat32Array(a[Mesh.ARRAY_WEIGHTS].slice(index*4,index*4+4)))
				st.add_vertex(a[Mesh.ARRAY_VERTEX][index])
	st.index();st.generate_tangents();var result=st.commit()
	fabric(Color.WHITE).vertex_color_use_as_albedo=true
	return result
