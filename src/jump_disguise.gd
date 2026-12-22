extends RefCounted

const Original = preload("res://src/set_disguise_motion81.gd")
const Rig = preload("res://src/rally_performances.gd")
const Arms = preload("res://src/defense_platform80.gd")
const FRONT = "set_disguise_front"
const BACK = "set_disguise_back"
const CLIPS = [FRONT, BACK]
var backward:bool

func _init(back:bool):
	backward=back

func source_time(t:float,_contact:float,_duration:float)->float:
	return t

func shape(p:Array[Transform3D], names:Array[String], parents:Array[int], t:float, c:float, d:float)->Array[Transform3D]:
	var age:=t-c
	if age<-.5 or age>.64:return p
	var load:=smoothstep(-.5,-.21,age)*(1.-smoothstep(-.175,-.03,age))
	var release:=smoothstep(-.018,.115,age)*(1.-smoothstep(.15,.43,age))
	var weight:=smoothstep(-.173,-.026,age)*(1.-smoothstep(.195,minf(.64,d-c),age))
	var center:=p[names.find("RightHand")].origin
	center.x=p[names.find("Hips")].origin.x
	center.y-=.07
	Rig.turn(p,names,parents,"Spine2",Vector3.UP,-19.*load)
	Rig.turn(p,names,parents,"RightArm",Vector3.UP,24.*load)
	Rig.turn(p,names,parents,"RightForeArm",Vector3.RIGHT,-18.*load)
	Rig.turn(p,names,parents,"LeftArm",Vector3.RIGHT,-13.*load)
	Rig.turn(p,names,parents,"Neck",Vector3.UP,14.*load)
	if weight<=0.:return p
	var reference:=Original.set_pose(clampf(age*1.25,-.14,.27))
	var result:Array[Transform3D]=p.duplicate()
	for i in range(names.find("Spine"),p.size()):
		if not Original.Shape._descendant(i,names.find("Spine"),parents):continue
		var parent:=parents[i]
		var local:=p[parent].affine_inverse()*p[i]
		var target:=reference[parent].affine_inverse()*reference[i]
		local.basis=Basis(local.basis.get_rotation_quaternion().slerp(target.basis.get_rotation_quaternion(),weight))
		result[i]=result[parent]*local
	var angle:=(-19. if backward else 9.)*release
	Rig.turn(result,names,parents,"Spine1",Vector3.RIGHT,angle)
	Rig.turn(result,names,parents,"Neck",Vector3.RIGHT,-.55*angle)
	var gather:=smoothstep(-.12,-.025,age)*(1.-smoothstep(.018,.085,age))
	for side in ["Left","Right"]:
		var goal:=center+Vector3(.105 if side=="Left" else -.105,0,0)
		Arms.arm(result,names,parents,side,goal,gather,false)
		Rig.turn(result,names,parents,side+"Arm",Vector3.RIGHT,(-17. if backward else 12.)*release)
		Rig.turn(result,names,parents,side+"Hand",Vector3.RIGHT,(-13. if backward else 16.)*release)
	return result
