extends RefCounted
# Per-action keys: support clip, anticipation (seconds), chest pitch/yaw/bank,
# lead arm pitch, elbow swivel, release pitch/yaw/bank, free arm sweep.
const Rig = preload("res://src/dive_motion41.gd")
const KEYS := {
	"attack_broken_reach":["attack_reference78",0.26,Vector3(13,-21,22),-24,36],
	"attack_broken_fade":["attack_pin_left",0.32,Vector3(-9,16,-14),31,-22],
	"attack_broken_jammed":["attack_middle_style80",0.17,Vector3(16,8,11),-18,-28],
	"attack_broken_highhook":["attack_reference_right78",0.28,Vector3(-7,22,-19),26,32],
	"attack_broken_scramble":["attack_pin_right",0.21,Vector3(12,-14,16),-31,17],
	"attack_broken_outside":["attack_middle_style_right80",0.31,Vector3(-8,-24,9),38,-24],
	"attack_broken_shortarm":["attack_middle79",0.16,Vector3(9,11,-8),-14,26],
	"attack_broken_sideways":["attack_v26_01",0.23,Vector3(6,18,17),28,-33],
	"attack_broken_late":["attack_line",0.29,Vector3(11,-11,-16),-33,22],
	"attack_broken_shoulder":["attack_pin_right",0.19,Vector3(-6,9,14),17,38],
	"set_broken_stagger":["set",0.26,Vector3(13,-21,22),-24,36],
	"set_broken_rescue_left":["set_left_front",0.32,Vector3(-9,16,-14),31,-22],
	"set_broken_retreat":["set_running_front",0.17,Vector3(16,8,11),-18,-28],
	"set_broken_reverse_hold":["set_back",0.28,Vector3(-7,22,-19),26,32],
	"set_broken_falling":["set_left_back",0.21,Vector3(12,-14,16),-31,17],
	"set_broken_backpedal":["set_short_back",0.31,Vector3(-8,-24,9),38,-24],
	"set_broken_low_lift":["set_short_front",0.16,Vector3(9,11,-8),-14,26],
	"set_broken_running_hook":["set_running_front",0.23,Vector3(6,18,17),28,-33],
	"set_broken_hurried":["fast_set",0.29,Vector3(11,-11,-16),-33,22],
	"set_broken_blind_pop":["fast_set_back",0.19,Vector3(-6,9,14),17,38],
	"receive_broken_clasp":["receive_front75",0.26,Vector3(13,-21,22),-24,36],
	"receive_broken_chest":["receive_braced80",0.32,Vector3(-9,16,-14),31,-22],
	"receive_broken_shovel":["receive_step",0.17,Vector3(16,8,11),-18,-28],
	"receive_broken_trail_left":["receive_left75",0.28,Vector3(-7,22,19),26,32],
	"receive_broken_trail_right":["receive_right75",0.21,Vector3(12,-14,-16),-31,17],
	"receive_broken_brace_left":["receive_knee80",0.31,Vector3(-8,24,9),38,-24],
	"receive_broken_brace_right":["receive_knee_right80",0.16,Vector3(9,-11,-8),-14,26],
	"receive_broken_skid_left":["receive_low76",0.23,Vector3(6,18,17),28,-33],
	"receive_broken_skid_right":["receive_low_right76",0.29,Vector3(11,-11,-16),-33,22],
	"receive_broken_fists":["receive_platform80",0.19,Vector3(-6,9,14),17,38],
	"block_broken_close_left":["block_left112",0.26,Vector3(13,-21,22),-24,36],
	"block_broken_drift_left":["block_v26_01",0.32,Vector3(-9,16,-14),31,-22],
	"block_broken_close_right":["block_right112",0.17,Vector3(16,8,11),-18,-28],
	"block_broken_drift_right":["block_v26_02",0.28,Vector3(-7,22,-19),26,32],
	"block_broken_narrow":["block",0.21,Vector3(12,-14,16),-31,17],
	"block_broken_split":["block_press112",0.31,Vector3(-8,-24,9),38,-24],
	"block_broken_chase":["block_v26_03",0.16,Vector3(9,11,-8),-14,26],
	"block_broken_press":["block_v26_05",0.23,Vector3(6,18,17),28,-33],
	"block_broken_twist":["block_v26_06",0.29,Vector3(11,-11,-16),-33,22],
	"block_broken_recoil":["block_v26_07",0.19,Vector3(-6,9,14),17,38],
	"power_broken_chase":["power",0.26,Vector3(13,-21,22),-24,36],
	"power_broken_late":["power",0.32,Vector3(-9,16,-14),31,-22],
	"power_broken_toss_left":["power",0.17,Vector3(16,8,11),-18,-28],
	"power_broken_counter":["power",0.28,Vector3(-7,22,-19),26,32],
	"power_broken_deep":["power",0.21,Vector3(12,-14,16),-31,17],
	"power_broken_short":["power",0.31,Vector3(-8,-24,9),38,-24],
	"power_broken_hip":["power",0.16,Vector3(9,11,-8),-14,26],
	"power_broken_recoil":["power",0.23,Vector3(6,18,17),28,-33],
	"power_broken_high":["power",0.29,Vector3(11,-11,-16),-33,22],
	"power_broken_snap":["power",0.19,Vector3(-6,9,14),17,38],
	"float_broken_drift":["float",0.26,Vector3(13,-21,22),-24,36],
	"float_broken_check":["float",0.32,Vector3(-9,16,-14),31,-22],
	"float_broken_low":["float",0.17,Vector3(16,8,11),-18,-28],
	"float_broken_push":["float",0.28,Vector3(-7,22,-19),26,32],
	"float_broken_hold":["float",0.21,Vector3(12,-14,16),-31,17],
	"float_broken_cross":["float",0.31,Vector3(-8,-24,9),38,-24],
	"float_broken_late":["float",0.16,Vector3(9,11,-8),-14,26],
	"float_broken_flat":["float",0.23,Vector3(6,18,17),28,-33],
	"float_broken_tap":["float",0.29,Vector3(11,-11,-16),-33,22],
	"float_broken_reach":["float",0.19,Vector3(-6,9,14),17,38],
	"attack_arc_draw":["attack_reference78",.30,Vector3(-10,22,-9),-29,29,Vector3(14,-21,6),34],
	"attack_line_high":["attack_pin_left",.22,Vector3(-6,7,10),-44,-17,Vector3(19,-4,-7),-21],
	"attack_wrap":["attack_middle_style80",.27,Vector3(-14,28,5),-14,38,Vector3(9,-30,10),27],
	"attack_high_elbow":["attack_reference_right78",.23,Vector3(-12,10,-6),-39,24,Vector3(16,-12,4),-30],
	"attack_snap":["attack_pin_right",.18,Vector3(-5,17,12),-11,-22,Vector3(21,-16,-4),24],
	"attack_wide_draw":["attack_middle_style_right80",.32,Vector3(-9,26,-12),-24,40,Vector3(13,-24,8),39],
	"attack_quick_punch":["attack_middle79",.16,Vector3(-4,12,4),-18,-18,Vector3(18,-8,-7),-19],
	"attack_drift":["attack_v26_01",.21,Vector3(-7,16,-14),-35,19,Vector3(10,-20,11),28],
	"attack_pipe_arch":["attack_line",.32,Vector3(-16,18,3),-41,33,Vector3(22,-17,-5),18],
	"attack_back_whip":["attack_pin_right",.28,Vector3(-11,21,11),-27,-21,Vector3(18,-25,-7),-31],
	"set_window":["set",.24,Vector3(10,0,0),24,32,Vector3(-10,0,0),12],
	"set_pivot":["set_left_front",.20,Vector3(5,-20,7),14,-22,Vector3(-7,18,-6),26],
	"set_chase":["set_running_front",.29,Vector3(14,11,-9),32,24,Vector3(-10,-13,4),-16],
	"set_blind":["set_back",.18,Vector3(6,4,0),17,36,Vector3(14,-8,2),-12],
	"set_reverse":["set_left_back",.25,Vector3(-8,22,-6),28,-24,Vector3(9,-17,8),19],
	"set_rescue":["set_short_back",.31,Vector3(13,-13,11),36,23,Vector3(-12,9,-7),-19],
	"set_long_push":["set_short_front",.30,Vector3(14,10,5),32,34,Vector3(-14,-7,-4),21],
	"set_turn_out":["set_running_front",.23,Vector3(9,-24,-7),18,-25,Vector3(-9,20,7),-24],
	"set_quick_pop":["fast_set",.16,Vector3(7,5,1),16,29,Vector3(-7,-6,0),14],
	"set_quick_flick":["fast_set_back",.19,Vector3(-6,-9,-5),21,-28,Vector3(10,12,3),-14],
	"receive_cradle":["receive_front75",.29,Vector3(10,2,0),19,26,Vector3(-10,0,0),22],
	"receive_sink":["receive_braced80",.19,Vector3(6,-6,-5),11,-18,Vector3(14,8,2),-16],
	"receive_scoop":["receive_step",.25,Vector3(17,4,-3),25,17,Vector3(-12,-5,2),26],
	"receive_open_left":["receive_left75",.24,Vector3(10,19,9),16,27,Vector3(3,-15,-9),20],
	"receive_open_right":["receive_right75",.24,Vector3(10,-19,-9),16,27,Vector3(3,15,9),20],
	"receive_drop_left":["receive_knee80",.19,Vector3(9,13,12),14,-21,Vector3(12,-16,-8),-17],
	"receive_drop_right":["receive_knee_right80",.19,Vector3(9,-13,-12),14,-21,Vector3(12,16,8),-17],
	"receive_reach_left":["receive_low76",.22,Vector3(13,17,6),18,20,Vector3(-6,-19,-5),12],
	"receive_reach_right":["receive_low_right76",.22,Vector3(13,-17,-6),18,20,Vector3(-6,19,5),12],
	"receive_cushion":["receive_platform80",.25,Vector3(14,-9,4),23,-15,Vector3(-8,12,-4),17],
	"power_long":["power",.38,Vector3(-12,20,-8),-35,26,Vector3(18,-19,8),31],
	"power_tuck":["power",.23,Vector3(-6,9,5),-12,-26,Vector3(21,-8,-5),-22],
	"power_bow":["power",.31,Vector3(-16,15,2),-43,34,Vector3(13,-16,3),20],
	"power_slice":["power",.27,Vector3(-8,26,11),-24,15,Vector3(10,-27,-8),37],
	"power_fast":["power",.19,Vector3(-5,12,-10),-17,-14,Vector3(17,-12,10),-33],
	"float_shoulder":["float",.26,Vector3(-3,12,5),-20,21,Vector3(6,-9,-3),18],
	"float_hold":["float",.34,Vector3(-8,4,0),-35,-16,Vector3(4,0,0),-13],
	"float_compact":["float",.18,Vector3(4,8,-4),-9,34,Vector3(9,-5,5),24],
	"float_turn":["float",.29,Vector3(-4,21,-6),-26,-25,Vector3(5,-18,7),-24],
	"float_high":["float",.22,Vector3(-11,6,9),-41,17,Vector3(10,-8,-5),32],
	"dive_brake":["dive_libero_slide",.25,Vector3(8,12,5),14,15,Vector3(-8,-10,-6),18],
	"dive_rebound":["dive_libero_floor",.23,Vector3(9,-10,-4),18,-16,Vector3(-11,8,4),19],
	"dive_lateral":["dive_libero_side",.24,Vector3(5,16,7),11,18,Vector3(-6,-13,-6),14],
	"dive_lateral_right":["dive_libero_side_right",.24,Vector3(5,-16,-7),11,18,Vector3(-6,13,6),14],
	"run_drive":["run",9,16],
	"run_scan":["run",4,-11],
	"ready_split":["ready",6,10],
	"shuffle_left_cover":["shuffle_left",7,12],
	"shuffle_right_cover":["shuffle_right",7,-12],
	"walk_reset":["walk",-3,7],
}

