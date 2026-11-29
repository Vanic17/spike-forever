extends RefCounted
## Secondary motion on uploaded skinning transforms only. The sampled pose is
## still the source of truth for contact, foot planting and replay.
static var enabled := DisplayServer.get_name() != "headless" and "--graphics-classic-baseline" not in OS.get_cmdline_user_args()

var joints: Dictionary[int, String] = {}
var brace := Vector2.ZERO
var weight := 0.0
var clock := 0.0
var intensity := 0.0

func _init(names: Array[String]) -> void:
	for joint in ["Spine1", "Spine2", "LeftShoulder", "RightShoulder", "LeftHand", "RightHand"]:
		var index := names.find(joint)
		if index >= 0:
			joints[index] = joint

func sample(actor, clip, dt: float) -> void:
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
	weight = minf(lerpf(weight, freedom, ease), freedom)
	intensity = weight * (1.0 - .6 * moving)
	var local_accel: Vector3 = actor.pose_world84().basis.inverse() * actor.acceleration
	var goal := Vector2(clampf(-local_accel.x * .003, -.08, .08), clampf(local_accel.z * .002, -.055, .055))
	brace = brace.lerp(goal * moving, ease)

func rotation(local: Transform3D, parent: Basis, joint: String) -> Quaternion:
	var pitch := 0.0
	var yaw := 0.0
	var roll := 0.0
	var breath := sin(clock)
	match joint:
		"Spine1":
			pitch = breath * .024 * intensity + brace.y * weight
			yaw = brace.x * weight
		"Spine2":
			pitch = breath * .013 * intensity
			yaw = -brace.x * .38 * weight
		"LeftShoulder", "RightShoulder":
			var side := 1.0 if joint == "LeftShoulder" else -1.0
			roll = side * (.013 + breath * .016) * intensity
		"LeftHand", "RightHand":
			var side := 1.0 if joint == "LeftHand" else -1.0
			pitch = sin(clock * .6 + side) * .035 * intensity
			roll = side * .028 * intensity
	var axes := parent.orthonormalized()
	var delta := Basis.from_euler(Vector3(pitch, yaw, roll))
	return (axes.transposed() * delta * axes * local.basis).get_rotation_quaternion()
