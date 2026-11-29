extends "res://src/defense_roll80.gd"

static func shape(pose: Array[Transform3D], names: Array[String], parents: Array[int], time: float, contact: float, duration: float) -> Array[Transform3D]:
	return lateral(pose,names,parents,time,contact,duration,1.0)

static func lateral(pose: Array[Transform3D], names: Array[String], parents: Array[int], time: float, contact: float, duration: float, side: float) -> Array[Transform3D]:
	var result := preload("res://src/defense_roll80.gd").shape(pose,names,parents,time,contact,duration)
	var chest := names.find("Spine1")
	var neck := names.find("Neck")
	var load := Shape._bell(time,maxf(0.0,contact-.31),contact-.14,contact-.02)
	var tuck := Shape._bell(time,contact+.06,contact+.24,minf(duration,contact+.58))
	if chest >= 0:
		Shape._rotate_subtree(result,parents,chest,Vector3.BACK,side*.23*load)
	if neck >= 0:
		Shape._rotate_subtree(result,parents,neck,Vector3.RIGHT,.20*tuck)
	return result
