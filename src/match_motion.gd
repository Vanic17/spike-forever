extends RefCounted
## Original performances adapted from the Japan–Italy match reference.
## The source clip supplies the support feet and contact pose. The authored
## phases are baked into the shared animation library, once for all players.

const Shape = preload("res://src/dive_motion41.gd")

# Profile vectors use pitch, yaw and roll in degrees. The second vector is
# the landing / release / absorption, with separate timing and arm travel.
const STROKES := {
	"attack_match_pin_open":        ["attack_reference78",             .31, Vector3(-7, 17, -8), -20., .20, Vector3(12, -16, 5),  23.],
	"attack_match_pin_line":        ["attack_pin_left",                .22, Vector3(-5,  8,  4), -12., .15, Vector3(16,  -5, 2),  28.],
	"attack_match_pin_cross":       ["attack_middle_style80",           .28, Vector3(-9, 21,  6), -24., .23, Vector3( 9, -23, 8),  25.],
	"attack_match_opposite_line":   ["attack_reference_right78",       .24, Vector3(-6, -8,  5), -14., .15, Vector3(15,   9, 2),  24.],
	"attack_match_opposite_close":  ["attack_pin_right",                .29, Vector3(-8,-16,  7), -25., .21, Vector3(12,  21,-6),  28.],
	"attack_match_opposite_reach":  ["attack_middle_style_right80",     .20, Vector3(-4, 11, -9), -12., .27, Vector3(18, -10, 4),  19.],
	"attack_match_first":           ["attack_middle79",                .15, Vector3(-5,  9, -4), -12., .13, Vector3(10, -11, 2),  21.],
	"attack_match_seven":           ["attack_v26_01",                  .19, Vector3(-8, -8,  6), -17., .19, Vector3(13,  13,-3),  24.],
	"attack_match_pipe":            ["attack_line",                    .26, Vector3(-7, 13, -4), -22., .24, Vector3(14, -10, 4),  29.],
	"attack_match_back_right":      ["attack_pin_right",               .25, Vector3(-11,-9,  4), -19., .18, Vector3(17,  12,-4),  30.],
	"set_match_front_square":       ["set",                            .22, Vector3( 4,  1,  0),  13., .16, Vector3(-6,   3, 0), -19.],
	"set_match_front_open":         ["set_left_front",                 .18, Vector3( 5, -12, 4),  16., .18, Vector3(-8,   9,-3), -24.],
	"set_match_front_penetration":  ["set_running_front",              .27, Vector3( 8,  8, -5),  22., .13, Vector3(-6,  -8, 4), -18.],
	"set_match_back_still":         ["set_back",                       .19, Vector3(-6,  3,  0),   9., .18, Vector3( 9,  -3, 0), -23.],
	"set_match_back_turn":          ["set_left_back",                  .23, Vector3(-7, 13, -4),  14., .22, Vector3( 6,  -8, 3), -20.],
	"set_match_back_low":           ["set_short_back",                 .29, Vector3(-4,-10,  4),  21., .25, Vector3( 8,   9,-3), -16.],
	"set_match_high_outside":       ["set_short_front",                .32, Vector3( 8,  7,  4),  24., .24, Vector3(-9,  -6,-3), -22.],
	"set_match_high_running":       ["set_running_front",              .24, Vector3(10, -7, -5),  19., .27, Vector3(-8,   7, 4), -27.],
	"set_match_quick_square":       ["fast_set",                       .15, Vector3( 4,  3,  1),   9., .11, Vector3(-5,  -2, 0), -14.],
	"set_match_quick_back":         ["fast_set_back",                  .17, Vector3(-5, -5, -2),  11., .12, Vector3( 6,   3, 2), -15.],
	"receive_match_float":          ["receive_front75",                .26, Vector3( 9,  2,  0),  14., .15, Vector3(-5,  -1, 1), -17.],
	"receive_match_power":          ["receive_braced80",                .18, Vector3( 7, -4, -2),  10., .11, Vector3( 8,   4, 1),  14.],
	"receive_match_short":          ["receive_step",                   .21, Vector3(12,  4,  1),  21., .20, Vector3(-6,   2,-2), -23.],
	"receive_match_shuffle_left":   ["receive_left75",                 .25, Vector3( 7,  13, 8),  16., .17, Vector3( 4,  -7,-5), -15.],
	"receive_match_shuffle_right":  ["receive_right75",                .25, Vector3( 7, -13,-8),  16., .17, Vector3( 4,   7, 5), -15.],
	"receive_match_knee_left":      ["receive_knee80",                 .17, Vector3(11,  11, 7),  11., .20, Vector3(14,  -9,-7),  17.],
	"receive_match_knee_right":     ["receive_knee_right80",           .17, Vector3(11, -11,-7),  11., .20, Vector3(14,   9, 7),  17.],
	"receive_match_low_left":       ["receive_low76",                  .20, Vector3(15,   8, 9),  16., .18, Vector3( 9,  -7,-6),   9.],
	"receive_match_low_right":      ["receive_low_right76",            .20, Vector3(15,  -8,-9),  16., .18, Vector3( 9,   7, 6),   9.],
	"receive_match_recycle":        ["receive_platform80",             .23, Vector3(11,   5, 2),  19., .24, Vector3(-7,  -4,-2), -24.],
}

