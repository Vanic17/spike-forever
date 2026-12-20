extends SceneTree
# A deterministic local-rotation input including capture jitter, fast
# reversals, a discontinuous change of source, IK and a planted leg.
const Filter=preload("res://src/visual_pose_continuity.gd")
class Athlete:
	var clip_name:="run"
	var animation_time:=0.
	var looping:=true
	var reach_weight:=0.
	var foot_weights:=[0.,0.]
class Stroke:
	var contact_time:=.86
var failures:=0
func check(ok:bool,reason:String):
	if not ok:
		failures+=1
		push_error(reason)
func uneven_cadence():
	# Variable presentation rate, followed by a seek and a paused frame.
	var filter:=Filter.new(["Hips","Spine1","RightHand","LeftLeg"])
	var actor:=Athlete.new()
	var clip:=Stroke.new()
	var intervals:=[.00694,.0125,.00833,.011,.021,.009,.007,.0167]
	var elapsed:=0.
	var peak:=0.
	for i in 200:
		var dt:float=intervals[i%intervals.size()]
		elapsed+=dt
		actor.animation_time=elapsed
		var goal:=.55*sin(elapsed*6.2)
		var pose:Array[Transform3D]=[]
		for j in 4:pose.append(Transform3D(Basis(Vector3.UP,goal),Vector3.ZERO))
		var shown:=filter.filter(actor,clip,pose,dt)
		var angle:=shown[2].basis.get_euler().y
		check(is_finite(angle),"Invalid angle at variable frame rate")
		peak=maxf(peak,absf(angle-goal))
	check(rad_to_deg(peak)<5.,"Output lag on uneven frames")
	var cut:Array[Transform3D]=[]
	for j in 4:cut.append(Transform3D(Basis(Vector3.RIGHT,1.),Vector3.UP))
	actor.animation_time=.05
	check(filter.filter(actor,clip,cut,.008)==cut,"Stale rotation on rewind")
	cut[2]=Transform3D.IDENTITY
	check(filter.filter(actor,clip,cut,.20)==cut,"Stale rotation on resume")
	print("IRREGULAR peak error ",rad_to_deg(peak)," degrees")
func _initialize():
	Filter.enabled=true
	uneven_cadence()
	var label:="sample"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--label="):label=arg.trim_prefix("--label=")
	var results:={}
	var common:={}
	for fps in [30,60,120,240]:
		var filter:=Filter.new(["Hips","Spine1","RightHand","LeftLeg"])
		var actor:=Athlete.new()
		var clip:=Stroke.new()
		var dt:=1./float(fps)
		var prev:=0.
		var speed:=0.
		var peak_change:=0.
		var rms:=0.
		var lag:=0.
		var lag_count:=0
		var lag_peak:=0.
		var exact:=0
		var mutable:=0
		var trajectory:=PackedFloat32Array()
		for i in range(fps*3+1):
			var t:=i*dt
			var goal:=.55*sin(t*7.1)+.135*sin(t*12.3)+.014*sin(t*60.)
			if t>=1.:
				goal+=.48
				actor.clip_name="shuffle_left"
			if t>=1.8:
				actor.clip_name="attack"
				actor.looping=false
			actor.animation_time=t-(1.8 if t>=1.8 else (1. if t>=1. else 0.))
			var planted:=t>1.3 and t<1.6
			actor.foot_weights[0]=1. if planted else 0.
			var reaching:=t>=2.4 and t<2.8
			actor.reach_weight=1. if reaching else 0.
			var source:Array[Transform3D]=[]
			for j in 4:source.append(Transform3D(Basis(Vector3.UP,goal),Vector3(float(j),t,0.)))
			var original:=source.duplicate()
			var frame:=filter.filter(actor,clip,source,dt)
			if source!=original:mutable+=1
			check(frame[0]==original[0],"Root changed")
			if planted:check(frame[3]==original[3],"Planted leg changed")
			if reaching:
				check(frame[1]==original[1] and frame[2]==original[2],"IK changed")
				exact+=1
			var angle:=frame[2].basis.get_euler().y
			if i%(fps/30)==0:trajectory.append(angle)
			if i>1:
				var vel:=(angle-prev)/dt
				if t>=.96 and t<1.26:peak_change=maxf(peak_change,absf(vel-speed))
				if t>.2 and t<.96 or t>1.28 and t<2.32:
					lag+=pow(angle-goal,2.)
					lag_peak=maxf(lag_peak,absf(angle-goal))
					rms+=pow((vel-speed)/dt,2.)
					lag_count+=1
				speed=vel
			prev=angle
		check(mutable==0,"The render filter modified a source buffer")
		check(peak_change<5.5,"Discontinuity on source change")
		check(rad_to_deg(lag_peak)<6.,"Excessive rotation lag")
		common[fps]=trajectory
		results[fps]={"switch_delta_rad_s":peak_change,"accel_rms":sqrt(rms/lag_count),"rms_error_deg":rad_to_deg(sqrt(lag/lag_count)),"peak_error_deg":rad_to_deg(lag_peak),"exact_ik_frames":exact,"mutated_inputs":mutable}
	for fps in [30,60,120]:
		var peak:=0.
		for j in common[fps].size():
			peak=maxf(peak,absf(common[fps][j]-common[240][j]))
		check(rad_to_deg(peak)<float({30:10.,60:5.,120:2.}[fps]),"Frame-rate drift")
		results[fps]["vs240_peak_deg"]=rad_to_deg(peak)
	var path:="res://docs/"+label+".json"
	FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify(results,"  "))
	print("MOTION TEST ",results)
	quit(failures)
