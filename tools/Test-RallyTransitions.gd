extends SceneTree
# Fixed seeds, physical contacts, no player files. Run with an isolated APPDATA.
const Delivery=preload("res://src/set_delivery.gd")
const State=preload("res://src/online_state.gd")
const Net=preload("res://src/net_dynamics.gd")
var g
var failures:=0
var runs:=0
var distances:Array[float]=[]
var contacts:=0

func _initialize():
	call_deferred("run")

func check(ok:bool, description:String):
	if not ok:
		failures+=1
		print("FAIL ",description)

func run():
	seed(2930)
	g=load("res://src/main.tscn").instantiate()
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	g.self_test=true
	g.demo=false
	g.started=true
	g.replay.enabled=false
	g.match_audio.enabled=false
	for p in g.players:p.set_process(false)
	check_rise()
	check_spread()
	check_impacts()
	for team in 2:
		for rotation in [3,4,5]:
			for quick in [false,true]:
				for stats in [false,true]:
					check_run(team,rotation,quick,stats)
	distances.sort()
	print("RESULT runs ",runs," strikes ",contacts," runway range ",distances.min()," / ",distances.max()," failures ",failures)
	g.free()
	quit(1 if failures>0 else 0)

func check_spread():
	g.use_player_stats=true
	var means:=[]
	for grade in [2,1,0]:
		var quality:float=g.PlayerStats.settings().set_strength[grade]
		var sum:=0.
		var sides:=[0,0,0,0]
		var tempo:=[0,0]
		for n in 512:
			var team:=n%2
			var side:=1. if team==0 else -1.
			g.rotations=[0,0]
			g.possession=team
			g.setter=team*6+5
			g.players[g.setter].velocity=Vector3.RIGHT*(2-grade)*1.6
			g.hitter=team*6+2
			g.hitter_action="attack"
			g.fast_set=false
			g.stats_set_grade=grade
			g.set_quality=quality
			g.pass_quality=quality
			g.out_of_system=1
			g.destination=2
			g.rng.seed=n*781+8
			var point:=Vector3(3.4*side,3.10,1.05*side)
			var sample:=Delivery.release(g,point,quality,false)
			var offset:=Vector2(sample.x-point.x,sample.z-point.z)*side
			sum+=offset.length()
			sides[0 if offset.x<0. else 1]+=1
			sides[2 if offset.y<0. else 3]+=1
			tempo[0 if sample.w<0. else 1]+=1
			check(sample.z*side>=.459 and sample.z*side<=2.49 and absf(sample.x)<=4.231,"lane bounds")
		means.append(sum/512.)
		check(sides.min()>150 and tempo.min()>125,"two signed dimensions and tempo")
		print("CHECK grade ",grade," mean deviation ",sum/512.," counts ",sides," pace ",tempo)
	check(means[2]>means[1]*1.6 and means[1]>means[0]*2.,"spread increases with difficulty")

func check_impacts():
	for kind in ["tape","mesh","fingers","shank"]:
		var bank:Array=g.match_audio.banks[kind]
		check(bank.size()==3,"variants "+kind)
		for sound in bank:
			check(sound.get_length()>.10 and sound.mix_rate==24000 and not sound.stereo,"pcm "+kind)
		check(bank[0].data!=bank[1].data,"variation "+kind)
	var ball:=Vector3(2.,-3.,17.)
	var tape:=Net.response(ball,2.50)
	var mesh:=Net.response(ball,2.12)
	check(tape.z>0. and mesh.z<0. and tape.length()<ball.length() and mesh.length()<ball.length(),"net dissipates energy")
	g.reset_rally()
	g.players[2].d_approach=true
	g.players[2].swing_load=Vector2(.42,.64)
	g.players[2].apply_pose(.016)
	g.contact_feedback(2,"fingers",.83)
	var decoded:=State.decode(State.encode(State.capture(g)))
	check(decoded.last_impact.kind=="fingers" and decoded.last_impact.actor==2,"impact replication")
	check(decoded.players[2].d_approach and decoded.players[2].swing_load.distance_to(Vector2(.42,.64))<.002,"posture replication")
	var p=g.players[2]
	p.play("block",1.,false)
	p.animation_time=p.clips.block.contact_time+.15
	p.apply_pose(.016)
	check(p.balance.touch_age<.31,"wrist reaction")

