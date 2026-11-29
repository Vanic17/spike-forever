extends "res://src/defense_pancake80.gd"

static func shape(pose: Array[Transform3D],names: Array[String],parents: Array[int],time: float,contact: float,duration: float) -> Array[Transform3D]:
	var result := preload("res://src/defense_pancake80.gd").shape(pose,names,parents,time,contact,duration)
	var arm := names.find("LeftArm")
	var palm := names.find("LeftHand")
	var neck := names.find("Neck")
	var load := Shape._bell(time,maxf(0,contact-.29),contact-.13,contact)
	var watch := Shape._bell(time,contact+.04,contact+.28,minf(duration,contact+.60))
	if arm >= 0 and palm >= 0:
		var clear := smoothstep(.13,.36,result[palm].origin.y)
		Shape._rotate_subtree(result,parents,arm,Vector3.UP,.31*load*clear)
	if neck >= 0:
		Shape._rotate_subtree(result,parents,neck,Vector3.RIGHT,-.14*watch)
	return result
