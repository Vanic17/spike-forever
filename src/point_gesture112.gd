extends RefCounted
const Shape = preload("res://src/dive_motion41.gd")

static func pose(actor, transforms: Array[Transform3D], names: Array[String], parents: Array[int]) -> Array[Transform3D]:
	var age: float = actor.point_gesture_age
	var weight := Shape._bell(age,0.0,.28,.91)
	if weight<=0 or actor.point_gesture==0: return transforms
	var result := transforms.duplicate()
	var side := "Right" if actor.point_gesture%2==1 else "Left"
	var arm := names.find(side+"Arm")
	var elbow := names.find(side+"ForeArm")
	if arm>=0:
		Shape._rotate_subtree(result,parents,arm,Vector3.RIGHT,-weight*(1.10 if actor.point_gesture<=2 else .63))
	if elbow>=0:
		Shape._rotate_subtree(result,parents,elbow,Vector3.RIGHT,-weight*.68)
	if actor.point_gesture>=5:
		var other := names.find("LeftArm" if side=="Right" else "RightArm")
		if other>=0: Shape._rotate_subtree(result,parents,other,Vector3.RIGHT,-weight*.85)
	return result
