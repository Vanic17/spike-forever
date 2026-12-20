extends RefCounted
## Shared bind-space refinements. The render meshes keep their original UVs,
## skin weights and bone indices so all roster and animation paths stay valid.
static var enabled := not "--graphics-classic-baseline" in OS.get_cmdline_user_args()
# Keep source resources alive while their instance IDs are used as variant keys.
static var sources: Dictionary={}
static func source_mesh(path:String) -> ArrayMesh:
	if not sources.has(path):sources[path]=load(path)
	return sources[path]

static var variants: Dictionary = {}
static var collar_panels: Dictionary = {}
static var ocular_material: ShaderMaterial

static func eye_material() -> ShaderMaterial:
	if ocular_material != null: return ocular_material
	var assets = load("res://src/source_assets.gd")
	ocular_material = ShaderMaterial.new()
	ocular_material.shader = load("res://src/eye_surface85.gdshader")
	ocular_material.set_shader_parameter("iris", assets.texture("T_Char_Eye_Brown_Base.png"))
	ocular_material.set_shader_parameter("sclera", assets.texture("EyeScleraBaseColor_Example_2.png"))
	ocular_material.set_shader_parameter("ocular_finish109", true)
	ocular_material.set_shader_parameter("ocular_finish110", not "--graphics-v109" in OS.get_cmdline_user_args())
	return ocular_material

static func face(source: ArrayMesh, identity: String) -> ArrayMesh:
	if not enabled or source == null: return source
	var style := posmod(identity.hash(), 8)
	var key := "%d:%d" % [source.get_instance_id(), style]
	if variants.has(key): return variants[key]
	var mesh := ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var skin := PackedColorArray()
		skin.resize(vertices.size())
		var jaw_width := float([-.072, -.045, -.020, .006, .032, .058, .075, .026][style])
		var cheek_width := float([.035, .012, -.040, .026, -.014, -.029, .032, -.017][style])
		for i in vertices.size():
			var point := vertices[i]
			# Width differences stay below the eyes and vanish at the neck join.
			var jaw := exp(-pow((point.y - 1.680) / .032, 2.0))
			var cheek := exp(-pow((point.y - 1.728) / .024, 2.0))
			var side := smoothstep(.020, .062, absf(point.x))
			var upper := 1.0 - smoothstep(1.740, 1.761, point.y)
			var neck := smoothstep(1.602, 1.646, point.y)
			var masseter := exp(-pow((point.y - 1.690) / .021, 2.0)) * smoothstep(.034,.075,absf(point.x))
			var width := 1.0 + (jaw_width * jaw + cheek_width * cheek + .038 * masseter) * side * upper * neck
			# Model cheek projection and chin separately from the eye sockets.
			var x := absf(point.x)
			var front := smoothstep(.024,.068,point.z)
			var malar := cheek * exp(-pow((x-.043)/.022,2.0)) * upper
			var chin := jaw * (1.0-smoothstep(.011,.037,x)) * neck
			var bridge := exp(-pow(x/.012,2.0)-pow((point.y-1.732)/.022,2.0))
			var brow := exp(-pow((x-.032)/.028,2.0)-pow((point.y-1.777)/.011,2.0))
			var nose_depth := .001 + .0007*float(style%4)
			var brow_depth := .0015 + .00045*float(style%3)
			vertices[i].z += front * (.0048*malar+.0036*chin+nose_depth*bridge+brow_depth*brow)
			var gradient := Vector3(
				-2.0*point.x*nose_depth*bridge/.000144,
				-2.0*((point.y-1.732)*nose_depth*bridge/.000484+(point.y-1.777)*brow_depth*brow/.000121),
				0.0)
			normals[i] = (normals[i]-gradient.slide(normals[i])*front).normalized()
			var socket := exp(-pow((point.y-1.756)/.014,2.0)-pow((x-.033)/.023,2.0))
			var flush := front * malar
			var shade := 1.0-.17*socket*front-.19*(1.0-smoothstep(1.59,1.67,point.y))*front
			skin[i]=Color(shade,shade*(1.0-.085*flush),shade*(1.0-.063*flush))
			vertices[i].x *= width
			normals[i] = Vector3(normals[i].x / width, normals[i].y, normals[i].z).normalized()
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = skin
		add_surface(mesh, source, surface, arrays)
	variants[key] = mesh
	return mesh

