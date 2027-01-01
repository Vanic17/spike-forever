extends RefCounted
## Presentation in metres and seconds. No changes to the actor's collision root,
## the ball clock, the selected hitter or the reachability of a contact.
var active:=false
var last_position:=Vector3.ZERO
var last_action:=""
var last_time:=0.
var bearing:=0.
var follow:=Vector2.ZERO
var read:=Vector2.ZERO
var loading:=0.
var shift:=0.
var energy:=0.
var was_up:=false
var lowest:=0.
var impact:=1.
var load_side:=0.
var pace:=0.
var pelvis:=Vector3.ZERO
var pelvis_rate:=Vector3.ZERO
var last_hip:=Vector3.ZERO
var ankles:=[Vector3.ZERO,Vector3.ZERO]
var ankle_rate:=[Vector3.ZERO,Vector3.ZERO]
var previous_goal:=[Vector3.ZERO,Vector3.ZERO]
var foot_init:=[false,false]
var freedom:=0.
var sole: Array[Vector3]=[Vector3.ZERO,Vector3.ZERO]
var loaded: Array[float]=[0.,0.]
var push: Array[float]=[0.,0.]
var correction:=Vector3.ZERO
var corrective_velocity:=Vector3.ZERO
var contact_side:=-1
var bends:Array[Vector3]=[Vector3.ZERO,Vector3.ZERO]
var entry_speed:=Vector3.ZERO
var brake_foot:=-1
var brake_load:=0.
var lead_foot:=-1
var landing_step:=Vector3.ZERO
var push_out:=Vector3.ZERO
var exit_weight:=0.
var touch_kind:=""
var touch_age:=1.
var touch_side:=0.
var touch_strength:=0.
var support_offsets: Array[Vector3]=[Vector3.ZERO,Vector3.ZERO]

func react(kind:String, lateral:float, strength:float):
	touch_age=0.
	touch_kind=kind
	touch_side=clampf(lateral*2.7,-1.,1.)
	touch_strength=strength

func release_pose(actor, clip, pose:Array[Transform3D], dt:float):
	# Response starts after the authored contact. No additive motion is
	# applied to the cue of a subsequent stroke or to the collision hands.
	touch_age+=dt
	if touch_age>=.31 or actor.post_point:return
	var weight:=smoothstep(.032,.119,touch_age)*(1.-smoothstep(.119,.31,touch_age))*freedom*touch_strength
	if weight<.002:return
	if touch_kind=="shank" and actor.clip_name=="receive":
		actor.rotate_subtree(pose,clip.names.find("Spine1"),Basis.from_euler(Vector3(-.14,.28*touch_side,-.23*touch_side)*weight),clip.parents)
		var side:="Left" if touch_side>0. else "Right"
		actor.rotate_subtree(pose,clip.names.find(side+"Arm"),Basis(Vector3.BACK,.29*touch_side*weight),clip.parents)
	elif touch_kind=="receive" and actor.clip_name=="receive":
		actor.rotate_subtree(pose,clip.names.find("Spine1"),Basis(Vector3.RIGHT,-.085*weight),clip.parents)
	elif touch_kind=="fingers" and actor.clip_name in ["block","receive"]:
		for side in ["Left","Right"]:
			var strongest:=1. if ((side=="Left")== (touch_side>=0.)) else .55
			actor.rotate_subtree(pose,clip.names.find(side+"Hand"),Basis(Vector3.RIGHT,-.44*weight*strongest),clip.parents)
			actor.rotate_subtree(pose,clip.names.find(side+"ForeArm"),Basis(Vector3.RIGHT,-.17*weight*strongest),clip.parents)
	elif touch_kind in ["tape","mesh"] and actor.looping:
		actor.rotate_subtree(pose,clip.names.find("Spine1"),Basis.from_euler(Vector3(.125,.14*touch_side,0.)*weight),clip.parents)

func reset():
	touch_age=1.
	active=false
	foot_init=[false,false]
	follow=Vector2.ZERO
	read=Vector2.ZERO
	loading=0.
	shift=0.
	energy=0.
	was_up=false
	impact=1.
	pace=0.
	pelvis_rate=Vector3.ZERO
	correction=Vector3.ZERO
	corrective_velocity=Vector3.ZERO
	push.fill(0.)
	bends.fill(Vector3.ZERO)
	loaded.fill(0.)
	contact_side=-1
	entry_speed=Vector3.ZERO
	brake_foot=-1
	brake_load=0.
	lead_foot=-1
	landing_step=Vector3.ZERO
	exit_weight=0.
	push_out=Vector3.ZERO