# Individual airborne leg shapes drawn from the approach and landing
# cues in the reference. Guard by clearance to keep planted shoes fixed.
const AIR_LEGS := {
	"attack_match_pin_open":       Vector2(-13.,  11.),
	"attack_match_pin_line":       Vector2( -6.,   9.),
	"attack_match_pin_cross":      Vector2(-16.,  14.),
	"attack_match_opposite_line":  Vector2( 12.,  -5.),
	"attack_match_opposite_close": Vector2( 14., -13.),
	"attack_match_opposite_reach": Vector2( -7.,  14.),
	"attack_match_first":         Vector2( -9.,  -6.),
	"attack_match_seven":         Vector2(  8., -16.),
	"attack_match_pipe":          Vector2(-17.,  -6.),
	"attack_match_back_right":    Vector2(  8., -14.),
}

static func source_time(time: float, _contact: float, _duration: float) -> float:
	return time

static func shape(pose: Array[Transform3D], names: Array[String], parents: Array[int], time: float, contact: float, duration: float, label: String) -> Array[Transform3D]:
	var profile: Array = STROKES[label]
	var before: float = profile[1]
	var after: float = profile[4]
	# Keep several actual source frames around contact intact. This also
	# preserves the point when the source contact lies between two keys.
	var load_start := maxf(0., contact - before * 1.8)
	var load_end := contact - .060
	var follow_start := contact + .060
	var follow_end := minf(duration, contact + after * 2.45)
	var load_peak := clampf(contact - before,load_start + .012,load_end - .012)
	var follow_peak := clampf(contact + after,follow_start + .012,follow_end - .012)
	var load_weight := Shape._bell(time,load_start,load_peak,load_end)
	var follow := Shape._bell(time,follow_start,follow_peak,follow_end)
	if load_weight + follow <= 0.00001: return pose
	var turn: Vector3 = profile[2] * load_weight + profile[5] * follow
	var arm: float = profile[3] * load_weight + profile[6] * follow
	var spike := label.begins_with("attack")
	var setting := label.begins_with("set")
	rotate(pose, names, parents, "Spine1", Vector3.RIGHT, turn.x)
	rotate(pose, names, parents, "Spine2", Vector3.UP, turn.y)
	rotate(pose, names, parents, "Spine2", Vector3.BACK, turn.z)
	rotate(pose, names, parents, "Neck", Vector3.UP, -.58 * turn.y)
	rotate(pose, names, parents, "Neck", Vector3.RIGHT, -.55 * turn.x)
	rotate(pose, names, parents, "RightArm", Vector3.RIGHT, arm)
	rotate(pose, names, parents, "LeftArm", Vector3.RIGHT, -.65 * arm if spike else arm)
	if spike:
		# Non-hitting arm leads and folds across the chest after takeoff.
		rotate(pose, names, parents, "LeftArm", Vector3.BACK, 17. * load_weight - 12. * follow)
		rotate(pose, names, parents, "RightForeArm", Vector3.UP, -.48 * arm)
		var kicks: Vector2 = AIR_LEGS[label]
		var leg_weight := .72 * load_weight + follow
		for side in ["Left","Right"]:
			var foot := names.find(side + "Foot")
			var clearance := smoothstep(.16,.45,pose[foot].origin.y)
			var kick := (kicks.x if side == "Left" else kicks.y) * leg_weight * clearance
			rotate(pose,names,parents,side+"UpLeg",Vector3.RIGHT,kick)
			rotate(pose,names,parents,side+"Leg",Vector3.RIGHT,-.55*kick)
	elif setting:
		# Hands open before the ball, then release with elbows and wrists.
		rotate(pose, names, parents, "LeftHand", Vector3.FORWARD, .65 * arm)
		rotate(pose, names, parents, "RightHand", Vector3.FORWARD, -.65 * arm)
	else:
		# Keep both forearms tracking the same platform instead of
		# swinging their wrists independently after a hard reception.
		rotate(pose, names, parents, "LeftArm", Vector3.BACK, 7. * load_weight - 4. * follow)
		rotate(pose, names, parents, "RightArm", Vector3.BACK, -7. * load_weight + 4. * follow)
	return pose

