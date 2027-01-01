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
var previous_target: Array[Quaternion] = []
var angular_velocity := PackedVector3Array()
var displayed: Array[Quaternion] = []
var response := PackedFloat32Array()
var transition_duration := .205
var transition_age := 0.0
var last_clip := ""
var last_time := 0.0
var initialized := false
var legs_solved := false

func _init(bone_names: Array[String]) -> void:
	names = bone_names
	previous_target.resize(names.size())
	displayed.resize(names.size())
	angular_velocity.resize(names.size())
	response.resize(names.size())
	for i in names.size():
		var joint: String=names[i]
		# Root/Hips is deliberately excluded: rotating it after the foot solver
		# would move both planted chains. Facial/accessory bones are also excluded.
		if joint in ["Spine","Spine1","Spine2","Neck","Head","LeftShoulder","RightShoulder","LeftArm","RightArm","LeftForeArm","RightForeArm","LeftHand","RightHand"]:
			smooth_kind[i]=1
			response[i]=76. if joint in ["Neck","Head"] else (125. if "Hand" in joint or "Arm" in joint else 87.)
		elif joint in ["LeftUpLeg","LeftLeg"]: smooth_kind[i]=2
		elif joint in ["RightUpLeg","RightLeg"]: smooth_kind[i]=3
		if smooth_kind.get(i,0)>=2:response[i]=145.

func reset_to(pose: Array[Transform3D], clip_name: String, time: float) -> Array[Transform3D]:
	shown = pose.duplicate()
	transition_age=.25
	for i in smooth_kind:
		var q:=pose[i].basis.get_rotation_quaternion()
		previous_target[i]=q
		displayed[i]=q
		angular_velocity[i]=Vector3.ZERO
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
	# Release smoothing progressively before IK or contact takes ownership.
	# Match the display skeleton to the physical pose throughout the contact window.
	var motion_weight := 1.0 if actor.looping else smoothstep(.105,.205,absf(actor.animation_time-clip.contact_time))
	var reach := 1.0-smoothstep(.18,.95,actor.reach_weight)
	if actor.clip_name=="block" or (legs_solved and actor.looping and actor.reach_action!=actor.clip_name):
		# A blocker owns the ball target throughout the jump, but the
		# authored hand pose only has to be exact around the interception.
		reach=1.
	var upper := motion_weight * reach
	var left := motion_weight * (1.0-smoothstep(.0,.08,actor.foot_weights[0]))
	var right := motion_weight * (1.0-smoothstep(.0,.08,actor.foot_weights[1]))
	# Continuous critically damped tracking in the target tangent space.
	# Treat adjacent animation samples as a ramp. At an actual clip cut
	# carry the previous angular velocity, never the delta across the cut.
	if switched:
		transition_age=0.
		transition_duration=.205
		if last_clip in ["dive","recovery","receive"] and actor.looping:
			transition_duration=.145
		elif last_clip=="block":
			transition_duration=.255
		elif actor.clip_name=="receive":
			# The platform already follows a wrist arc. Limit extra lag
			# before the shared exact 100 ms contact window.
			transition_duration=.070
		elif actor.clip_name=="attack":
			transition_duration=clampf(clip.contact_time-actor.animation_time-.105,.085,.19)
	var transition:=smoothstep(.015,transition_duration,transition_age)
	transition_age+=dt
	var inv_dt:=1./maxf(dt,.00001)
	var result:=pose.duplicate()
	for i in smooth_kind:
		var kind: int=smooth_kind[i]
		if legs_solved and kind>=2:continue
		var influence := upper if kind==1 else (left if kind==2 else right)
		var target := pose[i]
		var q := target.basis.get_rotation_quaternion()
		var old:=previous_target[i]
		previous_target[i]=q
		if influence<=.0001:
			displayed[i]=q
			angular_velocity[i]=Vector3.ZERO
			continue
		var previous:=displayed[i]
		if absf(previous.dot(q))>.99999995 and angular_velocity[i].length_squared()<.0001:
			displayed[i]=q
			angular_velocity[i]=Vector3.ZERO
			continue
		# Quaternion and its negation encode the same rotation. Keep the
		# sign on a single hemisphere before computing small-angle offsets.
		var step:=q*old.inverse()
		var jump:=switched or absf(step.w)<.94
		var speed:=Vector3.ZERO
		if not jump:
			speed=Vector3(step.x,step.y,step.z)*(signf(step.w)*2.*inv_dt)
		var error:=previous*(q.inverse() if jump else old.inverse())
		if error.w<0.:error=-error
		var offset:=Vector3(error.x,error.y,error.z)*2.
		if error.w<.984:
			offset=error.get_axis()*error.get_angle()
		var omega:=lerpf(33. if kind==1 else 48.,response[i],transition)
		if actor.clip_name=="receive" and kind==1 and actor.animation_time<clip.contact_time:
			omega=maxf(omega,82.)
		# Preserve ordinary tracking speed. Only damp high angular rates
		# in the last step of the swing, releasing before the strike.
		if kind==1 and not switched and actor.clip_name=="attack" and actor.animation_time<clip.contact_time:
			var gather:=smoothstep(.19,.32,clip.contact_time-actor.animation_time)
			var abrupt:=smoothstep(8.,18.,2.*Vector3(step.x,step.y,step.z).length()*inv_dt)
			omega=lerpf(omega,minf(omega,83.),gather*abrupt)
		var decay:=exp(-omega*dt)
		var lag:=speed*(2./omega)
		var displacement:=offset+lag
		var relative_velocity:=angular_velocity[i]-speed
		var derivative:=relative_velocity+omega*displacement
		var residual:=((displacement+dt*derivative)*decay-lag)*influence
		angular_velocity[i]=((relative_velocity-omega*dt*derivative)*decay+speed).limit_length(24.)*influence
		var angle_sq:=residual.length_squared()
		var rotation:Quaternion
		if angle_sq<.08:
			rotation=Quaternion(.5*residual.x,.5*residual.y,.5*residual.z,1.-angle_sq*.125).normalized()
		else:
			var angle:=sqrt(angle_sq)
			rotation=Quaternion(residual/angle,angle)
		var output:=(rotation*q).normalized()
		displayed[i]=output
		result[i]=Transform3D(Basis(output),target.origin)
	last_clip=actor.clip_name
	last_time=actor.animation_time
	return result
