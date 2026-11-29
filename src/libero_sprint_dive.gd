extends "res://src/dive_motion41.gd"

static func shape(pose: Array[Transform3D], names: Array[String], parents: Array[int], time: float, contact: float, duration: float) -> Array[Transform3D]:
	var result := preload("res://src/dive_motion41.gd").shape(pose,names,parents,time,contact,duration)
	var lead := names.find("RightArm")
	var free := names.find("LeftArm")
	var hand := names.find("LeftHand")
	var chest := names.find("Spine1")
	var plant := _bell(time, maxf(0.0,contact-.39), contact-.17, contact-.026)
	var reach := _bell(time,maxf(0.0,contact-.21),contact,contact+.17)
	var brake := _bell(time,contact+.05,contact+.20,minf(duration,contact+.49))
	if chest >= 0:
		_rotate_subtree(result,parents,chest,Vector3.RIGHT,-.16*plant)
	if lead >= 0:
		_rotate_subtree(result,parents,lead,Vector3.RIGHT,-.21*reach)
	if free >= 0 and hand >= 0:
		var clear := smoothstep(.18,.40,result[hand].origin.y)
		_rotate_subtree(result,parents,free,Vector3.UP,(.28*plant-.19*brake)*clear)
	return result
