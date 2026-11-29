extends "res://src/defense_motion75.gd"
const SOURCE := "block"
static func shape(pose: Array[Transform3D], names: Array[String], parents: Array[int], time: float, contact: float, duration: float) -> Array[Transform3D]:
	return sculpt(pose,names,parents,time,contact,duration,0.0)

static func sculpt(pose: Array[Transform3D], names: Array[String], parents: Array[int], time: float, contact: float, duration: float, bias: float) -> Array[Transform3D]:
	var result := pose.duplicate()
	var load := Shape._bell(time,maxf(0,contact-.40),contact-.22,contact-.035)
	var landing := Shape._bell(time,contact+.055,contact+.24,minf(duration,contact+.58))
	for side in ["Left","Right"]:
		var arm := names.find(side+"Arm")
		if arm < 0: continue
		var sign := 1.0 if side=="Left" else -1.0
		Shape._rotate_subtree(result,parents,arm,Vector3.RIGHT,.28*load*(1.0+sign*bias*.45)-.17*landing)
		Shape._rotate_subtree(result,parents,arm,Vector3.BACK,sign*landing*.11+bias*load*.15)
	return result