static func jersey(source: ArrayMesh) -> ArrayMesh:
	if not enabled or source == null: return source
	var key := source.get_instance_id()
	if variants.has(key): return variants[key]
	var mesh := ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var occlusion := PackedColorArray()
		occlusion.resize(vertices.size())
		occlusion.fill(Color(1,0,0,1))
		for i in vertices.size():
			var point := vertices[i]
			var side := absf(point.x)
			if side > .33 or point.y < .96 or point.y > 1.60: continue
			var outward := Vector3(point.x * .70, maxf(0.0, point.y - 1.35), point.z).normalized()
			var height := drape(point)
			vertices[i] += outward * height
			var pit := exp(-pow((side-.174)/.044,2.0)-pow((point.y-1.337)/.084,2.0))
			var crease := exp(-pow((point.y-1.115)/.105,2.0))*(1.0-smoothstep(.0,.004,height))
			var factor := 1.0-.26*pit-.135*crease
			# Store loose fabric and diagonal fold phase in bind space.
			var loose := smoothstep(.972,1.04,point.y)*(1.0-smoothstep(1.17,1.35,point.y))
			loose *= 1.0-smoothstep(.145,.195,side)
			var phase := fposmod(point.y*9.0+point.x*2.7+point.z*1.7,1.0)
			occlusion[i]=Color(factor,loose,phase,1.0)
			# Shared displacement across UV seams, preserve the authored smooth normals.
			var dx := drape(point + Vector3(.001,0,0))-drape(point - Vector3(.001,0,0))
			var dy := drape(point + Vector3(0,.001,0))-drape(point - Vector3(0,.001,0))
			var slope := Vector3(dx,dy,0)*500.0
			var n := normals[i]
			normals[i]=(n-slope.slide(n)*n.dot(outward)*.68).normalized()
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_COLOR] = occlusion
		# Rebuild the tangent basis with the same printed and fabric coordinates.
		arrays[Mesh.ARRAY_TANGENT] = null
		add_surface(mesh, source, surface, arrays)
	variants[key] = mesh
	return mesh

static func fit_under_collar(source: ArrayMesh, garment: ArrayMesh) -> ArrayMesh:
	if not enabled or source == null or garment == null: return source
	var key := "collar:%d:%d" % [source.get_instance_id(), garment.get_instance_id()]
	if variants.has(key): return variants[key]
	var panels := front_panels(garment)
	var mesh := ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in points.size():
			var point := points[i]
			if absf(point.x) > .165 or point.y < 1.36 or point.y > 1.625 or point.z <= 0.0: continue
			var front := -INF
			var in_plane := Vector2(point.x, point.y)
			for panel in panels:
				var bounds: Rect2 = panel[0]
				if not bounds.has_point(in_plane): continue
				var a: Vector3 = panel[1]
				var b: Vector3 = panel[2]
				var c: Vector3 = panel[3]
				var edge_b := Vector2(b.x - a.x, b.y - a.y)
				var edge_c := Vector2(c.x - a.x, c.y - a.y)
				var offset := in_plane - Vector2(a.x, a.y)
				var area := edge_b.cross(edge_c)
				if absf(area) < .0000001: continue
				var u := offset.cross(edge_c) / area
				var v := edge_b.cross(offset) / area
				if u < -.0001 or v < -.0001 or u + v > 1.0001: continue
				front = maxf(front, a.z + u * (b.z - a.z) + v * (c.z - a.z))
			# Only skin covered by the front panel is recessed. The opening stays intact.
			if is_finite(front):
				var clearance := .017 + .012 * (1.0 - smoothstep(1.48, 1.56, point.y))
				points[i].z = minf(point.z, front - clearance)
		arrays[Mesh.ARRAY_VERTEX] = points
		add_surface(mesh, source, surface, arrays)
	variants[key] = mesh
	return mesh

