extends RefCounted

const Rig = preload("res://src/dive_motion41.gd")
# Support, shoulder turn, lateral lean, preparation, follow-through, stance width.
const TAKES := {
	"receive_offset": ["receive_front75", 23., -7., .27, -10., .74],
	"receive_inside": ["receive_step", -19., 6., .22, -15., .70],
	"receive_seam": ["receive_knee80", 14., -11., .19, 6., .82],
	"receive_libero": ["receive_platform80", -12., 4., .26, -6., .68],
	"receive_hip_save": ["receive_knee_right80", -17., 12., .16, 8., .86],
	"receive_cover": ["receive_low", 7., -4., .14, -17., .73],
	"receive_turn_save": ["receive_step", 18., -9., .18, -11., .78],
	"receive_rebound": ["receive_squat", -9., 7., .15, -13., .72],
	"receive_heavy": ["receive_braced80", 5., -4., .17, 15., .76],
	"receive_body": ["receive_platform80", -5., 3., .13, 9., .66],
}

static func choose(local:Vector3, kind:String, power:float, speed:float, serial:int, previous:String)->String:
	if local.y<.64 or local.y>1.62: return previous
	var slot:=posmod(hash([serial,kind]),10)
	var lateral:=absf(local.x)
	if lateral>.95 and local.y<1.17:
		return "receive_seam" if local.x>0 else "receive_hip_save"
	if slot>=7 and lateral<.6: return previous
	if kind in ["block","net","shank","tip"]:
		if local.z>.45: return "receive_cover"
		return "receive_turn_save" if local.x>.25 else "receive_rebound"
	if power>.79 and lateral<.5:
		return "receive_body" if local.y>1.22 or slot<3 else "receive_heavy"
	if lateral>.33:
		if local.x>0: return "receive_turn_save" if speed>2.7 else "receive_offset"
		return "receive_inside" if speed>1.6 else "receive_libero"
	if kind=="serve":return "receive_libero" if slot<4 else "receive_inside"
	return "receive_cover" if local.z>.4 else "receive_body"

static func source_time(time:float, _c:float, _d:float)->float:
	return time

static func shape(p:Array[Transform3D], names:Array[String], parents:Array[int], t:float, c:float, d:float, label:String)->Array[Transform3D]:
	var profile:Array=TAKES[label]
	var lead:float=profile[3]
	var gather:=Rig._bell(t,maxf(0.,c-lead*1.8),c-lead,c-.02)
	var contact:=Rig._bell(t,maxf(0.,c-lead*1.55),c,minf(d,c+.32))
	var release:=Rig._bell(t,c,c+.115,minf(d,c+.34))
	var reset:=Rig._bell(t,c+.09,c+.24,minf(d,c+.46))
	var yaw:float=deg_to_rad(profile[1])*(contact+.24*gather-.37*reset)
	var roll:float=deg_to_rad(profile[2])*(contact+.45*release)
	Rig._rotate_subtree(p,parents,names.find("Spine1"),Vector3.UP,yaw)
	Rig._rotate_subtree(p,parents,names.find("Spine2"),Vector3.BACK,roll)
	Rig._rotate_subtree(p,parents,names.find("Neck"),Vector3.UP,-.84*yaw)
	Rig._rotate_subtree(p,parents,names.find("Neck"),Vector3.BACK,-.7*roll)
	for side in ["Left","Right"]:
		var sign_side:=1. if side=="Left" else -1.
		var arm:=names.find(side+"Arm")
		var draw:float=deg_to_rad(profile[4])*release
		Rig._rotate_subtree(p,parents,arm,Vector3.RIGHT,.19*gather+draw)
		Rig._rotate_subtree(p,parents,arm,Vector3.BACK,sign_side*(.15*gather+.24*reset))
		Rig._rotate_subtree(p,parents,names.find(side+"ForeArm"),Vector3.RIGHT,-.21*reset)
	return p