extends Camera3D

const Terrain := preload("res://view/terrain.gd")
var pivot := Vector2.ZERO
var aim := Vector3.ZERO
var yaw := 0.0
var pitch := 0.32
var tilt := 0.32
var distance := 11.0
var target_distance := 11.0
var settlement := 0
var subject := 0
var director := false
var cut_in := 0.0
var title_time := 0.0

func _ready() -> void:
	fov = 47
	near = 0.055
	far = 265.0
	current = true

func release() -> void:
	settlement = 0
	subject = 0
	director = false

func follow(id:int) -> void:
	settlement = 0
	subject = id
	target_distance = 5.2
	pitch = 0.32

func overview() -> void:
	release()
	pivot = Vector2(0,1.5).rotated(-yaw)
	target_distance = 69.0
	pitch = 1.24

func zoom(amount:float) -> void:
	director = false
	target_distance = clampf(target_distance * exp(amount), 2.0, 69.0)

func pan(local:Vector2) -> void:
	release()
	pivot = (pivot + local.rotated(-yaw) * distance).limit_length(20.0)

func orbit(turn:Vector2) -> void:
	director = false
	yaw -= turn.x
	pitch = clampf(pitch + turn.y,0.105,1.52)

func choose(world) -> void:
	var best := -INF
	var id := 0
	for c in world.creatures:
		if c.id == subject:
			continue
		var score := float(c.pos.distance_to(pivot)) * -0.03 + sin(c.id * 21.3 + world.tick * 0.01)
		if c.state in ["courting","calling","sharing","fleeing","hunting","settling","building"]:
			score += 2.0
		if score > best:
			best = score
			id = c.id
	if id:
		follow(id)
	cut_in = 14.0

func update_view(delta:float, world, title:bool, alpha:float) -> void:
	var lift := 1.62 if settlement else 0.48
	var smoothing := 1.0 - exp(-delta * 5.0)
	if title:
		title_time += delta
		yaw = 0.085*sin(title_time*0.081)
		pitch = 0.196 + 0.028*sin(title_time*0.12)
		target_distance = 12.0
		pivot = Vector2(-1.4+sin(title_time*0.15)*1.8,3.4)
	elif director:
		cut_in -= delta
		if cut_in <= 0 or (subject and world.find_creature(subject).is_empty()):
			choose(world)
		yaw += delta * 0.095
		pitch = 0.32 + 0.16*sin(cut_in * 0.44)
		target_distance = 5.8 + 2.2*sin(cut_in*0.32)
	if subject and not title:
		var c:Dictionary = world.find_creature(subject)
		if not c.is_empty():
			pivot = c.pos - c.vel * (1.0-alpha)*0.1
			lift = 0.72
	distance = lerpf(distance,target_distance,smoothing)
	var target := Vector3(pivot.x,Terrain.height(pivot)+lift,pivot.y)
	aim = aim.lerp(target,1.0-exp(-delta*9.0))
	tilt = lerpf(tilt,pitch,smoothing)
	var back := Vector3(sin(yaw)*cos(tilt),sin(tilt),cos(yaw)*cos(tilt))
	position = aim + back * distance
	position.y = maxf(position.y,Terrain.height(Vector2(position.x,position.z))+0.65)
	look_at(aim)
	# Keep the overhead view legible without losing aerial perspective at eye level.
	get_world_3d().environment.fog_depth_begin = 12.0 + smoothstep(20.0,69.0,distance)*46.0

func ground(point:Vector2) -> Vector2:
	# March the actual height field so distant clicks do not jump through the horizon.
	var ray := project_ray_normal(point)
	var t := 0.0
	for i in 150:
		var at := position + t*ray
		var p := Vector2(at.x,at.z)
		var gap := at.y - Terrain.height(p)
		if gap <= 0.01:
			return p if p.length() <= 21 else Vector2.INF
		t += clampf(gap*0.67,0.045,4.0)
		if t > 86:
			break
	return Vector2.INF

func screen_point(p:Vector2, lift:float) -> Vector2:
	var at := Vector3(p.x,Terrain.height(p)+lift,p.y)
	if is_position_behind(at):
		return Vector2.INF
	return unproject_position(at)

func pick(point:Vector2, creatures:Array) -> int:
	var best := INF
	var id := 0
	for c in creatures:
		var at := Vector3(c.pos.x,Terrain.height(c.pos)+0.61,c.pos.y)
		var depth := position.distance_to(at)
		var offset := screen_point(c.pos,0.61).distance_to(point)
		var radius := maxf(23, get_viewport().get_visible_rect().size.y*0.77 / maxf(0.3,depth))
		var rank := offset/radius + depth * 0.004
		if offset < radius and rank < best:
			best = rank
			id = c.id
	return id

# Aim for the upper storey so creatures on the court remain selectable.
func site_at(point:Vector2,sites:Array) -> int:
	var best := INF
	var id := 0
	for site in sites:
		var p := screen_point(site.pos,0.45+site.level*0.63)
		var d := point.distance_to(p)
		var range_m := position.distance_to(Vector3(site.pos.x,1,site.pos.y))
		var reach := get_viewport().get_visible_rect().size.y*0.73/maxf(1,range_m)
		if d<best and d<maxf(17,reach):
			id = site.id
			best = d
	return id
