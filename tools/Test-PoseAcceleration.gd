extends SceneTree
const Accel=preload("res://src/pose_accel.gd")
const Mixer=preload("res://src/pose_animation_tree.gd")
const Transition=preload("res://src/motion_transition.gd")
var deviation:=0.
var total:=0
func compare(a:Array[Transform3D],b:Array[Transform3D]):
	for i in a.size():
		total+=1
		deviation=maxf(deviation,a[i].origin.distance_to(b[i].origin))
		for j in 3:deviation=maxf(deviation,a[i].basis[j].distance_to(b[i].basis[j]))

func _initialize():
	if not Accel.available():
		print("SKIP no local accelerator")
		quit(2 if "--require-native" in OS.get_cmdline_user_args() else 0)
		return
	var tree=Mixer.new()
	var transition=Transition.new()
	var a:Array[Transform3D]=[]
	var b:Array[Transform3D]=[]
	seed(7612)
	for i in 145:
		var parent:=(i-1)/2 if i else 0
		tree.parents.append(parent)
		tree.names.append(["Root","Hips","Spine","LeftUpLeg","RightUpLeg"][i] if i<5 else str(i))
		tree.lower_mask.append(int(i%3==0))
		tree.upper_mask.append(int(i%3==1))
		for buffer in [a,b]:
			var local:=Transform3D(Basis.from_euler(Vector3(randf(),randf(),randf())*3.),Vector3(randf(),randf(),randf())*.3)
			buffer.append(buffer[parent]*local if i else local)
	tree.topology=Accel.topology(tree.parents)
	transition.remember(b,.016)
	transition.remember(a,.016)
	transition.begin(tree,a,"receive",true)
	var n:=0
	for k in 24:
		var t:float=(k+.55)/25.
		for mode in 4:
			var torso:=.732 if mode==3 else -1.
			tree.accelerated=false
			var reference=tree.mix(a,b,t,mode==1,mode==2,torso)
			tree.accelerated=true
			compare(reference,tree.mix(a,b,t,mode==1,mode==2,torso))
			n+=1
		transition.accelerated=false
		var goal=transition.mix(b,tree.parents,t*.21,.21,k%2==0,t*6.)
		transition.accelerated=true
		compare(goal,transition.mix(b,tree.parents,t*.21,.21,k%2==0,t*6.))
		n+=1
	var calls:int=tree.native_mixes+transition.native_mixes
	var invalid:bool=ClassDB.class_call_static(Accel.CLASS,&"mix",a,b,[],tree.topology,tree.lower_mask,tree.upper_mask,Vector3.ONE)
	print("POSE calls ",calls," bones ",total," worst deviation ",deviation," malformed accepted ",invalid)
	tree.free()
	quit(0 if calls==n and is_finite(deviation) and deviation<.00002 and not invalid else 1)
