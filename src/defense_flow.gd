extends RefCounted
## Additive poses in court-facing coordinates. All times are source seconds
## relative to the actual clip contact, including time-scaled recoveries.

var load_target := 0.0
var receiving_serve := false
var driven := false
var pressure := 0.0
var lean := 0.0
var drive := 0.0
var chasing := false
var intercepting := false
var arm_drive := 0.
var sprint := 0.0
var brake := 0.0

func read_play(game, index: int, blockers: Array):
	var team := int(index / 6)
	var defending: bool = team != game.possession
	var attacking: bool = game.phase in ["ATTACK", "CPU_ATTACK"]
	var receiving: bool = game.phase in ["RECEIVE", "CPU_RECEIVE"]
	load_target = 0.0
	if attacking and defending and index not in blockers:
		# Settle on the balls of the feet on the last part of the approach.
		load_target = .28 + .72 * (1.0 - smoothstep(.055, .38, game.flight_left))
	elif receiving and not defending:
		load_target = .74 if index == game.receiver else .42
	elif game.phase == "SERVE" and team != game.server:
		load_target = .32
	intercepting=receiving and index==game.receiver and not game.incoming_out
	if intercepting:
		receiving_serve = game.incoming_kind == "serve"
		driven = game.incoming_kind == "spike" and game.incoming_power > .58

# Keep the hands apart through a fast crossover. Use the actual feet, not
# a free-running timer, so switching lead legs or reversing keeps the arms
# synchronized. Applied before the pose handoff into the final plant.
func running_arms(actor, clip, pose:Array[Transform3D], dt:float) -> void:
	var local:Vector3=actor.global_basis.inverse()*actor.velocity
	var goal:=0.
	if (intercepting or chasing) and not actor.post_point:
		goal=smoothstep(1.25,3.8,absf(local.x))
	arm_drive=lerpf(arm_drive,goal,1.-exp(-dt*17.))
	if arm_drive<.005:return
	var feet:Vector3=pose[clip.names.find("LeftFoot")].origin-pose[clip.names.find("RightFoot")].origin
	var open:=smoothstep(.10,.74,feet.x)
	var direction:=clampf(local.x/2.5,-1.,1.)
	var swing:=clampf(direction*(2.*open-1.)+.48*feet.z,-1.,1.)*arm_drive
	actor.rotate_subtree(pose,clip.names.find("Spine1"),Basis(Vector3.UP,.115*swing),clip.parents)
	for side in ["Left","Right"]:
		var sign_side:=1. if side=="Left" else -1.
		var shoulder:=Basis(Vector3.BACK,sign_side*.19*arm_drive)*Basis(Vector3.RIGHT,sign_side*.32*swing+.055*arm_drive)
		actor.rotate_subtree(pose,clip.names.find(side+"Arm"),shoulder,clip.parents)
		var flex:=.43*arm_drive-sign_side*.14*swing
		actor.rotate_subtree(pose,clip.names.find(side+"ForeArm"),Basis(Vector3.RIGHT,-flex),clip.parents)

static func chase_velocity(velocity: Vector3, delta: Vector3, source_time: float, dt: float) -> Vector3:
	var run_time := maxf(.09, -source_time / 1.15)
	var distance := delta.length()
	var speed := minf(5.65, maxf(distance * 5., distance / run_time))
	return velocity.move_toward(delta.normalized() * speed, 26. * dt)

# Integrate the smooth ramp so the contact frame is independent of frame rate.
static func rise_time(time: float, contact: float, boost: float) -> float:
	# Leave the landing intact for .21 s. The integral is still centred
	# at .38, hence the same recovery deadline.
	var age := time - contact - .21
	if age <= 0. or boost == 0.: return time
	var u := minf(1., age / .34)
	return time + boost * (.34 * u * u * u * (1. - .5 * u) + maxf(0., age - .34))

static func rise_boost(variant: String) -> float:
	match variant:
		"dive_guard_side","dive_guard_side_right","dive_guard_slide","dive_guard_roll","dive_guard_roll_right","dive_libero_side", "dive_libero_side_right", "dive_libero_slide","dive_lateral","dive_lateral_right","dive_brake": return .21
		"dive_guard_extend","dive_guard_floor","dive_rebound","dive_libero_floor", "dive_libero_sprint": return .32
		_: return 0.

static func remaining(time: float, finish: float, contact: float, boost: float) -> float:
	# All boosted clips end beyond the ramp, where its integral is linear.
	if boost > 0. and finish >= contact + .58:
		finish -= (finish - contact - .38) * boost / (1. + boost)
	return maxf(0., (finish - time) / 1.15)