static func rotate(pose: Array[Transform3D], names: Array[String], parents: Array[int], joint: String, axis: Vector3, degrees: float) -> void:
	var index := names.find(joint)
	if index >= 0:
		Shape._rotate_subtree(pose, parents, index, axis, deg_to_rad(degrees))

static func attack(variant: String, direction: int, quality: float, serial: int, back_row: bool, wide_middle: bool) -> String:
	if quality < .58 or posmod(serial,5) == 0: return variant
	var slot := posmod(serial,3)
	if back_row or direction == 3:
		return "attack_match_back_right" if direction == 2 else "attack_match_pipe"
	if direction == 1: return "attack_match_seven" if wide_middle else "attack_match_first"
	if direction == 2: return ["attack_match_opposite_line","attack_match_opposite_close","attack_match_opposite_reach"][slot]
	return ["attack_match_pin_open","attack_match_pin_line","attack_match_pin_cross"][slot]

static func setting(variant: String, back: bool, speed: float, quality: float, serial: int, quick: bool) -> String:
	if posmod(serial,5) == 0: return variant
	if quick: return "set_match_quick_back" if back else "set_match_quick_square"
	if back:
		if quality < .73: return "set_match_back_low"
		return "set_match_back_turn" if posmod(serial,2) == 0 else "set_match_back_still"
	if quality < .70: return "set_match_high_running" if speed > 1.3 else "set_match_high_outside"
	if speed > 1.60: return "set_match_front_penetration"
	return "set_match_front_open" if posmod(serial,2) == 0 else "set_match_front_square"

static func receive(variant: String, local: Vector3, incoming: String, power: float, serial: int) -> String:
	if posmod(serial,4) == 0 or local.y > 1.62 or local.y < .65: return variant
	if absf(local.x) > .42:
		if incoming != "serve" and local.y < 1.32:
			if power > .55 or posmod(serial,3) == 0:
				return "receive_match_knee_left" if local.x > 0 else "receive_match_knee_right"
			return "receive_match_low_left" if local.x > 0 else "receive_match_low_right"
		return "receive_match_shuffle_left" if local.x > 0 else "receive_match_shuffle_right"
	if incoming == "serve": return "receive_match_power" if power > .65 else "receive_match_float"
	if incoming in ["block","tip","soft","net","shank"]: return "receive_match_recycle"
	if local.z > .48: return "receive_match_short"
	return "receive_match_power"
