extends SceneTree
# Offline rig/geometry gate. All projections in mm, matching the builder.
const ROOT := "res://assets/art/players112/"
var failures:=0
func check(ok:bool, why:String):
	if not ok:
		push_error(why)
		failures+=1

func surface(pts:PackedVector3Array,idx:PackedInt32Array)->TriangleMesh:
	var triangles:=PackedVector3Array()
	for i in idx:triangles.append(pts[i]*1000.)
	var tri:=TriangleMesh.new()
	tri.create_from_faces(triangles)
	return tri

func depth(mesh:TriangleMesh,x:float,y:float)->float:
	var hit:=mesh.intersect_segment(Vector3(x,y,125.),Vector3(x,y,40.))
	return -INF if hit.is_empty() else hit.position.z

func _initialize():
	if DisplayServer.get_name()=="headless":
		push_error("Use the Vulkan renderer to validate the expression buffers.")
		quit(2)
		return
	var eyes=load(ROOT+"eyes.res").surface_get_arrays(0)
	var globes:=surface(eyes[Mesh.ARRAY_VERTEX],eyes[Mesh.ARRAY_INDEX])
	var samples:=PackedVector3Array()
	for side in [-1,1]:
		for x in range(20,50):
			for y in range(1745,1775):
				var z:=depth(globes,x*side,y)
				if z>0.:samples.append(Vector3(x*side,y,z))
	for i in 8:
		var head:ArrayMesh=load(ROOT+"face%d.res"%i)
		var a:=head.surface_get_arrays(0)
		var lashes:=0
		for coord in a[Mesh.ARRAY_TEX_UV2]:
			if coord.x<-.85:lashes+=1
		check(lashes>250,"Missing eyelashes %s"%i)
		var shapes:=head.surface_get_blend_shape_arrays(0)
		check(shapes.size()==3,"Missing face shapes %s"%i)
		if shapes.size()!=3:continue
		var measures:=[]
		for pose in [a,shapes[0],shapes[1],shapes[2]]:
			var skin:=surface(pose[Mesh.ARRAY_VERTEX],a[Mesh.ARRAY_INDEX])
			var exposed:=0
			var outside:=0
			for p in samples:
				if depth(skin,p.x,p.y)>p.z:continue
				exposed+=1
				if p.y<1754. or p.y>1766.:outside+=1
			measures.append([exposed,outside])
		print("FACE ",i," open/closed/effort/point eye mm2 + spill ",measures," lashes ",lashes/3)
		check(measures[0][0]>145,"Opening too small %d"%i)
		check(measures[1][0]<10,"Eyes visible through closed lids %d"%i)
		for pose in measures:check(pose[1]<5,"Eye outside lids %d"%i)
		for prefix in ["beard","stubble"]:
			var name:String=prefix+str(i)
			if i==3 and prefix=="stubble":name=prefix
			check(ResourceLoader.exists(ROOT+name+".res"),"Missing "+name)
	var dir:=DirAccess.open(ROOT)
	for path in dir.get_files():
		if not path.ends_with(".res") or path=="skin112.res":continue
		var mesh:ArrayMesh=load(ROOT+path)
		for j in mesh.get_surface_count():
			var a:=mesh.surface_get_arrays(j)
			var pts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
			var joints:PackedInt32Array=a[Mesh.ARRAY_BONES]
			var compatible:=weights.size()==4*pts.size() and joints.size()==weights.size()
			check(compatible,"Invalid joint data "+path)
			if not compatible:continue
			for k in pts.size():
				var total:=0.
				for joint in range(4*k,4*k+4):
					if joints[joint]<0 or joints[joint]>=145:total=INF
					total+=weights[joint]
				if not pts[k].is_finite() or absf(total-1.)>.001:
					check(false,"Invalid skin "+path+" vertex "+str(k))
					break
	print("PLAYERS 112 failures ",failures)
	quit(1 if failures>0 else 0)