static func pulse(t: float, start: float, peak: float, finish: float) -> float:
	return smoothstep(start, peak, t) * (1.0 - smoothstep(peak, finish, t))

func animate(actor, clip, pose: Array[Transform3D], dt: float, local_speed: Vector3):
	var action: String = actor.clip_name
	var floor_play: bool = actor.ready_stance and not actor.block_ready_stance and not actor.post_point
	var goal := load_target if floor_play else 0.0
	var follow := 1.0 - exp(-dt * 19.0)
	pressure = lerpf(pressure, goal, follow)
	var speed := local_speed.length()
	var slowing: float = -actor.acceleration.dot(actor.velocity.normalized())
	brake = lerpf(brake, smoothstep(2.5, 17.0, slowing), follow)
	lean = lerpf(lean, clampf(local_speed.x / 3.4, -1.0, 1.0), follow)
	drive = lerpf(drive, smoothstep(1.0, 4.7, speed), follow)
	# Do not unload a defender simply because a shuffle became a run.
	# Let the last split step fade under the incoming pass, but keep the
	# contact frame completely free for the arms and their original target.
	var t: float = actor.animation_time - clip.contact_time
	var blend := 1.0 - smoothstep(0., actor.blend_duration, actor.blend_left)
	var live:bool=not actor.post_point and not actor.block_ready_stance and action!="serve_idle"
	if not actor.looping or speed<.3:arm_drive*=exp(-dt*17.)
	var sprint_goal:=drive*(1.-brake) if live and chasing and actor.looping else 0.
	sprint=lerpf(sprint,sprint_goal,1.-exp(-dt*13.))
	var carry:=1. if actor.looping else (1.-blend)*smoothstep(.055,.175,-t)
	if action=="serve_idle":carry=0.
	if sprint*carry>.005:
		var weight:=sprint*carry
		var forward:=clampf(local_speed.z/4.,-1.,1.)
		var tilt:=Basis(Vector3.RIGHT,.19*forward*weight)*Basis(Vector3.BACK,-.075*lean*weight)
		actor.rotate_subtree(pose,clip.names.find("Spine1"),tilt,clip.parents)
		for side in ["Left","Right"]:
			var arm:int=clip.names.find(side+"Arm")
			var hand:int=clip.names.find(side+"Hand")
			var swing:=clampf((pose[hand].origin.z-pose[arm].origin.z)*2.,-1.,1.)
			actor.rotate_subtree(pose,arm,Basis(Vector3.RIGHT,-.21*swing*weight),clip.parents)
	if pressure*carry>.008:
		split_step(actor, clip, pose, pressure*carry, speed)
	if actor.looping or not live:return
	if action == "receive" and actor.variant_names.get("receive")!="receive_open_hands":
		pass_motion(actor, clip, pose, t, blend)
	elif action in ["dive", "recovery"]:
		floor_motion(actor, clip, pose, t, blend)

func split_step(actor, clip, pose: Array[Transform3D], strength: float, speed: float):
	var hips: int = clip.names.find("Hips")
	if hips < 0:
		return
	var planted := 1.0 - smoothstep(.18, 1.55, speed)
	var shift: float = sin(actor.idle_time * 5.2 + actor.number * 2.4)
	var sink := (.112 + .014 * shift) * planted * strength
	if sink > .001:
		# Keep both contact points fixed. The leg solver bends the knees
		# around each original pole and preserves the orientation of the shoe.
		var displacement := Vector3(.23 * shift, -1., -.26) * sink
		for i in actor.subtree_indices[hips]:
			pose[i].origin += displacement
		for side in ["Left", "Right"]:
			var hip: int = clip.names.find(side + "UpLeg")
			var knee: int = clip.names.find(side + "Leg")
			var foot: int = clip.names.find(side + "Foot")
			actor.place_foot(pose, clip, hip, knee, foot, pose[foot].origin - displacement)
	var tilt := (.115 * planted + .145 * drive - .064 * brake) * strength
	var chest := Basis(Vector3.RIGHT, tilt) * Basis(Vector3.FORWARD, lean * .145 * strength)
	actor.rotate_subtree(pose, clip.names.find("Spine1"), chest, clip.parents)
	actor.rotate_subtree(pose, clip.names.find("Neck"), Basis(Vector3.RIGHT, -.68 * tilt), clip.parents)
	for side in ["Left", "Right"]:
		var sign_side := 1.0 if side == "Left" else -1.0
		var open := .24 * planted + .15 * brake + .12 * lean * sign_side
		var turn := Basis(Vector3.BACK, sign_side * open * strength)
		actor.rotate_subtree(pose, clip.names.find(side + "Arm"), turn, clip.parents)

