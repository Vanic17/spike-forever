extends RefCounted
## A coordinated floor plan, separate from rotational identities and the wall.
const Tactics=preload("res://src/tactics.gd")
var cue:=""
var targets: Dictionary={}
var assignments: Dictionary={}
var defending_team:=-1
var attack_id:=-1
var support_key: Array=[]
var support: Dictionary={}

func reset() -> void:
	cue=""; targets.clear(); assignments.clear()
	defending_team=-1; attack_id=-1

func read_wall(game, hit:Vector3, blockers:Array) -> Dictionary:
	if blockers.is_empty() or game.flight_left>.42:
		return targets
	var spans:Array[Vector2]=[]
	for index in blockers:
		var actor=game.players[index]
		if actor.clip_name!="block":continue
		var left:Vector3=actor.current_hand(true)
		var right:Vector3=actor.current_hand(false)
		if minf(left.y,right.y)<1.95:continue
		spans.append(Vector2(minf(left.x,right.x)-.09,maxf(left.x,right.x)+.09))
	if spans.is_empty():return targets
	spans.sort()
	var gap:=0.
	var center:=0.
	var end_x:=spans[0].y
	for span in spans:
		if span.x-end_x>gap:
			gap=span.x-end_x
			center=(span.x+end_x)*.5
		end_x=maxf(end_x,span.y)
	var adjusted:=targets.duplicate()
	var read:=1.-smoothstep(.04,.42,game.flight_left)
	for index in assignments:
		var lane:String=assignments[index]
		var point:Vector3=targets[index]
		if lane=="seam" and gap>.18:
			point.x+=clampf(center-point.x,-.52,.52)*read
		elif lane=="line" and absf(hit.x)>1.2:
			# Project the diagonal onto the plane of the net.
			var diagonal:=lerpf(hit.x,-signf(hit.x)*3.15,absf(hit.z)/(absf(hit.z)+6.2))
			for span in spans:
				if diagonal>=span.x and diagonal<=span.y:
					point.x+=clampf(signf(hit.x)*3.85-point.x,-.38,.38)*read
					point.z-=signf(point.z)*.26*read
					break
		adjusted[index]=point
	return adjusted

func plan(game, team: int, hit: Vector3, blockers: Array) -> Dictionary:
	var key:=str([game.rally_serial,game.attack_serial,team,game.rotations[team],blockers])
	if cue==key: return read_wall(game,hit,blockers)
	reset(); cue=key
	defending_team=team; attack_id=game.attack_serial
	var side:=1.0 if team==0 else -1.0
	var hit_x:=hit.x*side
	var wing:=signf(hit_x) if absf(hit_x)>1.2 else 0.0
	if game.destination in [1,3]: wing=0.0
	var back: Array[int]=[]
	var short_x: Array[float]=[]
	for i in range(team*6,team*6+6):
		if i in blockers: continue
		if not Tactics.front(i,game.rotations[team]): back.append(i)
		else:
			# A free front-row player covers short balls rather than duplicating
			# the libero's deep diagonal lane. Join commands override this plan.
			var front_wing: float=game.defensive_lanes.wing(game,i,team)
			var x:=front_wing*2.6
			var current_x: float=game.players[i].position.x*side
			# In a rotation still crossing its specialist lanes, retreat on the
			# reachable side rather than traverse the whole court after the set.
			if absf(x-current_x)>3.0: x=clampf(current_x,-2.6,2.6)
			var best_short:=INF
			var chosen_x:=x
			for candidate in [-2.6,0.0,2.6]:
				if short_x.any(func(occupied): return absf(candidate-occupied)<1.5): continue
				var cost: float=absf(candidate-x)
				if cost<best_short: best_short=cost; chosen_x=candidate
			x=chosen_x
			short_x.append(x)
			targets[i]=Tactics.world(team,x,3.05)
			assignments[i]="short"
	if back.size()!=3: return targets
	var diagonal_x: float=-wing*3.15 if wing!=0 else -2.9
	var line_x: float=wing*3.15 if wing!=0 else 2.9
	var anchors: Array[Vector3]=[
		Tactics.world(team,diagonal_x,6.2 if wing!=0 else 5.7),
		Tactics.world(team,-wing*0.55,5.0 if blockers.size()>=2 else 5.7),
		Tactics.world(team,line_x,6.8 if wing!=0 else 5.7)]
	# Bias the seam defender toward the open side of the actual wall.
	if wing!=0. and not blockers.is_empty():
		var wall_x:=0.
		for blocker in blockers:
			wall_x+=game.players[blocker].position.x*side
		wall_x/=blockers.size()
		var open_side:=clampf((hit_x-wall_x)*wing-.48,-.65,.65)*wing
		anchors[1].x+=side*open_side
		anchors[0].z+=side*open_side*wing*.48
		anchors[2].z-=side*open_side*wing*.55
	var best:=INF
	var order: Array=[]
	for permutation in [[0,1,2],[0,2,1],[1,0,2],[1,2,0],[2,0,1],[2,1,0]]:
		var cost:=0.0
		for lane in 3:
			var i: int=back[permutation[lane]]
			cost+=game.players[i].position.distance_squared_to(anchors[lane])
			if Tactics.libero(i,game.rotations[team],team==game.server): cost+=0.0 if lane==0 else 22.0
		if cost<best: best=cost; order=permutation
	for lane in 3:
		var i: int=back[order[lane]]
		targets[i]=anchors[lane]; assignments[i]=["diagonal","seam","line"][lane]
	return targets

