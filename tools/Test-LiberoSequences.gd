extends SceneTree
const R=preload("res://src/libero_sequences.gd")
const L=preload("res://src/motion_prototypes.gd")
const Net=preload("res://src/online_state.gd")
func _initialize():
	call_deferred("run")
func run():
	var g=load("res://src/main.tscn").instantiate()
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	var p=g.players[0]
	var failures=[]
	var count=0
	for label:String in R.TAKES:
		var found:=false
		for serial in 50:
			if label.begins_with("dive"):
				found=R.dive(R.TAKES[label][0],serial)==label
			else:
				var x:=.7 if "left" in label else (-.7 if "right" in label else 0.)
				var kind:="block" if "cover" in label else "spike"
				var point:=Vector3(x,.8 if "low" in label else 1.15,0.)
				found=R.receive("",point,kind,.3 if "lift" in label else .85,4. if "slide" in label else 0.,serial)==label
			if found:break
		if not found:failures.append(label+" unreachable")
		var source:String=R.TAKES[label][0]
		var action:String=label.get_slice("_",0)
		if source.begins_with("fast_set"):action="fast_set"
		if L.Rally.KEYS.has(label):failures.append(label+" duplicate")
		if not g.clips.has(label) or not p.pose_tree.library.has_animation(label):
			failures.append(label)
			continue
		p.play("idle",1.,true)
		p.select_variant(action,label)
		var state=Net.decode(Net.encode(Net.capture(g)))
		if not Net.valid(state) or state.players[0].variants.get(action)!=label: failures.append(label+" network")
		var c=g.clips[label]
		var gap:=0.
		var change:=0.
		var visible:=0
		var samples:=0
		for i in range(-36,37):
			var t:float=clampf(c.contact_time+i/60.,0.,c.duration)
			var before=p.normalized_pose("source:"+source,t,false)
			var after=p.normalized_pose(action,t,false)
			var raw_a=p.raw_normalized_pose("source:"+source,t,false)
			var raw_b=p.raw_normalized_pose(action,t,false)
			for foot in ["LeftFoot","RightFoot"]:
				var index:int=c.names.find(foot)
				gap=maxf(gap,raw_a[index].origin.distance_to(raw_b[index].origin))
			var delta:=0.
			for joint in ["RightHand","LeftHand","LeftForeArm","RightForeArm","LeftFoot","RightFoot"]:
				var j:int=c.names.find(joint)
				var diff:float=before[j].origin.distance_to(after[j].origin)
				if not is_finite(diff):failures.append(label+" finite")
				if (i==0 and joint.ends_with("Foot")) or (i==0 and R.TAKES[label].size()>3 and (joint=="RightHand" or (joint=="LeftHand" and action not in ["power","float","attack"]))):
					gap=maxf(gap,diff)
				delta=maxf(delta,diff)
			change=maxf(change,delta)
			if delta>.08:visible+=1
			samples+=1
		print("TEST ",label," gap=",snappedf(gap,.0001)," travel=",snappedf(change,.001)," visible=",visible)
		if gap>.006 or change<.045:failures.append(label)
		count+=1
	var checks:=0
	g.incoming_kind="spike"
	g.incoming_power=.85
	for team in 2:
		g.server=1-team
		for rotation in 6:
			g.rotations[team]=rotation
			for i in range(team*6,team*6+6):
				var actor=g.players[i]
				actor.play("idle",1.,true)
				var found:=false
				for serial in 12:
					g.shot_serial=serial
					g.select_receive_pose(i,actor.position+Vector3(.53,1.14,0.))
					if R.TAKES.has(actor.variant_names.get("receive","")):
						found=true
						break
				if not found:failures.append([team,rotation,i])
				checks+=1
	print("ROLE CHECK ",checks)
	print("RALLY CHECK ",count," failures=",failures)
	if failures.is_empty() and count==17 and "--bake" in OS.get_cmdline_user_args():
		var lib=L.supplement(g.clips)
		if ResourceSaver.save(lib,L.LIBRARY_PATH,ResourceSaver.FLAG_COMPRESS)!=OK:failures.append("save")
		print("BAKED ",lib.get_animation_list().size())
	g.free()
	quit(0 if failures.is_empty() and count==17 else 1)