const BROKEN := {
	"attack_match_pin_open":"attack_broken_reach",
	"attack_match_pin_line":"attack_broken_fade",
	"attack_match_pin_cross":"attack_broken_jammed",
	"attack_match_opposite_line":"attack_broken_highhook",
	"attack_match_opposite_close":"attack_broken_scramble",
	"attack_match_opposite_reach":"attack_broken_outside",
	"attack_match_first":"attack_broken_shortarm",
	"attack_match_seven":"attack_broken_sideways",
	"attack_match_pipe":"attack_broken_late",
	"attack_match_back_right":"attack_broken_shoulder",
	"set_match_front_square":"set_broken_stagger",
	"set_match_front_open":"set_broken_rescue_left",
	"set_match_front_penetration":"set_broken_retreat",
	"set_match_back_still":"set_broken_reverse_hold",
	"set_match_back_turn":"set_broken_falling",
	"set_match_back_low":"set_broken_backpedal",
	"set_match_high_outside":"set_broken_low_lift",
	"set_match_high_running":"set_broken_running_hook",
	"set_match_quick_square":"set_broken_hurried",
	"set_match_quick_back":"set_broken_blind_pop",
	"receive_match_float":"receive_broken_clasp",
	"receive_match_power":"receive_broken_chest",
	"receive_match_short":"receive_broken_shovel",
	"receive_match_shuffle_left":"receive_broken_trail_left",
	"receive_match_shuffle_right":"receive_broken_trail_right",
	"receive_match_knee_left":"receive_broken_brace_left",
	"receive_match_knee_right":"receive_broken_brace_right",
	"receive_match_low_left":"receive_broken_skid_left",
	"receive_match_low_right":"receive_broken_skid_right",
	"receive_match_recycle":"receive_broken_fists",
	"block_left112":"block_broken_close_left",
	"block_v26_01":"block_broken_drift_left",
	"block_right112":"block_broken_close_right",
	"block_v26_02":"block_broken_drift_right",
	"block":"block_broken_narrow",
	"block_press112":"block_broken_split",
	"block_v26_03":"block_broken_chase",
	"block_v26_05":"block_broken_press",
	"block_v26_06":"block_broken_twist",
	"block_v26_07":"block_broken_recoil",
}
const ALTERNATES := {
	"attack_match_pin_open":"attack_arc_draw",
	"attack_match_pin_line":"attack_line_high",
	"attack_match_pin_cross":"attack_wrap",
	"attack_match_opposite_line":"attack_high_elbow",
	"attack_match_opposite_close":"attack_snap",
	"attack_match_opposite_reach":"attack_wide_draw",
	"attack_match_first":"attack_quick_punch",
	"attack_match_seven":"attack_drift",
	"attack_match_pipe":"attack_pipe_arch",
	"attack_match_back_right":"attack_back_whip",
	"set_match_front_square":"set_window",
	"set_match_front_open":"set_pivot",
	"set_match_front_penetration":"set_chase",
	"set_match_back_still":"set_blind",
	"set_match_back_turn":"set_reverse",
	"set_match_back_low":"set_rescue",
	"set_match_high_outside":"set_long_push",
	"set_match_high_running":"set_turn_out",
	"set_match_quick_square":"set_quick_pop",
	"set_match_quick_back":"set_quick_flick",
	"receive_match_float":"receive_cradle",
	"receive_match_power":"receive_sink",
	"receive_match_short":"receive_scoop",
	"receive_match_shuffle_left":"receive_open_left",
	"receive_match_shuffle_right":"receive_open_right",
	"receive_match_knee_left":"receive_drop_left",
	"receive_match_knee_right":"receive_drop_right",
	"receive_match_low_left":"receive_reach_left",
	"receive_match_low_right":"receive_reach_right",
	"receive_match_recycle":"receive_cushion",
	"dive_libero_side":"dive_lateral",
	"dive_libero_side_right":"dive_lateral_right",
	"dive_libero_slide":"dive_brake",
	"dive_libero_floor":"dive_rebound",
}
const EXTRA_SERVICES := {
	"power":["power_broken_chase","power_broken_late","power_broken_toss_left","power_broken_counter","power_broken_deep","power_broken_short","power_broken_hip","power_broken_recoil","power_broken_high","power_broken_snap"],
	"float":["float_broken_drift","float_broken_check","float_broken_low","float_broken_push","float_broken_hold","float_broken_cross","float_broken_late","float_broken_flat","float_broken_tap","float_broken_reach"]
}
const SERVICES := {
	"power":["power_long","power_tuck","power_bow","power_slice","power_fast"],
	"float":["float_shoulder","float_hold","float_compact","float_turn","float_high"]
}

