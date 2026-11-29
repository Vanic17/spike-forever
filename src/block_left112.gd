extends "res://src/defense_motion75.gd"
const SOURCE := "block_v26_01"
static func shape(pose: Array[Transform3D], names: Array[String], parents: Array[int], time: float, contact: float, duration: float) -> Array[Transform3D]:
	return preload("res://src/block_press112.gd").sculpt(pose,names,parents,time,contact,duration,-1.0)
