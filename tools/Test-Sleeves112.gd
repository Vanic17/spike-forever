extends SceneTree
const OUT:="res://assets/art/players112/"
func measure(mesh:ArrayMesh)->TriangleMesh:
	var result:=TriangleMesh.new()
	var faces:=PackedVector3Array()
	for surface in mesh.get_surface_count():
		var a:=mesh.surface_get_arrays(surface)
		var pts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		for index in a[Mesh.ARRAY_INDEX]:faces.append(pts[index]*1000.)
	result.create_from_faces(faces)
	return result

func _initialize():
	var fails:=0
	for build in 3:
		for side in [-1.,1.]:
			if not probe(build,side):fails+=1
	quit(fails)

func probe(build:int,side:float)->bool:
		var body:=measure(load(OUT+"body%d.res"%build))
		var kit:=measure(load(OUT+"uniform%d.res"%build))
		var axis:=Vector3(.206*side,-.213,.0174).normalized()
		var lateral:=axis.cross(Vector3.BACK).normalized()
		var back:=lateral.cross(axis)
		var origin:=Vector3(194.5*side,1461.4,-30.)
		var samples:=0
		var pierced:=0
		var min_gap:=INF
		for distance in range(60,205,10):
			var count:=0
			var collisions:=0
			var gap:=INF
			var centre:=origin+distance*axis
			for i in 64:
				var radial:=cos(i*TAU/64.)*lateral+sin(i*TAU/64.)*back
				var a:=body.intersect_segment(centre,centre+radial*126.)
				var b:=kit.intersect_segment(centre+radial*126.,centre)

				if a.is_empty() or b.is_empty():continue
				var delta:=centre.distance_to(b.position)-centre.distance_to(a.position)
				count+=1
				if delta<0:collisions+=1
				gap=minf(delta,gap)
			if count>0:
				if collisions>0:print(distance," mm ",count," samples ",collisions," exposed, min ",snappedf(gap,.1))
				samples+=count
				pierced+=collisions
				min_gap=minf(min_gap,gap)
		print("SLEEVE ",build," side ",side," ",samples," rays ",pierced," exposed, min ",snappedf(min_gap,.1))
		return pierced==0 and samples>550