static func serve(action:String,index:int)->String:
	var slot:=posmod(index,15)
	if slot%3==0:return SERVICES[action][slot/3]
	return EXTRA_SERVICES[action][slot-int(slot/3)-1]

static func alternate(source:String,serial:int,pressure:bool=false)->String:
	# Difficult balls sometimes bypass the match selector entirely. Only
	# substitute a take built on exactly the same supports and contact.
	if pressure and source in ["attack_pin_left","attack_pin_right","attack_middle79","receive_braced80","receive_platform80","receive_knee80","receive_knee_right80"]:
		if posmod(hash([serial,source,11]),100)<62:
			for candidate in BROKEN.values():
				if KEYS[candidate][0]==source:return candidate
	if BROKEN.has(source) and posmod(hash([source,serial,17]),100)<(72 if pressure else 29):
		return BROKEN[source]
	if not ALTERNATES.has(source): return source
	return ALTERNATES[source] if posmod(hash([serial,source]),10)<7 else source

static func source_time(time: float, _c: float, _d: float) -> float:
	return time

static func turn(p,n,b,joint,axis,angle: float):
	var i: int = n.find(joint)
	if i >= 0: Rig._rotate_subtree(p,b,i,axis,deg_to_rad(angle))

static func swivel(p,n,b,side: String,angle: float):
	# Swivel around the upper arm to wrist chord. Preserve hand orientation.
	var hand: int = n.find(side+"Hand")
	var axis: Vector3 = p[hand].origin-p[n.find(side+"Arm")].origin
	turn(p,n,b,side+"Arm",axis,angle)
	turn(p,n,b,side+"Hand",axis,-angle)