static func front_panels(garment: ArrayMesh) -> Array:
	var key := garment.get_instance_id()
	if collar_panels.has(key): return collar_panels[key]
	var panels: Array = []
	for surface in garment.get_surface_count():
		var arrays := garment.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in range(0, indices.size(), 3):
			var a := points[indices[i]]
			var b := points[indices[i + 1]]
			var c := points[indices[i + 2]]
			if minf(a.z, minf(b.z, c.z)) <= 0.0: continue
			var bounds := Rect2(Vector2(a.x, a.y), Vector2.ZERO).expand(Vector2(b.x, b.y)).expand(Vector2(c.x, c.y))
			if bounds.intersects(Rect2(-.165, 1.36, .33, .265)):
				panels.append([bounds.grow(.00001), a, b, c])
	collar_panels[key] = panels
	return panels

static func add_surface(output: ArrayMesh, source: ArrayMesh, surface: int, arrays: Array) -> void:
	var intermediate := ArrayMesh.new()
	intermediate.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var builder := SurfaceTool.new()
	builder.create_from(intermediate, 0)
	builder.generate_tangents()
	builder.set_material(source.surface_get_material(surface))
	builder.commit(output)

static func drape(p: Vector3) -> float:
	var x := absf(p.x)
	var waist := exp(-pow((p.y-1.11)/.099,2.0)) * smoothstep(.96,1.055,p.y) * (1.0-smoothstep(.145,.205,x))
	var shoulder := exp(-pow((p.y-1.42)/.065,2.0)-pow((x-.158)/.063,2.0))
	var chest := exp(-pow((p.y-1.36)/.086,2.0)-pow((x-.093)/.077,2.0))*smoothstep(.028,.091,p.z)
	var fold := sin(p.y*101.0+x*38.0+1.3*sin(p.x*19.0+p.y*13.0))
	var tension := exp(-pow((p.y-1.22+x*.51)/.12,2.0))*smoothstep(.03,.15,x)*(1.0-smoothstep(.154,.20,x))
	return .010*chest+.0065*waist*pow(.5+.5*fold,2.0)+.007*shoulder*pow(.5+.5*sin(x*75.0-p.y*23.0),2.0)+.003*tension*(1.0+sin(p.y*72.0+x*44.0))
# Fit the athletic silhouette to the actual limb axes in the rest pose.
# Keep the original joint pivots and blend adjacent segments at the elbows.
static func athletic_body(source: ArrayMesh, rig) -> ArrayMesh:
	if not enabled or source == null: return source
	var key := "athletic:" + (source.resource_path if not source.resource_path.is_empty() else str(source.get_instance_id()))
	if variants.has(key): return variants[key]
	var bind: Array[Transform3D] = []
	for i in rig.names.size():
		var parent: int = rig.parents[i]
		var local: Transform3D = rig.rest[i]
		bind.append(bind[parent] * local if parent >= 0 and parent < i else local)
	var segments := {}
	for side in ["Left","Right"]:
		for pair in [["Arm","ForeArm",.008,.55],["ForeArm","Hand",.006,.28],["UpLeg","Leg",.007,.60],["Hand","HandMiddle1",.002,.48]]:
			var start: int = rig.names.find(side + pair[0])
			var end: int = rig.names.find(side + pair[1])
			if start < 0 or end < 0: continue
			var axis := bind[end].origin - bind[start].origin
			segments[start] = [bind[start].origin,axis,float(pair[2]),float(pair[3])]
	var mesh := ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var stride := int(bones.size()/points.size())
		for i in points.size():
			var offset := Vector3.ZERO
			var slope := Vector3.ZERO
			for j in stride:
				var k := i*stride+j
				if weights[k] <= .001 or not segments.has(bones[k]): continue
				var segment: Array = segments[bones[k]]
				var axis: Vector3 = segment[1]
				var relative: Vector3 = points[i] - segment[0]
				var length_sq := maxf(axis.length_squared(),.00001)
				var t := relative.dot(axis)/length_sq
				if t <= 0.0 or t >= 1.0: continue
				var radial := relative-axis*t
				var distance: float = t-segment[3]
				var envelope := sin(PI*t)
				var peak: float = weights[k]*segment[2]*exp(-distance*distance*10.0)
				offset += radial.normalized()*peak*envelope*envelope
				slope += axis/length_sq*peak*envelope*(2.0*PI*cos(PI*t)-20.0*distance*envelope)
			points[i] += offset
			normals[i] = (normals[i]-slope.slide(normals[i])).normalized()
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		add_surface(mesh,source,surface,arrays)
	variants[key] = mesh
	return mesh