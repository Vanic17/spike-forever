extends RefCounted
## Render-only continuity for local skinning rotations.  The authoritative
## sampled pose remains untouched, so contacts, planted feet and replay clocks
## still use Avatar.last_pose exactly as before.

static var enabled := DisplayServer.get_name() != "headless" \
	and "--graphics-classic-baseline" not in OS.get_cmdline_user_args() \
	and "--graphics-v109" not in OS.get_cmdline_user_args()

var names: Array[String]
var shown: Array[Transform3D] = []
var smooth_kind: Dictionary[int,int] = {} # 1 upper, 2 left leg, 3 right leg
var contact_arm: Dictionary[int,bool] = {}
var last_clip := ""
var last_time := 0.0
var initialized := false

func _init(bone_names: Array[String]) -> void:
	names = bone_names
	for i in names.size():
		var joint: String=names[i]
		# Root/Hips is deliberately excluded: rotating it after the foot solver
		# would move both planted chains. Facial/accessory bones are also excluded.
		if joint in ["Spine","Spine1","Spine2","Neck","Head","LeftShoulder","RightShoulder","LeftArm","RightArm","LeftForeArm","RightForeArm","LeftHand","RightHand"]:
			smooth_kind[i]=1
			if "Shoulder" in joint or "Arm" in joint or "Hand" in joint: contact_arm[i]=true
		elif joint in ["LeftUpLeg","LeftLeg"]: smooth_kind[i]=2
		elif joint in ["RightUpLeg","RightLeg"]: smooth_kind[i]=3

func reset_to(pose: Array[Transform3D], clip_name: String, time: float) -> Array[Transform3D]:
	shown = pose.duplicate()
	last_clip = clip_name
	last_time = time
	initialized = true
	return shown

func filter(actor, clip, pose: Array[Transform3D], dt: float) -> Array[Transform3D]:
	if not enabled or pose.is_empty(): return pose
	# A large frame gap/time rewind is a cut, replay seek or resumed window.
	# Align immediately so no stale pose leaks into the new shot.
	var rewound: bool=actor.clip_name == last_clip and actor.animation_time < last_time - .08
	if not initialized or dt <= 0.0 or dt > .085 or rewound or shown.size() != pose.size():
		return reset_to(pose,actor.clip_name,actor.animation_time)
	var switched: bool=actor.clip_name != last_clip
	var at_contact: bool=not actor.looping and absf(actor.animation_time-clip.contact_time) < .105
	var action_reach: bool=actor.reach_weight > .12
	var result: Array[Transform3D] = pose.duplicate()
	for i in smooth_kind:
		var target: Transform3D=pose[i]
		var previous: Transform3D=shown[i]
		var kind: int=smooth_kind[i]
		var snap: bool=at_contact or (action_reach and contact_arm.has(i)) or (kind==2 and actor.foot_weights[0]>=.08) or (kind==3 and actor.foot_weights[1]>=.08)
		var angle: float=previous.basis.get_rotation_quaternion().angle_to(target.basis.get_rotation_quaternion())
		# Tiny authored motion passes through untouched. Only visible pose steps are
		# rounded, with a shorter settling time during a genuine clip transition.
		if not snap and (switched or angle > .055):
			var rate: float=18.0 if switched else 26.0
			var alpha: float=1.0-exp(-minf(dt,.04)*rate)
			var q: Quaternion=previous.basis.get_rotation_quaternion().slerp(target.basis.get_rotation_quaternion(),alpha)
			result[i]=Transform3D(Basis(q),target.origin)
	shown=result
	last_clip=actor.clip_name
	last_time=actor.animation_time
	return result
