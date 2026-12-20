extends SceneTree
# Confirm sign and scale for iris aiming on both halves of each eye mesh.
func _initialize():
	var errors:=0
	for model in ["eyes","field_eyes"]:
		var mesh:ArrayMesh=load("res://assets/art/players112/"+model+".res")
		var a:=mesh.surface_get_arrays(0)
		var points:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
		var mm:PackedVector2Array=a[Mesh.ARRAY_TEX_UV2]
		for side in [-1,1]:
			var offset:=Vector2.ZERO
			var axis:=Vector2.ZERO
			var squares:=Vector2.ZERO
			var n:=0
			for i in points.size():
				if signf(points[i].x)!=side or mm[i].length()>5.:continue
				var local:=mm[i]*Vector2(side,1.)
				var xy:=(uv[i]-Vector2(.5,.501))*2.
				axis+=xy*local
				squares+=xy*xy
				offset+=local
				n+=1
			var slope:=axis/squares
			print("EYE ",model," side ",side," sample ",n," mm/unit ",slope)
			if n<5 or slope.x<5. or slope.y> -5.:errors+=1
	quit(errors)