func check_run(team:int,rotation:int,quick:bool,stats:bool):
	g.use_player_stats=stats
	g.rotations=[rotation,rotation]
	g.server=1-team
	g.rng.seed=40001
	g.shot_serial=0
	g.reset_rally()
	g.possession=team
	g.receiver=team*6+4
	g.set_dir=2
	g.players[g.receiver].position=g.Tactics.world(team,0,5.5)
	g.players[team*6+5].position=g.Tactics.world(team,1.65,2.)
	g.ball_pos=g.players[g.receiver].contact_world("receive")
	g.phase="RECEIVE" if team==0 else "CPU_RECEIVE"
	g.armed=true
	g.input_quality=1.
	g.incoming_kind="spike"
	g.incoming_power=.3
	var before:int=g.test_contacts
	g.receive_ball()
	g.plan_attack(2,quick)
	if team==0:g.press_action("alternate" if quick else "action")
	var runner:int=g.planned_hitter
	var side:=1. if team==0 else -1.
	var start:=0.
	var takeoff:=0.
	var speed:=0.
	var minimum:=INF
	var reverse:=0.
	var p=g.players[runner]
	for frame in 900:
		if g.test_contacts>=before+3 or g.phase in ["POINT","LOOSE"]:break
		if g.phase=="ATTACK":
			g.armed=true
			g.charge=.85
			g.input_quality=1.
		g.step(1./120.)
		if g.test_contacts==before+1 and rotation==3:
			minimum=minf(minimum,p.position.z*side)
			reverse=maxf(reverse,p.position.z*side-minimum)
		if g.test_contacts==before+2 and start==0.:start=p.position.z*side
		if start>0. and takeoff==0.:
			speed=maxf(speed,-p.velocity.z*side)
			if g.attack_run.flying(runner):takeoff=g.attack_run.air_start.z*side
	if g.test_contacts==before+3:contacts+=1
	runs+=1
	var label:=str([team,rotation,quick,stats,start,takeoff,speed,g.phase])
	print("RUN ",label)
	check(g.test_contacts==before+3 and runner%6==2,"D strike "+label)
	check(reverse<.25,"opening overshoot "+str(reverse)+" "+label)
	check(takeoff>=3. and start-takeoff>.9 and speed>1.6,"D approach "+label)
	distances.append(start-takeoff)

func check_rise():
	var checks:=0
	for name in ["dive_pancake80","dive_slide77"]:
		for dt in [1./60.,1./120.]:
			for side in [-1.,1.]:
				g.reset_rally()
				g.set_phase("SET")
				var p=g.players[4]
				var start:=Vector3(0.,0.,7.)
				for i in 6:g.players[i].position=Vector3(i-3.,0.,1.5)
				p.position=start
				p.rotation.y=PI
				p.select_variant("dive",name)
				p.play("dive",1.,false)
				var c=p.clips.dive
				p.animation_time=c.contact_time
				var motion:={"action":"dive","stance":start,"origin":start,"start_time":c.contact_time,
					"elapsed":0.,"source_time":c.contact_time,"yaw":PI,"initial_yaw":PI,"duration":.01,"committed":true}
				g.dive_motions[4]=motion
				var peak:=0.
				for frame in 600:
					if not g.dive_motions.has(4):break
					var previous:Vector3=p.position
					g.advance_dive_body(4,dt,start+Vector3(side*3.,0.,0.))
					peak=maxf(peak,p.position.distance_to(previous)/dt)
					p.apply_pose(dt)
				var step:Vector3=motion.get("exit_step",Vector3.ZERO)
				check(not g.dive_motions.has(4) and p.motion_lock==0.,"finished recovery")
				check(step.x*side>.055 and peak<=7.201,"directed recovery "+str([name,dt,side,step,peak]))
				checks+=1
	print("CHECK recovery ",checks," mirrored rises")