func prepare(actor, clip, pose:Array[Transform3D], dt:float):
	support_offsets.fill(Vector3.ZERO)
	var world:Transform3D=actor.pose_world84()
	var hip:int=clip.names.find("Hips")
	if hip<0:return
	var action:String=actor.clip_name
	var rewind:bool=last_action==action and not actor.looping and actor.animation_time<last_time-.08
	if dt>.085 or rewind or world.origin.distance_squared_to(last_position)>1.:
		reset()
		actor.foot_planted=[false,false]
		actor.foot_weights=[0.,0.]
	var yaw:=atan2(world.basis.z.x,world.basis.z.z)
	var age:float=actor.animation_time-clip.contact_time
	var jump:bool=not actor.looping and action in ["attack","block","power","float","set","fast_set","dump"]
	var save:bool=action in ["dive","recovery"]
	var serving:bool=action in ["serve_idle","float","power"]
	freedom=1. if actor.looping else smoothstep(.055,.218,absf(age))
	if serving and (action=="serve_idle" or age<0.):freedom=0.
	if not active:
		bearing=yaw
		pelvis=pose[hip].origin
		last_hip=pelvis
		active=true
	last_action=action
	last_time=actor.animation_time
	last_position=world.origin
	pace=lerpf(pace,actor.velocity.length(),1.-exp(-dt*17.))
	var inverse:=world.basis.inverse()
	var local:Vector3=inverse*actor.velocity
	var accel:Vector3=inverse*actor.acceleration
	# A middle can receive a new court-facing yaw on the very tick of the
	# decoy. Start opening to the net during the approach, before that cut.
	var intent:=yaw
	if actor.looping and actor.middle_ready:
		intent=lerp_angle(yaw,PI if actor.team==0 else 0.,smoothstep(.0,.85,actor.middle_load)*.95)
	var turn:=wrapf(intent-bearing,-PI,PI)
	bearing+=clampf(turn*(1.-exp(-dt*28.)),-dt*9.5,dt*9.5)
	var residual:=wrapf(bearing-yaw,-PI,PI)*freedom
	if absf(residual)>.0001:
		var rot:=Basis(Vector3.UP,residual)
		var rotation:=Transform3D(rot,Vector3.ZERO)
		for index in actor.subtree_indices[hip]:
			pose[index]=rotation*pose[index]
	if freedom<.001:bearing=yaw
	# Acceleration loads the opposite hip. As the foot pushes, the chest
	# follows. At rest an athlete shifts weight between the two soles.
	if touch_age<.31:release_pose(actor,clip,pose,dt)
	var standing:=1.-smoothstep(.12,1.9,pace)
	var attacking:bool=actor.pin_run104 or actor.middle_ready
	var focus:=1. if actor.ready_stance or actor.block_ready_stance else (.65 if attacking else .31)
	loading=lerpf(loading,focus if actor.looping and not actor.post_point else 0.,1.-exp(-dt*11.))
	var target:Vector3=inverse*(actor.target-world.origin)
	var anticipation:=Vector2(target.x,target.z).limit_length(1.)*standing
	var thrust:=Vector2(accel.x,accel.z).limit_length(20.)*.05
	read=read.lerp(anticipation*.45+thrust*.55,1.-exp(-dt*15.))
	follow=follow.lerp(read,1.-exp(-dt*8.))
	var t:float=actor.idle_time*(2.85+.53*actor.intent.individuality)+actor.number*2.7
	var transfer:float=.50*sin(t)+.32*sin(.57*t+1.1)+.18*sin(1.37*t+.6)
	shift=lerpf(shift,transfer*standing*loading,1.-exp(-dt*9.))
	var low_l:float=pose[clip.names.find("LeftToeBase")].origin.y
	var low_r:float=pose[clip.names.find("RightToeBase")].origin.y
	var low:=minf(low_l,low_r)
	# Keep the approach velocity in court coordinates through braking and turns.
	var entering:bool=actor.defense_flow.intercepting or (action=="receive" and not actor.looping and age<0.)
	var rate:=19. if actor.velocity.length_squared()>entry_speed.length_squared() else 5.2
	entry_speed=entry_speed.lerp(actor.velocity,1.-exp(-dt*rate))
	var entry:Vector3=inverse*entry_speed
	var pressing:=0.
	if entering:
		var decel:=maxf(0.,-accel.dot(entry.normalized()))
		var gather:=smoothstep(.0,.11,-age)*(1.-smoothstep(.18,.32,-age)) if action=="receive" else 0.
		pressing=smoothstep(.55,2.95,entry.length())*maxf(gather,smoothstep(3.,16.,decel))
		if pressing>.07 and (brake_foot<0 or brake_load<.16):
			# Select the shoe furthest down the running lane in this pose,
			# independent of handedness, yaw and the clip's left/right naming.
			var across:Vector3=pose[clip.names.find("LeftToeBase")].origin-pose[clip.names.find("RightToeBase")].origin
			brake_foot=0 if across.dot(entry)+.85*(low_r-low_l)>0. else 1
	brake_load=lerpf(brake_load,pressing,1.-exp(-dt*(27. if pressing>brake_load else 16.)))
	if brake_load<.01:brake_foot=-1
	var exiting:bool=not actor.looping and ((save and age>.20 and actor.motion_lock<.29) or (action=="receive" and age>.085 and age<.40))
	var rise:=smoothstep(.28,.65,pose[hip].origin.y) if save else 1.
	var new_way:=Vector3(target.x,0.,target.z).limit_length(1.)
	exit_weight=lerpf(exit_weight,rise*new_way.length() if exiting else 0.,1.-exp(-dt*14.))
	if exiting:
		push_out=push_out.lerp(world.basis*new_way,1.-exp(-dt*12.))
	var outgoing:Vector3=inverse*push_out
	impact+=dt
	if jump and low>.245:was_up=true
	if was_up and low<.15:
		if jump and age>.125:
			energy=lerpf(.43,1.,smoothstep(.35,3.8,(lowest-low)/maxf(.001,dt)))
			var bias:=clampf((low_r-low_l)*9.+entry.x*.12,-1.,1.)
			lead_foot=0 if bias>=0. else 1
			var leading:Vector3=pose[clip.names.find("LeftFoot" if lead_foot==0 else "RightFoot")].origin
			load_side=signf(leading.x-pose[hip].origin.x)*lerpf(.42,1.,absf(bias))
			impact=0.
		was_up=false
	if not jump:was_up=false
	lowest=low
	var compression:=smoothstep(0.,.079,impact)*(1.-smoothstep(.079,.255,impact))*energy
	var next_step:=smoothstep(.10,.23,impact)*(1.-smoothstep(.23,.395,impact))*energy
	var grounded:=1.-smoothstep(.11,.22,low)
	var drive:=loading*grounded*freedom
	var offset:=Vector3(.028*shift-.028*read.x*drive,-(.012*absf(shift)+.021*read.length()*drive),.021*follow.y*drive)
	offset+=Vector3(.042*load_side,-.071,.029)*compression
	landing_step=new_way*next_step
	offset+=landing_step*.046+Vector3(local.x*.004,.009,local.z*.004)*next_step
	if save or serving:offset=Vector3.ZERO
	if not serving:
		var stop:=brake_load*grounded
		offset+=Vector3(.036*clampf(entry.x,-1.,1.),-.056,.029*clampf(entry.z,-1.,1.))*stop
		offset+=(outgoing*.055+entry.limit_length(1.)*.018+Vector3.DOWN*.026)*exit_weight*grounded
		var turn_out:float=outgoing.x*exit_weight*.18+landing_step.x*.12
		if absf(turn_out)>.001:
			actor.rotate_subtree(pose,clip.names.find("Spine1"),Basis(Vector3.UP,turn_out*freedom),clip.parents)
	# Track the moving hip even while airborne. Switching the smoothing
	# off at takeoff and back on when the first shoe crossed 11 cm caused
	# a second impact while the other foot was still in the air.
	var raw:=pose[hip].origin
	var moving:=raw+offset*freedom
	var speed:=((moving-last_hip)/maxf(dt,.001)).limit_length(4.5)
	last_hip=moving
	var goal:=moving+speed*minf(.009,dt*.65)
	var omega:=lerpf(36.,50.,smoothstep(.8,4.6,pace))
	var diff:=pelvis-goal
	var decay:=exp(-omega*dt)
	var step:=(pelvis_rate+omega*diff)*dt
	pelvis=goal+(diff+step)*decay
	pelvis_rate=((pelvis_rate-omega*step)*decay).limit_length(6.)
	var displacement:=(pelvis-raw).limit_length(.115)*freedom
	if jump:displacement*=smoothstep(.095,.23,age)
	if save:displacement.y=maxf(displacement.y,.105-raw.y)
	# Compensate for a trailing support before doing knee IK. A straight leg
	# cannot hold its footprint when the hip runs past the reach sphere.
	var adjust:=Vector3.ZERO
	if not save and not serving and freedom>.001 and grounded>.001:
		for k in 2:
			if actor.foot_weights[k]<.1:continue
			var side:="Left" if k==0 else "Right"
			var upper:Vector3=pose[clip.names.find(side+"UpLeg")].origin
			var knee:Vector3=pose[clip.names.find(side+"Leg")].origin
			var ankle_pos:Vector3=pose[clip.names.find(side+"Foot")].origin
			var toe:Vector3=pose[clip.names.find(side+"ToeBase")].origin
			var point:Vector3=inverse*(actor.foot_anchors[k]-world.origin+sole[k])-(toe-ankle_pos)*.88
			var chain:=point-upper-displacement-adjust
			var length:=chain.length()
			var reach:=upper.distance_to(knee)+knee.distance_to(ankle_pos)-.017
			if length>reach:
				adjust+=chain*((length-reach)/length)*smoothstep(.1,.94,actor.foot_weights[k])
	adjust=adjust.limit_length(.048)
	var lag:=correction-adjust
	var advance:=(corrective_velocity+lag*29.)*dt
	correction=adjust+(lag+advance)*exp(-29.*dt)
	corrective_velocity=(corrective_velocity-advance*29.)*exp(-29.*dt)
	displacement+=correction*grounded*freedom
	if displacement.length_squared()>.00000001:
		for index in actor.subtree_indices[hip]:
			pose[index].origin+=displacement
		support_offsets[0]=displacement*(1.-smoothstep(.085,.195,low_l))
		support_offsets[1]=displacement*(1.-smoothstep(.085,.195,low_r))
	if drive>.001:
		var spine:=Basis.from_euler(Vector3(.064*read.y+.018*absf(shift),.087*(read.x-follow.x),-.054*read.x-.021*shift)*drive)
		actor.rotate_subtree(pose,clip.names.find("Spine1"),spine,clip.parents)

