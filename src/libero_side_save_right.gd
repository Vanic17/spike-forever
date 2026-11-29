extends "res://src/defense_roll_right80.gd"

static func shape(pose: Array[Transform3D], names: Array[String], parents: Array[int], time: float, contact: float, duration: float) -> Array[Transform3D]:
	return preload("res://src/libero_side_save.gd").lateral(pose,names,parents,time,contact,duration,-1.0)
