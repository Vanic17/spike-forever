extends RefCounted
# Japan-Italy 15'-25'. Hand-keyed offsets in degrees on compatible support clips.
# Group, load time, torso preparation, exit, arm sweep, elbow lead, recovery seconds.
const R = preload("res://src/rally_performances.gd")
const KEYS = {
	"receive_jp_drift_left":["receive_left75","left",.24,Vector3(5,16,10),Vector3(-6,9,6),18,-12,.34],
	"receive_jp_check_left":["receive_step","left",.16,Vector3(14,-6,8),Vector3(6,18,-5),-12,16,.29],
	"receive_jp_cross_left":["receive_platform80","left",.28,Vector3(8,21,-4),Vector3(10,-11,8),-17,9,.43],
	"receive_jp_brake_right":["receive_right75","right",.19,Vector3(10,-11,-13),Vector3(8,15,4),16,14,.32],
	"receive_jp_trail_right":["receive_platform80","right",.27,Vector3(4,-22,3),Vector3(-7,-8,-11),-14,-14,.39],
	"receive_jp_reach_right":["receive_step","right",.21,Vector3(15,4,-10),Vector3(6,-16,3),20,-6,.36],
	"receive_jp_fold_left":["receive_knee80","low_l",.18,Vector3(9,8,12),Vector3(13,13,9),-12,13,.46],
	"receive_jp_scoop_left":["receive_low76","low_l",.23,Vector3(16,-9,4),Vector3(-9,18,-3),19,-8,.42],
	"receive_jp_drop_right":["receive_knee_right80","low_r",.15,Vector3(6,-6,-12),Vector3(15,-9,-10),-16,-11,.49],
	"receive_jp_hook_right":["receive_low_right76","low_r",.25,Vector3(12,-18,-5),Vector3(-6,13,-8),16,10,.39],
	"receive_jp_heel":["receive_braced80","fast",.15,Vector3(-7,8,4),Vector3(-10,-8,6),-21,6,.31],
	"receive_jp_ribs":["receive_platform80","fast",.17,Vector3(10,-9,1),Vector3(15,4,-6),14,-16,.34],
	"receive_jp_recoil":["receive_braced80","fast",.21,Vector3(5,13,-5),Vector3(-5,17,5),-14,11,.41],
	"receive_jp_poke":["receive_step","short",.23,Vector3(17,5,-4),Vector3(11,-12,7),20,6,.4],
	"receive_jp_lift":["receive_front75","short",.29,Vector3(10,-13,5),Vector3(-12,6,-3),-17,13,.38],
	"receive_jp_tuck":["receive_platform80","short",.16,Vector3(9,4,9),Vector3(5,12,-9),12,-17,.27],
	"attack_jp_escape":["attack_reference78","pin",.29,Vector3(-8,18,12),Vector3(16,-15,8),-27,19,.45],
	"attack_jp_crowded":["attack_pin_left","pin",.16,Vector3(10,-13,-6),Vector3(8,18,-12),23,-15,.31],
	"attack_jp_sail":["attack_middle_style80","pin",.32,Vector3(-11,9,-14),Vector3(12,-21,3),-15,-22,.48],
	"attack_jp_wrap":["attack_reference_right78","opp",.26,Vector3(-5,-19,8),Vector3(13,19,-9),21,17,.39],
	"attack_jp_retract":["attack_pin_right","opp",.18,Vector3(9,10,12),Vector3(16,-10,5),-24,-12,.35],
	"attack_jp_fallaway":["attack_middle_style_right80","opp",.3,Vector3(-10,-7,-13),Vector3(5,20,11),-18,24,.46],
	"attack_jp_snap":["attack_middle79","mid",.14,Vector3(-5,12,4),Vector3(16,-6,-5),18,-17,.29],
	"attack_jp_late_turn":["attack_middle79","mid",.19,Vector3(6,-12,7),Vector3(7,17,8),-21,13,.35],
	"attack_jp_drift":["attack_line","pipe",.3,Vector3(-9,13,-8),Vector3(15,-18,-7),-22,17,.44],
	"attack_jp_chase":["attack_pin_right","pipe",.24,Vector3(10,-14,8),Vector3(14,12,10),21,-19,.41],
	"set_jp_pursuit":["set_running_front","front",.24,Vector3(14,9,6),Vector3(-7,16,4),18,-11,.41],
	"set_jp_under":["set_short_front","front",.18,Vector3(8,-16,-7),Vector3(-11,5,8),-15,12,.32],
	"set_jp_twist":["set_left_back","back",.23,Vector3(-6,19,7),Vector3(10,-16,3),14,11,.37],
	"set_jp_rescue":["set_short_back","back",.27,Vector3(11,-8,-9),Vector3(-9,12,-6),-20,-9,.43],
	"set_jp_flick":["fast_set","quick",.14,Vector3(9,11,-4),Vector3(-6,-9,6),15,-9,.27],
	"set_jp_reverse":["fast_set_back","reverse",.17,Vector3(-7,-10,6),Vector3(9,10,-4),-16,12,.3],
}

