extends "res://src/defense_dive77.gd"

static func shape(pose: Array[Transform3D], names: Array[String], parents: Array[int], time: float, contact: float, duration: float) -> Array[Transform3D]:
	var result := prepare(pose,names,parents,time,contact,duration,1.0,true)
	var spine := names.find("Spine1")
	var neck := names.find("Neck")
	var brace := Shape._bell(time,maxf(0,contact-.32),contact-.13,contact-.025)
	var follow := Shape._bell(time,contact+.04,contact+.22,minf(duration,contact+.52))
	if spine >= 0:
		Shape._rotate_subtree(result,parents,spine,Vector3.RIGHT,.22*brace)
	if neck >= 0:
		Shape._rotate_subtree(result,parents,neck,Vector3.RIGHT,-.12*follow)
	return result