static func shape(p:Array[Transform3D],n:Array[String],b:Array[int],t:float,c:float,d:float,label:String)->Array[Transform3D]:
	var k:Array=KEYS[label]
	if k.size()==5:
		return broken_pose(p,n,b,t,c,d,label,k)
	if k.size()==3:
		var cycle:=sin(TAU*t/d)
		var pulse:=cos(TAU*t/d)
		turn(p,n,b,"Spine1",Vector3.RIGHT,k[1]+2.*pulse)
		turn(p,n,b,"Spine2",Vector3.UP,k[2]*cycle)
		turn(p,n,b,"Neck",Vector3.UP,-.75*k[2]*cycle)
		for side in ["Left","Right"]:
			var sign_side:=1. if side=="Left" else -1.
			turn(p,n,b,side+"Arm",Vector3.RIGHT,sign_side*k[2]*pulse-k[1])
			turn(p,n,b,side+"ForeArm",Vector3.RIGHT,-k[1]*1.6)
		return p
	var a:float=k[1]
	var dive:=label.begins_with("dive")
	var hit:bool=label.begins_with("attack") or k[0] in ["power","float"]
	var platform:=label.begins_with("receive")
	var load:=Rig._bell(t,maxf(0.,c-a*2.05),c-a,c-.039)
	var release:=Rig._bell(t,c+.039,c+(.19 if hit else .145),minf(d,c+(.50 if hit else .37)))
	var gather:=Rig._bell(t,maxf(0.,c-a*2.1),c-a*1.35,c-.075)
	var through:=Rig._bell(t,maxf(0.,c-a),c,minf(d,c+.23))
	if dive:
		release=Rig._bell(t,c+.09,c+.36,minf(d,c+.78))
		through=0.
	var chest:Vector3=k[2]*load+k[5]*release
	turn(p,n,b,"Spine1",Vector3.RIGHT,chest.x)
	turn(p,n,b,"Spine2",Vector3.UP,chest.y)
	turn(p,n,b,"Spine2",Vector3.BACK,chest.z)
	turn(p,n,b,"Neck",Vector3.UP,-.72*chest.y)
	turn(p,n,b,"Neck",Vector3.RIGHT,-.65*chest.x)
	if hit:
		turn(p,n,b,"LeftArm",Vector3.RIGHT,k[3]*load+k[6]*through*.75)
		turn(p,n,b,"LeftArm",Vector3.BACK,k[6]*(gather-.55*release))
		turn(p,n,b,"LeftForeArm",Vector3.RIGHT,-absf(k[6])*through)
		turn(p,n,b,"RightArm",Vector3.BACK,k[4]*gather*.7-k[6]*release)
		turn(p,n,b,"RightForeArm",Vector3.RIGHT,-17.*load+(6. if k[0]=="float" else 21.)*release)
		swivel(p,n,b,"Right",k[4]*(load+.42*through))
	else:
		for side in ["Left","Right"]:
			var s:=1. if side=="Left" else -1.
			turn(p,n,b,side+"Arm",Vector3.RIGHT,k[3]*load-(0. if dive else k[6]*release))
			turn(p,n,b,side+"Arm",Vector3.BACK,s*(absf(k[4])*gather+(.0 if platform or dive else 11.)*release))
			swivel(p,n,b,side,s*k[4]*(gather+.58*through))
			if not platform and not dive:
				turn(p,n,b,side+"Hand",Vector3.RIGHT,-18.*load+21.*release)
			if dive:
				var push:=Rig._bell(t,c+.25,c+.58,minf(d,c+1.02))
				turn(p,n,b,side+"Arm",Vector3.RIGHT,-k[6]*push)
				turn(p,n,b,side+"ForeArm",Vector3.RIGHT,21.*push)
	return p
