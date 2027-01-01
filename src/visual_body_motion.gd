extends RefCounted
## Secondary motion on uploaded skinning transforms only. The sampled pose is
## still the source of truth for contact, foot planting and replay.
static var enabled := DisplayServer.get_name() != "headless" and "--graphics-classic-baseline" not in OS.get_cmdline_user_args()

var joints: Dictionary[int, String] = {}
var brace := Vector2.ZERO
var lean := Vector2.ZERO
var trailing := Vector2.ZERO
var deceleration := 0.0
var weight := 0.0
var clock := 0.0
var intensity := 0.0
var landing := 0.
var balance := 0.
var foot_height := 0.
var heel_left := -1
var heel_right := -1
var airborne := false
var descent := 0.
var previous_time := -1.
var previous_action := ""
var impact_age := 1.
var impact_strength := 0.
var settle_turn := 0.
var chest_lift := 0.
var stance_weight := 0.
var ball_lock := 0.
var counter_turn := 0.
var arm_drive := 0.

func _init(names: Array[String]) -> void:
	for joint in ["Spine1", "Spine2", "LeftShoulder", "RightShoulder", "LeftArm", "RightArm", "LeftHand", "RightHand", "Neck", "Head", "LeftForeArm", "RightForeArm"]:
		var index := names.find(joint)
		if index >= 0:
			joints[index] = joint

# Use the actual falling pose rather than a fixed time after the hit.
# The hands retain the sampled pose until a foot is back on the ground.
func sample_landing(actor,clip,dt:float):
	if heel_left<0:
		heel_left=clip.names.find("LeftToeBase")
		heel_right=clip.names.find("RightToeBase")
	if heel_left<0 or heel_right<0 or actor.last_pose.size()<=maxi(heel_left,heel_right):return
	var left:Vector3=actor.last_pose[heel_left].origin
	var right:Vector3=actor.last_pose[heel_right].origin
	var low:=minf(left.y,right.y)
	var cut:bool=actor.clip_name==previous_action and actor.animation_time<previous_time-.08
	var jump:bool=not actor.looping and (actor.clip_name.begins_with("attack") or actor.clip_name.begins_with("block") or actor.clip_name=="power")
	if cut or dt>.085 or previous_time<0.:
		airborne=false
		impact_age=1.
		impact_strength=0.
	if not airborne:descent=0.
	if jump and low>.25:airborne=true
	# A 30 Hz frame can straddle ground contact and include much of the
	# braking phase. Keep the recent descent speed through that last frame.
	if airborne and previous_time>=0. and not cut:
		descent=maxf(descent*exp(-dt*5.),(foot_height-low)/maxf(.001,dt))
	impact_age+=dt
	if airborne and low<.15:
		if jump and actor.animation_time>clip.contact_time+.13:
			impact_strength=smoothstep(.35,3.8,descent)
			impact_age=0.
			var offset:float=actor.velocity.dot(actor.global_basis.x)
			balance=clampf((right.y-left.y)*8.+offset*.11,-1.,1.)
		airborne=false
	if not jump:airborne=false
	foot_height=low
	previous_action=actor.clip_name
	previous_time=actor.animation_time
	var absorb:=smoothstep(0.,.078,impact_age)*(1.-smoothstep(.078,.225,impact_age))
	var rebound:=smoothstep(.12,.225,impact_age)*(1.-smoothstep(.225,.37,impact_age))
	landing=(absorb-.22*rebound)*impact_strength
	if (not actor.looping and absf(clip.contact_time-actor.animation_time)<.17) or actor.reach_weight>.01 or actor.clip_name=="serve_idle":
		landing=0.
		impact_age=1.