func pass_motion(actor, clip, pose: Array[Transform3D], t: float, blend: float):
	# A serve has a quiet platform and a prolonged finish. A driven ball
	# loads one leg, then recoils toward the supporting hip.
	var variant: String = actor.variant_names.get("receive", "")
	var irregular:Dictionary=preload("res://src/scramble_motion.gd").KEYS
	if irregular.has(variant):variant=irregular[variant][0]
	var profiles:Dictionary=preload("res://src/rally_performances.gd").KEYS
	if profiles.has(variant):variant=profiles[variant][0]
	var strokes: Dictionary = preload("res://src/match_motion.gd").STROKES
	if strokes.has(variant): variant = strokes[variant][0]
	var side := 0.0
	if "right" in variant:
		side = -1.0
	elif "left" in variant or variant in ["receive_knee80", "receive_low76", "receive_slide77"]:
		side = 1.0
	var load_up := pulse(t, -.45, -.195, -.045) * blend
	var push := pulse(t, .045, .15, .37) * blend
	if load_up + push < .001:
		return
	if driven and side != 0.0 and ("knee" in variant or "low" in variant or "slide" in variant):
		# Sit through the rebound on the bent leg, the opposite heel stays
		# long. The original source continues to rise underneath the layer.
		var settle := pulse(t, .015, .155, .39) * blend
		var hips: int = clip.names.find("Hips")
		var depth := clampf(pose[hips].origin.y - .175, 0., .148) * settle
		if depth > .001:
			var drop := Vector3(.26 * side, -1., -.44) * depth
			for i in actor.subtree_indices[hips]:
				pose[i].origin += drop
			for leg in ["Left", "Right"]:
				var foot: int = clip.names.find(leg + "Foot")
				var goal: Vector3 = pose[foot].origin - drop
				actor.place_foot(pose, clip, clip.names.find(leg + "UpLeg"), clip.names.find(leg + "Leg"), foot, goal)
			actor.rotate_subtree(pose, clip.names.find("Spine"), Basis(Vector3.RIGHT, -.28 * settle), clip.parents)
	var bend := .16 * load_up - .095 * push
	var recoil := .07 if receiving_serve else .22
	var roll := side * (.156 * load_up - recoil * push)
	var twist := side * (.18 * load_up + .085 * push)
	var chest := Basis.from_euler(Vector3(bend, twist, -roll))
	actor.rotate_subtree(pose, clip.names.find("Spine1"), chest, clip.parents)
	actor.rotate_subtree(pose, clip.names.find("Neck"), Basis.from_euler(Vector3(-bend, -.65 * twist, roll)), clip.parents)
	# Lift both forearms together as the shoulders meet the pass.
	for arm in ["LeftArm", "RightArm"]:
		var opening := (.18 if arm == "LeftArm" else -.18) * load_up
		var lift := (-.13 if receiving_serve else .105) * push
		var rotation := Basis(Vector3.RIGHT, lift - .19 * load_up) * Basis(Vector3.BACK, opening)
		actor.rotate_subtree(pose, clip.names.find(arm), rotation, clip.parents)

func floor_motion(actor, clip, pose: Array[Transform3D], t: float, blend: float):
	var variant: String = actor.variant_names.get(actor.clip_name, "")
	var lateral := "side" in variant or "roll" in variant or "slide" in variant
	var side := -1.0 if "right" in variant else 1.0
	var launch := pulse(t, -.4, -.19, -.06) * blend
	var absorb := pulse(t, .06, .23, .49) * blend
	var rise := pulse(t, .34, .58, .90) * blend
	if launch + absorb + rise < .001:
		return
	# Fold over the outside hip, spot the ball first, then turn the
	# shoulders back towards the court. Protect the floor-side wrist.
	var turn := side * (.23 * launch - .19 * absorb + .10 * rise) if lateral else 0.0
	var height: float = pose[clip.names.find("Spine2")].origin.y
	var clear := smoothstep(.28, .55, height)
	var pitch := .15 * launch - .13 * rise
	actor.rotate_subtree(pose, clip.names.find("Spine1"), Basis.from_euler(Vector3(pitch, turn, -.6 * turn * clear)), clip.parents)
	actor.rotate_subtree(pose, clip.names.find("Neck"), Basis(Vector3.RIGHT, -.16 * launch - .18 * absorb + .07 * rise), clip.parents)
	var free := "Right" if lateral and side > 0 else "Left"
	var free_height: float = pose[clip.names.find(free + "Hand")].origin.y
	var flare := (.32 * launch + .26 * absorb) * smoothstep(.21, .53, free_height)
	actor.rotate_subtree(pose, clip.names.find(free + "Arm"), Basis(Vector3.BACK, flare if free == "Left" else -flare), clip.parents)