# Choose responsibilities once per flight so crossing paths cannot swap them.
func coordinate(game, nominal:Array[Vector3], actor:int, blockers:Array) -> void:
	var team:int=game.possession
	var key:=[game.rally_serial,game.shot_serial,game.phase,actor,team]
	if support_key!=key:
		support_key=key
		support.clear()
		var available:Array[int]=[]
		for i in range(team*6,team*6+6):
			if i==actor or i in blockers or game.attack_run.landing(i,game.clock_time):
				continue
			if game.player_recovery_seconds(i)<=.22:
				available.append(i)
		if game.phase in ["ATTACK","CPU_ATTACK"]:
			return
		elif game.phase in ["RECEIVE","CPU_RECEIVE"]:
			var setter:=Tactics.designated_setter(game,team)
			var second:=Tactics.setter_position(team)
			if setter==actor:
				var backup:=closest(game,available,second)
				for i in available:
					if Tactics.libero(i,game.rotations[team],team==game.server) and game.players[i].position.distance_to(second)<5.:
						backup=i
				if backup>=0:
					support[backup]=second
					available.erase(backup)
			# Preserve passer clearance on serve only. No pursuit during the attack.
			if game.incoming_kind=="serve":
				available.erase(setter)
				available.erase(game.rebound_support)
				var other:=closest(game,available,nominal[actor])
				if other>=0:
					var offset:Vector3=game.players[other].position-nominal[actor]
					var first:float=game.players[actor].position.distance_to(nominal[actor])
					if offset.length()<minf(3.5,first+.95):
						var lane:=1. if offset.x>=0 else -1.
						var hit:Vector3=game.flight_target
						var side:=1. if team==0 else -1.
						support[other]=Vector3(clampf(hit.x+lane*1.55,-4.,4.),0.,side*clampf(absf(hit.z)+1.1,2.,8.4))
		elif game.phase in ["SET","CPU_SET"] and (game.out_of_system<1 or actor!=Tactics.designated_setter(game,team)):
			for i in available:
				var wing:=Tactics.wing_for(game,i)
				if wing!=0. and Tactics.front(i,game.rotations[team]) and i!=game.middle_decoy.index:
					support[i]=Tactics.world(team,wing*4.05,3.35)
	for i in support:
		if i in blockers or game.attack_run.landing(i,game.clock_time): continue
		var goal:Vector3=support[i]
		if goal.distance_to(nominal[actor])>1.2:
			nominal[i]=goal

func closest(game, candidates:Array[int], spot:Vector3) -> int:
	var best:=-1
	var distance:=INF
	for i in candidates:
		var cost:float=game.players[i].position.distance_to(spot)+game.player_recovery_seconds(i)*4.
		if cost<distance:
			distance=cost
			best=i
	return best
