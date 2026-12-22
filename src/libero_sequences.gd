extends RefCounted

const Rig = preload("res://src/rally_performances.gd")
# Support clip, anticipation, torso at loading and release, free arm, exit time.
const TAKES = {
	"receive_guard_recoil":["receive_braced80",.16,Vector3(8,5,0),Vector3(-19,-8,6),24,.43],
	"receive_guard_fold":["receive_squat",.19,Vector3(12,-7,4),Vector3(13,15,-9),-18,.39],
	"receive_guard_lift":["receive_platform80",.23,Vector3(11,7,-4),Vector3(-9,6,3),-21,.36],
	"receive_guard_cover":["receive_step",.15,Vector3(17,-4,6),Vector3(9,-15,3),17,.32],
	"receive_guard_knee_left":["receive_knee80",.2,Vector3(7,14,9),Vector3(-10,-13,11),19,.5],
	"receive_guard_knee_right":["receive_knee_right80",.17,Vector3(11,-12,-6),Vector3(-14,8,-12),-21,.46],
	"receive_guard_slide_left":["receive_slide77",.21,Vector3(8,15,4),Vector3(-16,9,10),21,.57],
	"receive_guard_slide_right":["receive_slide_right77",.24,Vector3(12,-10,-6),Vector3(-12,-16,-7),-24,.54],
	"receive_guard_low_left":["receive_low76",.18,Vector3(15,9,7),Vector3(8,-16,5),16,.4],
	"receive_guard_low_right":["receive_low_right76",.2,Vector3(9,-14,-8),Vector3(13,9,-3),-18,.38],
	"dive_guard_side":["dive_libero_side",.24,Vector3(9,17,5),Vector3(-9,-12,8),24,.66],
	"dive_guard_side_right":["dive_libero_side_right",.21,Vector3(12,-14,-7),Vector3(-7,16,-6),-27,.61],
	"dive_guard_slide":["dive_libero_slide",.18,Vector3(7,9,8),Vector3(-11,-15,9),26,.69],
	"dive_guard_extend":["dive_libero_sprint",.25,Vector3(15,-7,3),Vector3(-8,7,3),-23,.58],
	"dive_guard_floor":["dive_libero_floor",.19,Vector3(8,13,-5),Vector3(-6,-8,4),22,.63],
	"dive_guard_roll":["dive_roll80",.17,Vector3(6,14,5),Vector3(-11,-19,6),-21,.64],
	"dive_guard_roll_right":["dive_roll_right80",.19,Vector3(10,-11,-7),Vector3(-8,17,-6),23,.67]
}

static func receive(previous:String, local:Vector3, kind:String, power:float, speed:float, serial:int)->String:
	if local.y<.59 or local.y>1.65 or absf(local.x)>1.35:return previous
	if kind not in ["spike","soft","block","net","shank","tip","serve"]:return previous
	var slot:=posmod(hash([serial,kind,"guard"]),10)
	if slot>=7:return previous
	if absf(local.x)>.38:
		var side:="_left" if local.x>0 else "_right"
		if speed>2.9 or absf(local.x)>.9:return "receive_guard_slide"+side
		if local.y<1.02 or kind in ["tip","block","net"]:return "receive_guard_low"+side
		return "receive_guard_knee"+side
	if kind in ["tip","shank","net","block"]:return "receive_guard_cover"
	if power>.66 and kind!="serve":return "receive_guard_recoil" if slot<4 else "receive_guard_fold"
	return "receive_guard_lift"

static func dive(source:String,serial:int)->String:
	if posmod(hash([serial,source]),4)==0:return source
	for key:String in TAKES:
		if TAKES[key][0]==source:return key
	return source

static func source_time(time:float,_contact:float,_duration:float)->float:
	return time

static func shape(p:Array[Transform3D],n:Array[String],b:Array[int],t:float,c:float,d:float,label:String)->Array[Transform3D]:
	var profile:Array=TAKES[label]
	var floor_play:=label.begins_with("dive")
	var load:=smoothstep(maxf(0.,c-profile[1]*1.8),c-profile[1],t)*(1.-smoothstep(c-profile[1],c-.055,t))
	var age:=t-c
	var end:=minf(profile[5],d-c)
	var exit:=smoothstep(.055,.18,age)*(1.-smoothstep(.18,end,age))
	var rise:=smoothstep(.18,.65*end,age)*(1.-smoothstep(.65*end,end,age))
	if load+exit+rise<.001:return p
	var clearance:=smoothstep(.24,.56,p[n.find("Spine2")].origin.y)
	var tilt:Vector3=profile[2]*load+profile[3]*exit
	tilt.x+=rise*8.
	if floor_play:tilt*=clearance
	Rig.turn(p,n,b,"Spine1",Vector3.RIGHT,tilt.x)
	Rig.turn(p,n,b,"Spine2",Vector3.UP,tilt.y)
	Rig.turn(p,n,b,"Spine2",Vector3.BACK,tilt.z)
	Rig.turn(p,n,b,"Neck",Vector3.UP,-.7*tilt.y)
	Rig.turn(p,n,b,"Neck",Vector3.RIGHT,-.65*tilt.x)
	for side:String in ["Left","Right"]:
		var sign_side:=1. if side=="Left" else -1.
		var free:bool=sign_side*profile[4]>0.
		var room:=smoothstep(.14,.46,p[n.find(side+"Hand")].origin.y)
		var flare:float=absf(profile[4])*(load*.62+exit*(1. if free else .27))
		Rig.turn(p,n,b,side+"Arm",Vector3.BACK,sign_side*flare*room)
		Rig.turn(p,n,b,side+"Arm",Vector3.RIGHT,(12.*load+profile[4]*exit-9.*rise)*room)
		Rig.turn(p,n,b,side+"ForeArm",Vector3.RIGHT,-17.*rise*room)
	return p
