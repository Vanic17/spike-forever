extends RefCounted
## Short, deterministic routes for the athlete who must contact the ball.
## Movement and the final collision sweep remain owned by main.gd.
const CELL := 0.25
const CLEARANCE := 1.025
const X_MIN := -7.0
const Z_MIN := 0.25
const WIDTH := 57
const DEPTH := 48
var routes: Dictionary = {}

func reset() -> void:
	routes.clear()

func samples(game, index: int) -> Array[Vector3]:
	var result: Array[Vector3] = []
	var origin: Vector3 = game.players[index].position
	var offsets: Array[Vector3] = []
	for point in game.compute_footprint_points(index):
		offsets.append(point-origin)
	for other in range(int(index/6)*6,int(index/6)*6+6):
		if other==index: continue
		for point in game.compute_footprint_points(other):
			for offset in offsets:
				var obstacle: Vector3 = point-offset
				obstacle.y=0
				result.append(obstacle)
	return result

func segment_clear(start: Vector3, goal: Vector3, obstacles: Array[Vector3], clearance: float = CLEARANCE) -> bool:
	var delta := goal-start
	delta.y=0
	for obstacle in obstacles:
		var relative := start-obstacle
		relative.y=0
		# An existing overlap must be allowed to escape, without moving farther
		# into the body. The actual swept collision guard enforces this too.
		if relative.length()<clearance:
			if relative.dot(delta)<-0.00001: return false
			continue
		if Geometry3D.get_closest_point_to_segment(obstacle,start,goal).distance_to(obstacle)<clearance: return false
	return true

func world(cell: Vector2i, side: float) -> Vector3:
	return Vector3(X_MIN+cell.x*CELL,0,side*(Z_MIN+cell.y*CELL))

func cell_for(point: Vector3, side: float) -> Vector2i:
	return Vector2i(clampi(roundi((point.x-X_MIN)/CELL),0,WIDTH-1),clampi(roundi((point.z*side-Z_MIN)/CELL),0,DEPTH-1))

func nearest_visible(grid: AStarGrid2D, point: Vector3, side: float, obstacles: Array[Vector3]) -> Vector2i:
	var centre := cell_for(point,side)
	var best := Vector2i(-1,-1)
	var distance := INF
	for dx in range(-5,6):
		for dz in range(-5,6):
			var cell := centre+Vector2i(dx,dz)
			if not grid.is_in_boundsv(cell) or grid.is_point_solid(cell): continue
			var candidate := world(cell,side)
			var gap := point.distance_squared_to(candidate)
			if gap>=distance: continue
			if segment_clear(point,candidate,obstacles): best=cell; distance=gap
	return best

func forecast_samples(game, index: int, obstacles: Array[Vector3]) -> Array[Vector3]:
	var result: Array[Vector3]=obstacles.duplicate()
	var motions=game.get("dive_motions")
	if not motions is Dictionary or motions.is_empty(): return result
	var origin: Vector3=game.players[index].position
	var offsets: Array[Vector3]=[]
	for point in game.compute_footprint_points(index): offsets.append(point-origin)
	for other in motions:
		if other==index or int(other/6)!=int(index/6): continue
		var player=game.players[other]
		var motion: Dictionary=motions[other]
		var clip=player.clips[motion.action]
		var basis:=Basis(Vector3.UP,motion.yaw)
		var root_start: Vector3=player.action_root_motion(motion.action,motion.start_time)
		var contact_delta: Vector3=basis*(player.action_root_motion(motion.action,clip.contact_time)-root_start)
		var correction: Vector3=motion.stance-motion.origin-contact_delta
		for future in [0.06,0.12,0.18]:
			var time: float=minf(clip.duration,motion.source_time+future*1.15)
			var progress: float=clampf((motion.elapsed+future)/maxf(0.001,motion.duration),0,1)
			var destination: Vector3=motion.origin+basis*(player.action_root_motion(motion.action,time)-root_start)+correction*smoothstep(0,1,progress)
			destination.z=maxf(0.25,destination.z) if other<6 else minf(-0.25,destination.z)
			var delta: Vector3=(destination-player.position).limit_length(1.0)
			delta.y=0
			for point in game.compute_footprint_points(other):
				for offset in offsets:
					var sample: Vector3=point+delta-offset
					sample.y=0
					result.append(sample)
	return result

