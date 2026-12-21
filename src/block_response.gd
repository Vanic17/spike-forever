extends RefCounted
static func brush(incoming:Vector3, defender:int, edge:float, response:Dictionary) -> Dictionary:
	var speed:=incoming.length()
	var side:=1.0 if defender==0 else -1.0
	var lateral:=smoothstep(.38,.93,absf(edge))
	var lift:=clampf(speed*.14,1.3,4.1)
	var drift:=incoming.x*.23+signf(edge)*lateral*4.4
	var depth:=clampf(speed*.21,1.4,6.0)
	response.detail="outside_brush" if lateral>.5 else "finger_cushion"
	response.velocity=Vector3(drift,lift*(1.-.55*lateral),side*depth*(1.-.6*lateral)).limit_length(speed*.68)
	return response

## Response depends on the actual contact position and the block's seal.
static func solve(incoming: Vector3, defender: int, strength: float, quality: float, edge: float, variation: Vector3=Vector3.ZERO,soft: bool=false) -> Dictionary:
	var outward: float=-1.0 if defender==0 else 1.0
	var seal:=clampf(strength*(0.55+quality*0.45),0,1)
	if soft:
		# Same ball mass, less incoming energy: hands must not manufacture
		# the minimum rebound speed used for a powerful spike.
		var edge_amount:=smoothstep(.55,1.15,absf(edge))
		var velocity:=Vector3(incoming.x*.30+signf(edge)*edge_amount*1.3+variation.x*.25,lerpf(1.6,-3.4,seal)*(1-edge_amount*.65),outward*lerpf(.55,1.8,seal))
		if edge_amount>.6:velocity.z=incoming.z*.45;velocity.y+=.65
		velocity=velocity.limit_length(maxf(1.2,incoming.length()*.78))
		return {"kind":"stuff_block" if seal>.80 and edge_amount<.25 else "block_touch","detail":"soft_press" if seal>.80 else "soft_cushion","velocity":velocity,"seal":seal}
	# Hitting an outside fingertip is not a sealed wall, even with a good
	# jump: retain the tool/deflection instead of turning it into a stuff.
	seal*=1.0-.28*smoothstep(.45,1.10,absf(edge))
	var outside := absf(edge)
	var steers_out := outside > 1.10 or variation.z > -.32
	if outside > .91 and seal < .88 and steers_out:
		var lift:=lerpf(1.4,7.5,clampf(variation.y,0,1))
		return {"kind":"block_tool","velocity":Vector3(incoming.x*0.55+signf(edge)*lerpf(3.0,8.5,clampf(absf(edge),0,1))+variation.x*1.4,incoming.y*0.25+lift,incoming.z*lerpf(.42,.78,absf(variation.z))),"seal":seal}
	if seal>=0.74:
		# Pressed hands remove forward momentum and drive the ball down
		# close to the net. A flatter, deep rebound was an easy CPU dig.
		return {"kind":"stuff_block","velocity":Vector3(incoming.x*.16+variation.x*1.1,-maxf(8.5,absf(incoming.z)*lerpf(.54,.74,seal)),outward*clampf(absf(incoming.z)*.16+variation.z*1.2,2.8,6.5)),"seal":seal}
	# Resolve partial contacts in the plane of the hands. Keep the existing
	# touch event for scoring, recovery planning and replay.
	var speed:=incoming.length()
	var shear:=incoming.x/maxf(speed,.01)
	var angle:=edge+.48*shear
	var rebound:=Vector3.ZERO
	var outcome:=""
	if absf(angle)>.64 and outside<=.91:
		outcome="side_glance"
		rebound=Vector3(signf(angle)*(3.1+2.3*absf(angle)),1.6+variation.y,-outward*(2.5+seal))
	elif seal<.43 and incoming.y<-.18*speed and variation.y<.12:
		outcome="short_drop"
		rebound=Vector3(incoming.x*.18,clampf(incoming.y*.21,-2.8,-.4),-outward*1.65)
	elif seal>.48 and absf(angle)<.38 and variation.z>.22:
		outcome="deep_cover"
		rebound=Vector3(incoming.x*.32+edge,2.1+.65*variation.y,outward*clampf(speed*.29,4.2,7.8))
	elif seal<.48 and variation.y>.52:
		outcome="finger_lift"
		rebound=Vector3(incoming.x*.26+edge*1.6,3.8+variation.y,-outward*clampf(speed*.22,3.,6.))
	if not outcome.is_empty():
		return {"kind":"block_touch","detail":outcome,"velocity":rebound.limit_length(speed*.78),"seal":seal}
	if absf(edge)>.72 or seal<.53 and variation.z<-.15:
		# Marginal contacts just inside the outside fingertip can cushion the
		# attack into the blocking team's court instead of always flying out.
		# Preserve genuine edge tools and let the normal physics decide the point.
		return {"kind":"block_touch","detail":"cushion_cover","velocity":Vector3(incoming.x*.16+variation.x*.55,maxf(1.8,incoming.y*.12+lerpf(2.6,4.8,(variation.y+1)*.5)),-outward*clampf(absf(incoming.z)*.16+variation.z*.6,2.4,5.5)),"seal":seal}
	var normal:=Vector3(clampf(edge,-1,1)*0.24,0.10,outward).normalized()
	var velocity:=incoming
	var closing:=velocity.dot(normal)
	if closing<0: velocity-=normal*closing*lerpf(0.75,1.50,seal)
	velocity*=0.66
	velocity.y+=lerpf(2.4,0.5,seal)
	velocity.x+=variation.x*2.2
	var detail:="cushion"
	if variation.y>.32:
		velocity.y=maxf(velocity.y,lerpf(3.4,6.6,variation.y))
		velocity.z=outward*clampf(absf(velocity.z),2.5,5.3)
		velocity.x=clampf(velocity.x,-1.85,1.85)
		detail="high_recycle"
	elif variation.y<-.45:
		velocity.y=minf(velocity.y,-lerpf(1.5,4.0,absf(variation.y))); detail="low_dribble"
	elif variation.z>.45:
		velocity.z+=outward*2.5; detail="turn_back"
	elif variation.z<-.45:
		velocity.z=incoming.z*.30; detail="through_fingers"
	return {"kind":"block_touch","detail":detail,"velocity":velocity,"seal":seal}