# Track a sole target continuously through planting and release. A
# goal can move very abruptly at the junction between a slide and a run cycle.
func ankle(index:int, goal:Vector3, dt:float, floor_y:float, lock:float) -> Vector3:
	var result:=goal
	if foot_init[index] and dt<.085:
		var omega:=lerpf(36.,54.,smoothstep(1.,5.,pace))
		var velocity:Vector3=((goal-previous_goal[index])/dt).limit_length(7.5)
		var aim:=goal+velocity*minf(.65*dt,.011)*(1.-lock)
		var error:Vector3=ankles[index]-aim
		var decay:=exp(-omega*dt)
		var delta:Vector3=(ankle_rate[index]+omega*error)*dt
		ankle_rate[index]=((ankle_rate[index]-omega*delta)*decay).limit_length(9.)
		var solved:Vector3=aim+(error+delta)*decay
		# Keep damping on release. Fading from a hard constraint on a single
		# tick produces a speed spike as the free ankle catches up.
		# A hard distance limit made a planted shoe cover 25 cm in a
		# single frame during a turn. Follow continuously; the two-bone
		# solver limits reach, so this target never lengthens the shin.
		result=solved
	else:
		ankle_rate[index]=Vector3.ZERO
	if result.y<floor_y:
		result.y=floor_y
		ankle_rate[index].y=maxf(0.,ankle_rate[index].y)
	previous_goal[index]=goal
	ankles[index]=result
	foot_init[index]=true
	return result
