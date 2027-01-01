extends RefCounted
## One release, in the setter's court frame. The first draw replaces the old
## lateral jitter. Keep subsequent gameplay RNG (errors, blocks, etc.) untouched.
const Tactics=preload("res://src/tactics.gd")

static func sample(seed_value:int, quality:float, pass_grade:float, timing:float, speed:float, grade_depth:float, underarm:bool) -> Vector3:
	var rolls:=RandomNumberGenerator.new()
	rolls.seed=seed_value
	var stress:=clampf(.42*(1.-quality)+.25*(1.-pass_grade)+.25*(1.-timing)+.18*smoothstep(1.3,5.,speed)+.16*float(underarm),0.,1.)
	# A hurried release occasionally comes off one hand. Most good sets
	# still stay inside a hand span, even on consecutive perfect passes.
	var tail:=rolls.randf()<.035+.31*stress
	var radius:=(.115+1.32*stress)* (1.43 if tail else .86)
	var x:=rolls.randf_range(-1.,1.)
	var depth:=rolls.randf_range(-1.,1.)
	var z:=depth*(radius*.86+minf(.42,grade_depth)*.65)
	var tempo:=radius*rolls.randf_range(-.105,.125)+.036*z
	return Vector3(x*radius,clampf(z,-.95,1.45),clampf(tempo,-.10,.16))

static func release(game, point:Vector3, timing:float, underarm:bool) -> Vector4:
	var seed_value:int=game.rng.randi()
	if game.hitter_action!="attack":return Vector4(point.x,point.y,point.z,0.)
	var side:=1. if game.possession==0 else -1.
	var back:=not Tactics.front(game.hitter,game.rotations[game.possession])
	var lane:int=game.destination
	var depth:float=preload("res://src/player_stats_gameplay.gd").settings().set_depth_error[game.stats_set_grade] if game.use_player_stats else 0.
	var shift:=sample(seed_value,game.set_quality,game.pass_quality,timing,game.players[game.setter].velocity.length(),depth,underarm)
	# Committed quicks keep the middle's airborne clock. Preserve the rescue
	# corridor for balls set from outside the court or from the floor.
	if lane==1:shift*=.26
	elif game.out_of_system<0:shift*=.56
	elif game.fast_set:shift*=.80
	var x:=point.x*side+shift.x
	var z:=point.z*side+shift.z
	if game.out_of_system>=0:
		if lane in [0,2]:x=signf(point.x*side)*clampf(absf(x),2.12,4.23)
		elif lane==3:x=clampf(x,-1.55,1.55)
		z=clampf(z,2.18 if back else .46,3.54 if back else 2.48)
	else:
		x=clampf(x,-4.40,4.40)
		z=clampf(z,2.22 if back else .68,8.35)
	return Vector4(side*x,point.y,side*z,shift.y if lane!=1 else 0.)
