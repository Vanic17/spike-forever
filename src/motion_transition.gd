extends RefCounted
## Continue the displayed composite's joint velocities across a change of action.
## Samples are taken before IK and secondary layers. Their corrections must not
## be baked into the outgoing pose and then applied a second time.
const Accel=preload("res://src/pose_accel.gd")
var topology:=PackedInt32Array()
var accelerated:=Accel.available()
var native_mixes:=0
var previous: Array[Transform3D]=[]
var current: Array[Transform3D]=[]
var interval:=0.
var start: Array[Transform3D]=[]
var angular:=PackedVector3Array()
var linear:=PackedVector3Array()
var legs:=PackedByteArray()
var upper:=PackedByteArray()
var moving_out:=false
var rising:=false

func reset():
	previous=[]
	current=[]
	start=[]
	interval=0.

func remember(pose: Array[Transform3D], dt:float):
	previous=current
	current=pose.duplicate()
	interval=dt

func begin(clip, fallback:Array[Transform3D], action:String, looped:bool):
	var base:=current if current.size()==fallback.size() else fallback
	var valid:=previous.size()==base.size() and interval>.0005 and interval<.085
	moving_out=looped
	rising=action in ["receive","dive","recovery","block","attack","dump","set","fast_set","power","float"]
	start.resize(base.size())
	angular.resize(base.size())
	linear.resize(base.size())
	if legs.size()!=base.size():
		topology=Accel.topology(clip.parents)
		legs.resize(base.size())
		upper.resize(base.size())
		for i in base.size():
			var parent:int=clip.parents[i]
			var child:=parent>=0 and parent<i
			legs[i]=1 if clip.names[i] in ["LeftUpLeg","RightUpLeg"] or (child and legs[parent]) else 0
			upper[i]=1 if clip.names[i]=="Spine" or (child and upper[parent]) else 0
	for i in base.size():
		var parent:int=clip.parents[i]
		var child:=parent>=0 and parent<i
		var b:=base[parent].affine_inverse()*base[i] if child else base[i]
		start[i]=b
		angular[i]=Vector3.ZERO
		linear[i]=Vector3.ZERO
		if not valid:continue
		var a:=previous[parent].affine_inverse()*previous[i] if child else previous[i]
		var dq:Quaternion=b.basis.get_rotation_quaternion()*a.basis.get_rotation_quaternion().inverse()
		var v:=Vector3(dq.x,dq.y,dq.z)*(2.*signf(dq.w)/interval)
		angular[i]=v.limit_length(9. if legs[i] else 7.)
		# Only root translation carries momentum. Extrapolating the small
		# differences between child offsets would stretch the limbs.
		if not child or clip.names[i]=="Hips":
			linear[i]=((b.origin-a.origin)/interval).limit_length(2.5)

func mix(target:Array[Transform3D], parents:Array[int], elapsed:float, duration:float, looped:bool, pace:float) -> Array[Transform3D]:
	if start.size()!=target.size() or elapsed>=duration:return target
	var result:Array[Transform3D]=[]
	result.resize(start.size())
	# The plant can precede the arm swing. On the way out, allow the legs
	# to pick up the route while the arms are still decelerating.
	var drive:=smoothstep(.42,3.8,pace)
	var lower_time:=duration*(1.-drive*(.25 if looped else .12))
	var upper_time:=duration*(1.-(.10*drive if moving_out and not looped else 0.))
	var lower:=smoothstep(0.,lower_time,elapsed)
	var body:=smoothstep(0.,duration,elapsed)
	var chest:=smoothstep(0.,upper_time,elapsed)
	var momentum:=minf(.070,duration*(.32 if rising else .38))
	var coast:=momentum*(1.-exp(-elapsed/maxf(momentum,.001)))
	if accelerated:
		if ClassDB.class_call_static(Accel.CLASS,&"mix",start,target,result,topology,legs,upper,Vector3(body,lower,chest),angular,linear,coast):
			native_mixes+=1
			return result
		accelerated=false
	for i in target.size():
		var parent:=parents[i]
		var child:=parent>=0 and parent<i
		var goal:=target[parent].affine_inverse()*target[i] if child else target[i]
		var weight:=lower if legs[i] else (chest if upper[i] else body)
		var entry:=start[i]
		var w:=angular[i]
		var rotation:=entry.basis.get_rotation_quaternion()
		if w.length_squared()>.0001:
			var speed:=w.length()
			rotation=Quaternion(w/speed,speed*coast)*rotation
		var local:=Transform3D(Basis(rotation.slerp(goal.basis.get_rotation_quaternion(),weight)),(entry.origin+linear[i]*coast).lerp(goal.origin,weight))
		result[i]=result[parent]*local if child else local
	return result