func build(game, index: int, destination: Vector3, obstacles: Array[Vector3]) -> Dictionary:
	var start: Vector3=game.players[index].position
	var side := 1.0 if index<6 else -1.0
	var path: Array[Vector3]=[]
	# A blocked endpoint cannot be made reachable by snapping to a grid.
	# Avoid constructing the grid while the contact spot is occupied.
	for obstacle in obstacles:
		if destination.distance_to(obstacle)<CLEARANCE:
			return {"path":path,"goal":destination,"shot":game.shot_serial,"phase":game.phase,"time":game.clock_time,"distance":INF}
	var grid := AStarGrid2D.new()
	grid.region=Rect2i(0,0,WIDTH,DEPTH)
	grid.cell_size=Vector2(CELL,CELL)
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var planning_obstacles:=forecast_samples(game,index,obstacles)
	for obstacle in planning_obstacles:
		var centre := cell_for(obstacle,side)
		for dx in range(-5,6):
			for dz in range(-5,6):
				var cell := centre+Vector2i(dx,dz)
				if grid.is_in_boundsv(cell) and world(cell,side).distance_to(obstacle)<CLEARANCE+0.04:
					grid.set_point_solid(cell)
	var from := nearest_visible(grid,start,side,planning_obstacles)
	var to := nearest_visible(grid,destination,side,obstacles)
	if from.x>=0 and to.x>=0:
		var cells := grid.get_id_path(from,to)
		for cell in cells: path.append(world(cell,side))
		if not path.is_empty(): path.append(destination)
	return {"path":path,"goal":destination,"shot":game.shot_serial,"phase":game.phase,"time":game.clock_time,"distance":INF}

# The receiver owns his approach until contact. Navigate around the
# swept passing lane, not a waypoint on the same baseline as the setter.
func penetration(game, index:int, destination:Vector3, passer:int, platform:Vector3, outside:bool) -> Vector3:
	var obstacles:=samples(game,index)
	var origin:Vector3=game.players[passer].position
	var count:=clampi(ceili(origin.distance_to(platform)/.45),1,10)
	for step in range(1,count+1):
		obstacles.append(origin.lerp(platform,float(step)/count))
	if outside:
		var start:Vector3=game.players[index].position
		var side:=1. if index<6 else -1.
		# Round OH1 on the same side as the first step, then cut inside as
		# soon as the diagonal clears the receiver's actual passing lane.
		if start.x*side>3.1 and start.z*side>4.65 and not segment_clear(start,start.move_toward(destination,3.),obstacles):
			# When the neighboring pin is opening wide, cut behind his
			# back as soon as the inside step is clear of the actual passer.
			if start.distance_to(origin)>2.65 and start.z*side>5.5:
				var inside:=Vector3(2.1*side,0.,start.z)
				if segment_clear(start,inside,obstacles):return inside
			var corner:=Vector3(4.14,0.,4.18)*side
			if segment_clear(start,corner,obstacles):return corner
	return follow_route(game,index,destination,obstacles,true)

# Advance only along a checked free segment while the endpoint is occupied.
# Never count this partial path as proof that a set can be reached.
func free_step(origin:Vector3, goal:Vector3, obstacles:Array[Vector3]) -> Vector3:
	var ray:=goal-origin
	var remaining:=ray.length()
	if remaining<.15:return origin
	var best:=origin
	var best_gain:=.01
	for angle in [0.,.50,-.50,.97,-.97,1.31,-1.31]:
		var direction:=ray.normalized().rotated(Vector3.UP,angle)
		for length in [1.35,.76,.35,.15]:
			var candidate:Vector3=origin+direction*minf(remaining,length)
			if candidate.z*signf(origin.z)<.25 or absf(candidate.x)>6.95 or absf(candidate.z)>11.5:continue
			var gain:=remaining-candidate.distance_to(goal)
			if gain<=best_gain:continue
			if segment_clear(origin,candidate,obstacles):
				best=candidate
				best_gain=gain
				break
	return best

func route(game, index: int, destination: Vector3) -> Vector3:
	return follow_route(game,index,destination,samples(game,index),game.phase in ["SET","CPU_SET"] and index==game.setter)

