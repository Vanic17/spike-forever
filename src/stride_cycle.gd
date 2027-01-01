extends RefCounted
## A stride is cyclic in distance. Join two *moving* samples across the seam,
## and choose a support phase from the feet, not just the requested gait name.
const MOVING := ["walk","run","shuffle_left","shuffle_right","wall_shuffle_left","wall_shuffle_right","cross_left","cross_right","backwalk","backpedal"]
const SAMPLES := 20
const FEATURES := 7
static var signatures := {}

static func sample(actor, action: String, time: float) -> Array[Transform3D]:
	var clip=actor.source_clips[action.trim_prefix("source:")] if action.begins_with("source:") else actor.clips[action]
	var duration:float=maxf(.001,clip.duration)
	var overlap:=minf(.165, duration*.155)
	var phase:=fposmod(time,duration)/duration
	var cursor:=phase*(duration-overlap)+overlap*.5
	if cursor>=overlap and cursor<=duration-overlap:
		return actor.normalized_pose(action,cursor,false)
	var head:=cursor if cursor<overlap else cursor-duration+overlap
	var a:Array[Transform3D]=actor.normalized_pose(action,duration-overlap+head,false)
	var b:Array[Transform3D]=actor.normalized_pose(action,head,false)
	return actor.blend_hierarchy(a,b,smoothstep(0.,overlap,head),clip.parents)

# Shared, root-relative database. Build while loading the rig, never on a
# direction change in live play. Only the feature vectors survive loading.
static func prepare(actor):
	for action in MOVING:
		if actor.clips.has(action): features(actor,action,actor.clips[action])
	for name in ["run_scan","run_drive"]:
		if actor.source_clips.has(name): features(actor,"source:"+name,actor.source_clips[name])

static func features(actor, action:String, clip) -> PackedVector3Array:
	var key:int=clip.get_instance_id()
	if signatures.has(key):return signatures[key]
	var indices:=PackedInt32Array()
	for name in ["LeftFoot","RightFoot","LeftLeg","RightLeg","LeftToeBase","RightToeBase","Hips"]:
		var id:int=clip.names.find(name)
		if id<0:return PackedVector3Array()
		indices.append(id)
	var bank:=PackedVector3Array()
	for j in SAMPLES:
		var pose:=sample(actor,action,clip.duration*float(j)/SAMPLES)
		for index in indices:bank.append(pose[index].origin)
	signatures[key]=bank
	return bank

# Search phase AND take for runs. Use the actual support foot, swing direction
# and a short forecast. The forecast is a query only, never a steering command.
static func best_time(actor, action:String, select_run:=false) -> float:
	var prev:Array[Transform3D]=actor.last_pose
	if prev.is_empty():return 0.
	var clip=actor.clips[action]
	var candidates:=[action]
	if select_run and action=="run" and actor.source_clips.has("run_drive") and actor.source_clips.has("run_scan"):
		candidates=["source:run_drive","source:run_scan"]
	var frame:Transform3D=actor.pose_world84()
	var inverse:=frame.basis.inverse()
	var local:Vector3=inverse*actor.velocity
	var direction:Vector3=inverse*(actor.target-actor.global_position)
	var ahead:Vector3=local*.115+(inverse*actor.acceleration).limit_length(18.)*.006
	if direction.dot(local)>0.:ahead=ahead.lerp(direction.limit_length(ahead.length()),.36)
	var sprint:=smoothstep(2.35,4.25,ahead.length()/.115)
	if actor.pin_run104:sprint=1.
	var best:=INF
	var cursor:=0.
	var chosen:=action
	var ids:=PackedInt32Array()
	for name in ["LeftFoot","RightFoot","LeftLeg","RightLeg","LeftToeBase","RightToeBase","Hips"]:
		var id:int=clip.names.find(name)
		if id<0 or id>=prev.size():return 0.
		ids.append(id)
	var swing: Array[Vector3]=[]
	for side in 2:
		var velocity:Vector3=inverse*actor.balance.ankle_rate[side] if actor.balance.foot_init[side] else Vector3.ZERO
		swing.append((velocity-local).limit_length(5.))
	for take in candidates:
		var source=actor.source_clips[take.trim_prefix("source:")] if take.begins_with("source:") else clip
		var samples:=features(actor,take,source)
		if samples.is_empty():continue
		var stride:float=source.duration/clampf(local.length()/maxf(.1,source.travel_speed),.25,2.2)
		var frames:=clampi(roundi(.115*SAMPLES/stride),1,6)
		var seconds:=frames*stride/SAMPLES
		var bias:=0.
		if candidates.size()>1:bias=.042*(1.-sprint if take=="source:run_drive" else sprint)
		for j in SAMPLES:
			var k:=j*FEATURES
			var before:=((j+SAMPLES-1)%SAMPLES)*FEATURES
			var after:=((j+1)%SAMPLES)*FEATURES
			var future:=((j+frames)%SAMPLES)*FEATURES
			var cost:=bias+.48*prev[ids[6]].origin.distance_squared_to(samples[k+6])
			for side in 2:
				var hold:float=actor.foot_weights[side]
				cost+=prev[ids[side]].origin.distance_squared_to(samples[k+side])*(1.+hold)
				cost+=.4*prev[ids[side+2]].origin.distance_squared_to(samples[k+side+2])
				var v:=(samples[after+side]-samples[before+side])*(.5*SAMPLES/stride)
				cost+=.0016*minf(20.,v.distance_squared_to(swing[side]))
				var toe:=k+side+4
				var drift:=samples[future+side+4]-samples[toe]+ahead*(seconds/.115)
				cost+=hold*(.42*minf(.20,drift.length_squared())+.16*absf(samples[toe].y-.055))
			if cost<best:
				best=cost
				cursor=float(j)*source.duration/SAMPLES
				chosen=take
	if chosen.begins_with("source:"):actor.select_variant(action,chosen.trim_prefix("source:"))
	return cursor