func sample(actor, clip, dt: float) -> void:
	sample_landing(actor,clip,dt)
	clock = actor.idle_time * (3.2 + actor.intent.individuality * .7) + float(actor.number) * 1.41
	var pace: float = actor.velocity.length()
	var moving := smoothstep(.20, 4.0, pace)
	var ease := 1.0 - exp(-minf(dt, .05) * 11.0)
	var freedom := 1.0
	if not actor.looping:
		# Let the visible windup settle into the exact authored strike. The
		# post-contact interval preserves the same takeoff and landing silhouette.
		freedom = smoothstep(.28, .55, clip.contact_time - actor.animation_time)
	if actor.clip_name == "serve_idle":
		freedom = 0.0
	freedom *= 1.0 - smoothstep(.02, .3, actor.reach_weight)
	# On a short notice jump, bleed the shoulder load over the available
	# time. Preserve the authoritative strike even for very late commands.
	var envelope:=1. if actor.looping else smoothstep(.105,.205,clip.contact_time-actor.animation_time)
	if actor.clip_name=="serve_idle":envelope=0.
	weight = minf(lerpf(weight, freedom, ease), envelope)
	intensity = weight * (1.0 - .6 * moving)
	# Shift weight in ready stances with a slightly longer exhale. The
	# head counter-rotates independently while following a live ball.
	var ready:bool=actor.clip_name=="ready" or actor.clip_name=="block_ready"
	stance_weight=lerpf(stance_weight,1. if ready else 0.,ease)
	chest_lift=(sin(clock)+.21*sin(2.*clock-.48))*.85
	var shift:=sin(clock*.47+.6)*.66+sin(clock*.71)*.34
	settle_turn=shift*intensity*(.4+.6*stance_weight)
	ball_lock=weight*(.58+.42*stance_weight)
	var inverse_basis: Basis = actor.pose_world84().basis.inverse()
	var local_accel: Vector3 = inverse_basis * actor.acceleration
	var goal := Vector2(clampf(-local_accel.x * .003, -.08, .08), clampf(local_accel.z * .002, -.055, .055))
	brace = brace.lerp(goal * moving, ease)
	var speed_local: Vector3 = inverse_basis * actor.velocity
	var drive := Vector2(-speed_local.x, speed_local.z).limit_length(6.0)
	lean = lean.lerp(drive * moving, 1.0-exp(-dt*15.0))
	var braking := maxf(0.0,-actor.acceleration.dot(actor.velocity.normalized()))
	deceleration = lerpf(deceleration,smoothstep(2.0,18.0,braking)*moving,ease)
	trailing = trailing.lerp(lean, 1.0-exp(-dt*8.0))
	# Actual separation of the support and swing feet drives contralateral
	# arm swing. A lateral shuffle must not acquire a sprint arm pump.
	var stride:=0.
	if actor.looping and heel_left>=0 and heel_right>=0 and actor.last_pose.size()>maxi(heel_left,heel_right):
		var travel:float=smoothstep(.85,3.8,absf(speed_local.z))*(1.-deceleration*.66)
		var separation:float=actor.last_pose[heel_left].origin.z-actor.last_pose[heel_right].origin.z
		stride=clampf(separation*1.6,-1.,1.)*travel
	counter_turn=lerpf(counter_turn,stride,1.-exp(-dt*25.))
	arm_drive=lerpf(arm_drive,counter_turn,1.-exp(-dt*27.))

func rotation(local: Transform3D, parent: Basis, joint: String) -> Quaternion:
	var pitch := 0.0
	var yaw := 0.0
	var roll := 0.0
	var breath := chest_lift
	match joint:
		"Spine1":
			pitch = breath * .024 * intensity + brace.y * weight
			yaw = (brace.x + .079*counter_turn) * weight
			roll = lean.x * .010 * weight
			pitch += (lean.y * .009 + deceleration * .052) * weight + .078*landing
			roll += .046*landing*balance+.015*settle_turn
		"Spine2":
			pitch = breath * .013 * intensity
			yaw = -brace.x * .38 * weight
			roll = -trailing.x * .004 * weight
			pitch -= deceleration * .017 * weight
			pitch += .028*landing
			yaw += .022*settle_turn
		"Neck":
			pitch = -(.017*breath + .006*lean.y+.022*deceleration)*ball_lock-.041*landing
			roll = -.005*lean.x*ball_lock-.012*settle_turn
			yaw = -.009*settle_turn-.049*counter_turn*weight
		"Head":
			pitch = -.009*breath*intensity-.017*landing
			roll = -.013*landing*balance
			yaw = -.006*settle_turn
		"LeftShoulder", "RightShoulder":
			var side := 1.0 if joint == "LeftShoulder" else -1.0
			roll = side * (.013 + breath * .016) * intensity
			pitch += (trailing.y-lean.y) * .016 * weight
			roll += (lean.x-trailing.x) * .012 * weight
			roll += side*.031*landing+.012*settle_turn
			yaw += side*.031*stance_weight*intensity
		"LeftArm", "RightArm":
			var side := 1.0 if joint == "LeftArm" else -1.0
			pitch = side*.122*arm_drive*weight
			roll = side*.029*absf(counter_turn)*weight
		"LeftForeArm", "RightForeArm":
			var side := 1.0 if joint == "LeftForeArm" else -1.0
			pitch = (trailing.y-lean.y)*.012*weight - .029*landing
			yaw = side*.026*sin(clock*.74+side)*intensity
			roll = side*(.017*stance_weight*intensity+.015*landing)
		"LeftHand", "RightHand":
			var side := 1.0 if joint == "LeftHand" else -1.0
			pitch = sin(clock * .6 + side) * .035 * intensity
			roll = side * .028 * intensity + side*.032*landing
			pitch -= .022*landing
	var axes := parent.orthonormalized()
	var delta := Basis.from_euler(Vector3(pitch, yaw, roll))
	return (axes.transposed() * delta * axes * local.basis).get_rotation_quaternion()