# A late counterbalance on the way down, after the first absorption.
# Keep the supporting leg chain intact and rotate elbows about the wrist chord.
static func broken_pose(p:Array[Transform3D],n:Array[String],b:Array[int],t:float,c:float,d:float,label:String,k:Array)->Array[Transform3D]:
	var a:float=k[1]
	var anticipate:=Rig._bell(t,maxf(0.,c-2.*a),c-a,c-.042)
	var gather:=Rig._bell(t,maxf(0.,c-1.6*a),c-.72*a,c-.041)
	var impact:=Rig._bell(t,maxf(0.,c-a),c,minf(d,c+.18))
	var absorb:=Rig._bell(t,c+.041,c+.135,minf(d,c+.34))
	var regain:=Rig._bell(t,c+.14,c+.29,minf(d,c+.56))
	if anticipate+gather+impact+absorb+regain<=.00001:return p
	var side_load:Vector3=k[2]
	var lead:float=k[3]
	var trailing:float=k[4]
	var swing:bool=label.begins_with("attack") or k[0]=="power" or k[0]=="float"
	var dig:=label.begins_with("receive")
	var wall:=label.begins_with("block")
	var bank:=side_load.z*(anticipate+.74*absorb-.45*regain)
	var twist:=side_load.y*(anticipate-.88*absorb+.34*regain)
	var pitch:=side_load.x*anticipate+(11. if swing or dig else -6.)*absorb-4.*regain
	turn(p,n,b,"Spine1",Vector3.RIGHT,pitch)
	turn(p,n,b,"Spine2",Vector3.UP,twist)
	turn(p,n,b,"Spine2",Vector3.BACK,bank)
	turn(p,n,b,"Neck",Vector3.BACK,-.67*bank)
	turn(p,n,b,"Neck",Vector3.UP,-.8*twist)
	turn(p,n,b,"Neck",Vector3.RIGHT,-.55*pitch)
	if swing:
		# Free arm searches for balance through contact, hitting arm folds late.
		turn(p,n,b,"LeftArm",Vector3.BACK,lead*gather+trailing*impact-.6*lead*absorb)
		turn(p,n,b,"LeftArm",Vector3.RIGHT,-absf(trailing)*anticipate+lead*impact)
		turn(p,n,b,"LeftForeArm",Vector3.RIGHT,-absf(lead)*(impact+regain))
		turn(p,n,b,"RightArm",Vector3.UP,lead*(anticipate-.65*absorb))
		turn(p,n,b,"RightArm",Vector3.BACK,.72*trailing*gather-lead*absorb)
		turn(p,n,b,"RightForeArm",Vector3.RIGHT,-absf(lead)*anticipate+(4. if k[0]=="float" else 23.)*absorb)
		swivel(p,n,b,"Right",trailing*(gather+.25*impact))
	else:
		var clasp:=label in ["receive_broken_clasp","receive_broken_chest","receive_broken_fists"]
		for side in ["Left","Right"]:
			var s:=1. if side=="Left" else -1.
			var lag:=gather if s*lead>0. else anticipate
			var open:float=absf(trailing)*lag
			if dig:
				turn(p,n,b,side+"Arm",Vector3.RIGHT,(12. if clasp else 18.)*anticipate-lead*.58*absorb)
				turn(p,n,b,side+"Arm",Vector3.BACK,s*(.42*open+absf(lead)*regain))
				turn(p,n,b,side+"ForeArm",Vector3.RIGHT,-(23. if clasp else 9.)*(gather+absorb))
				turn(p,n,b,side+"Hand",Vector3.UP,s*(22. if clasp else 6.)*impact)
			elif wall:
				turn(p,n,b,side+"Arm",Vector3.RIGHT,lead*lag+trailing*.50*absorb)
				turn(p,n,b,side+"Arm",Vector3.BACK,s*.55*open+bank*.6)
				turn(p,n,b,side+"Hand",Vector3.RIGHT,16.*absorb)
			else:
				turn(p,n,b,side+"Arm",Vector3.RIGHT,absf(lead)*lag-14.*absorb)
				turn(p,n,b,side+"Arm",Vector3.BACK,s*.55*open+trailing*.45*absorb)
				turn(p,n,b,side+"ForeArm",Vector3.UP,s*lead*.54*anticipate)
				turn(p,n,b,side+"Hand",Vector3.RIGHT,-16.*gather+25.*absorb)
			swivel(p,n,b,side,s*trailing*(.65*lag+.55*impact))
	return p