# Take the side opposite a teammate's agreed exit. A shortest path around
# his current body can chase him sideways for the entire second touch.
func split_lane(game, index:int, start:Vector3, goal:Vector3, obstacles:Array[Vector3]) -> Vector3:
	var forward:=start.direction_to(goal)
	var perpendicular:=Vector3(forward.z,0,-forward.x)
	var distance:=INF
	var next_step:=start
	for other in game.court_shape.setter_yields:
		if other==index or game.dive_motions.has(other):continue
		var point:Vector3=game.players[other].position
		var relative:=point-start
		var gap:=relative.length()
		if gap>=distance or gap>2.65 or relative.dot(forward)<.15:continue
		if point.distance_to(Geometry3D.get_closest_point_to_segment(point,start,goal))>=CLEARANCE:continue
		var exit_point:Vector3=game.court_shape.setter_yields[other]
		var lateral:=perpendicular.dot(exit_point-point)
		if absf(lateral)<.35:continue
		var radial:=relative.normalized()
		var tangential:=Vector3(radial.z,0,-radial.x)
		var sine:=minf(1.,(CLEARANCE+.035)/maxf(gap,.001))
		var direction:=radial*sqrt(maxf(0.,1.-sine*sine))-tangential*signf(lateral)*sine
		if direction.dot(forward)<.10:continue
		var corner:=start+direction*minf(1.25,gap)
		if absf(corner.x)>6.95 or corner.z*signf(start.z)<.25 or absf(corner.z)>11.5:continue
		if not segment_clear(start,corner,obstacles):continue
		next_step=corner
		distance=gap
	return next_step

func follow_route(game,index:int,destination:Vector3,obstacles:Array[Vector3],allow_progress:bool) -> Vector3:
	var start: Vector3=game.players[index].position
	if segment_clear(start,destination,obstacles):
		routes.erase(index)
		return destination
	if allow_progress and game.phase in ["SET","CPU_SET"]:
		var split:=split_lane(game,index,start,destination,obstacles)
		if split!=start:
			routes.erase(index)
			return split
	var stale := not routes.has(index)
	if not stale:
		var cached: Dictionary=routes[index]
		stale=cached.shot!=game.shot_serial or cached.phase!=game.phase or cached.goal.distance_to(destination)>0.12 or game.clock_time-cached.time>=0.12
	if stale: routes[index]=build(game,index,destination,obstacles)
	var entry: Dictionary=routes[index]
	var path: Array[Vector3]=entry.path
	if path.is_empty():return free_step(start,destination,obstacles) if allow_progress else start
	# Every shortcut is checked against every live footprint, including the
	# final leg past a fallen player. No corner permits cutting through a body.
	var next := -1
	for point_index in range(path.size()-1,-1,-1):
		if segment_clear(start,path[point_index],obstacles): next=point_index; break
	if next<0:
		# A recovering player can move across every remaining cached corner.
		# Repair promptly, with a strict budget rather than waiting 0.12s or
		# rebuilding the grid at the physics frequency.
		if game.clock_time-entry.time<0.03: return start
		routes[index]=build(game,index,destination,obstacles)
		entry=routes[index]
		path=entry.path
		for point_index in range(path.size()-1,-1,-1):
			if segment_clear(start,path[point_index],obstacles): next=point_index; break
		if next<0:return free_step(start,destination,obstacles) if allow_progress else start
	if next>0: path=path.slice(next); entry.path=path
	return path[0]

func length_for(game, index: int, destination: Vector3) -> float:
	var start: Vector3=game.players[index].position
	var obstacles := samples(game,index)
	if segment_clear(start,destination,obstacles): return start.distance_to(destination)
	var entry := build(game,index,destination,obstacles)
	var path: Array[Vector3]=entry.path
	if path.is_empty(): return INF
	var length := 0.0
	var cursor := start
	var next := 0
	while next<path.size():
		var visible := next
		for j in range(path.size()-1,next-1,-1):
			if segment_clear(cursor,path[j],obstacles): visible=j; break
		if not segment_clear(cursor,path[visible],obstacles): return INF
		length+=cursor.distance_to(path[visible])
		cursor=path[visible]
		next=visible+1
	return length