static func choose(old:String, group:String, serial:int, pressure:bool)->String:
	var roll:=hash([serial,group]) & 0x7fffffff
	if roll%100 >= (72 if pressure else 31):return old
	var pool:Array[String]=[]
	for name:String in KEYS:
		if KEYS[name][1]==group:pool.append(name)
	return old if pool.is_empty() else pool[(roll>>8)%pool.size()]

static func receive(old:String,local:Vector3,kind:String,power:float,speed:float,serial:int)->String:
	if local.y<.59 or local.y>1.65 or absf(local.x)>1.12:return old
	var group:="fast" if power>.65 or kind=="spike" else "short"
	if local.y<.99:group="low_l" if local.x>0 else "low_r"
	elif absf(local.x)>.33:group="left" if local.x>0 else "right"
	return choose(old,group,serial,speed>2.5 or absf(local.x)>.54 or kind in ["block","shank","net"])

static func source_time(t:float,_c:float,_d:float)->float:return t

static func pulse(x:float,peak:float)->float:
	return smoothstep(0.,peak,x)*(1.-smoothstep(peak,1.,x))

static func shape(p:Array[Transform3D],n:Array[String],b:Array[int],t:float,c:float,d:float,label:String)->Array[Transform3D]:
	var k:Array=KEYS[label]
	# Hold several frames around impact so interpolation preserves the strike.
	var pre:=(c-.052-t)/maxf(.01,minf(c-.052,k[2]*2.05))
	var post:=(t-c-.052)/maxf(.01,minf(d-c-.052,k[7]))
	if not ((pre>0 and pre<1) or (post>0 and post<1)):return p
	var load:=pulse(pre,.46)
	var follow:=pulse(post,.36)
	var lag:=pulse(post,.72)
	var chest:Vector3=k[3]*load+k[4]*follow
	chest.z-=k[4].z*.32*lag
	R.turn(p,n,b,"Spine1",Vector3.RIGHT,chest.x)
	R.turn(p,n,b,"Spine2",Vector3.UP,chest.y)
	R.turn(p,n,b,"Spine2",Vector3.BACK,chest.z)
	R.turn(p,n,b,"Neck",Vector3.UP,-.68*chest.y)
	R.turn(p,n,b,"Neck",Vector3.RIGHT,-.55*chest.x)
	R.turn(p,n,b,"Neck",Vector3.BACK,-.48*chest.z)
	for side:String in ["Left","Right"]:
		var s:=1. if side=="Left" else -1.
		var early:=pulse(pre,.64 if s*k[6]>0 else .44)
		var sweep:float=k[5]*(early-.67*follow)
		if label.begins_with("attack"):
			if s>0:
				R.turn(p,n,b,"LeftArm",Vector3.RIGHT,sweep)
				R.turn(p,n,b,"LeftArm",Vector3.BACK,k[6]*(load-lag))
				R.turn(p,n,b,"LeftForeArm",Vector3.RIGHT,-17.*follow)
			else:
				R.swivel(p,n,b,side,k[6]*(load-follow))
				R.turn(p,n,b,"RightForeArm",Vector3.RIGHT,-12.*early+16.*follow)
		else:
			var setting:=label.begins_with("set")
			R.turn(p,n,b,side+"Arm",Vector3.RIGHT,sweep*.7)
			R.turn(p,n,b,side+"Arm",Vector3.BACK,s*(absf(k[6])*early+11.*lag))
			R.turn(p,n,b,side+"ForeArm",Vector3.RIGHT,(-14. if setting else -7.)*early+s*k[6]*lag)
			R.swivel(p,n,b,side,s*k[6]*load)
	return p
