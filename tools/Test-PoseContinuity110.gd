extends SceneTree
const Continuity=preload("res://src/visual_pose_continuity.gd")
var failures:=0
class Fixture:
	var clip_name:="idle"
	var animation_time:=0.0
	var looping:=true
	var reach_weight:=0.0
	var foot_weights:=[0.0,0.0]
class Clip:
	var contact_time:=1.0
func check(ok: bool,label: String)->void:
	if not ok: failures+=1;push_error(label)
func _initialize()->void:
	var old_enabled: bool=Continuity.enabled;Continuity.enabled=true
	var actor:=Fixture.new();var clip:=Clip.new()
	var filter:=Continuity.new(["Hips","Spine1","RightArm","RightHand","LeftUpLeg","LeftFoot"])
	var base: Array[Transform3D]=[]
	for i in 6: base.append(Transform3D.IDENTITY)
	filter.filter(actor,clip,base,1.0/60.0)
	var target:=base.duplicate();target[1]=Transform3D(Basis(Vector3.UP,1.1),Vector3.ZERO)
	actor.clip_name="ready";actor.animation_time=.02
	var filtered:=filter.filter(actor,clip,target,1.0/60.0)
	var raw_step: float=base[1].basis.get_rotation_quaternion().angle_to(target[1].basis.get_rotation_quaternion())
	var shown_step: float=base[1].basis.get_rotation_quaternion().angle_to(filtered[1].basis.get_rotation_quaternion())
	check(shown_step<raw_step*.45,"clip-switch angular step reduced")
	check(filtered[1].origin==target[1].origin,"positions remain authoritative")
	actor.looping=false;actor.animation_time=clip.contact_time;actor.clip_name="attack"
	var contact:=filter.filter(actor,clip,target,1.0/60.0)
	check(contact[1].basis.get_rotation_quaternion().angle_to(target[1].basis.get_rotation_quaternion())<.00001,"contact pose exact")
	actor.looping=true;actor.animation_time+=.2;actor.foot_weights[0]=1.0
	var leg_target:=target.duplicate();leg_target[4]=Transform3D(Basis(Vector3.RIGHT,.7),Vector3.ZERO)
	var planted:=filter.filter(actor,clip,leg_target,1.0/60.0)
	var planted_error: float=planted[4].basis.get_rotation_quaternion().angle_to(leg_target[4].basis.get_rotation_quaternion())
	print("POSE_CONTINUITY110 planted_error=",planted_error," kind=",filter.smooth_kind.get(4,-1))
	check(planted_error<.001,"planted leg exact")
	actor.animation_time-=.5
	var cut:=filter.filter(actor,clip,base,1.0/60.0)
	check(cut[1].basis.get_rotation_quaternion().angle_to(base[1].basis.get_rotation_quaternion())<.00001,"time rewind resets cache")
	Continuity.enabled=old_enabled
	print("POSE_CONTINUITY110 raw_step=",snapped(raw_step,.0001)," filtered_step=",snapped(shown_step,.0001)," reduction=",snapped(1.0-shown_step/raw_step,.001))
	print("POSE_CONTINUITY110 PASS" if failures==0 else "POSE_CONTINUITY110 FAIL "+str(failures))
	quit(failures)
