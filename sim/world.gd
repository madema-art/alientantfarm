extends RefCounted
## Fixed-step living world. Positions are metres on the x/z plane.
## Only this object advances biological time or draws from its RNG.

const LIMIT := 400
const RADIUS := 20.0
const DT := 0.1
const MATURITY := 24.0
const CELL := 5.0
const ARCHIVE_LIMIT := 4096
const HUE := 0
const SIZE := 1
const AGILITY := 2
const SOCIAL := 3
const DIET := 4
const THERMAL := 5
const ONSET := ["A", "Bel", "Cal", "Da", "Eh", "Fin", "Gi", "Hel", "Io", "Ji", "Ki", "Lum", "Me",
	"Nao", "Oh", "Pid", "Qu", "Ri", "Se", "Tel", "Ul", "Vi", "Wen", "Xo", "Ya", "Ze"]
const STEM := ["li", "ro", "ni", "na", "a", "lo", "si", "ru", "mo", "ti", "ve", "za", "ai", "yu", "la", "fo"]
const CODA := ["i", "s", "th", "h", "n", "ll", "a", "r", "o", "el", "u", "m", "x", "en", "d", "ei"]

var towns := preload("res://sim/civilization.gd").new()
var speech := preload("res://sim/speech.gd").new()
var sites := []
var founded := 0
var calls := 0
var understood := 0
var phrases := []
var tick := 0
var seed_id := 0
var births := 0
var deaths := 0
var climate := 0.5
var creatures := []
var plants := []
var events := []
var archive := {}
var samples := []
var _last_id := 0
var _record := 0
var _rng := RandomNumberGenerator.new()
var _alive := {}
var _gardens := {}
var _herds := {}


func setup(world_seed: int) -> void:
	sites = []
	founded = 0
	phrases = []
	calls = 0
	understood = 0
	seed_id = world_seed
	_rng.seed = world_seed
	tick = 0
	births = 0
	deaths = 0
	_last_id = 0
	_record = 0
	climate = 0.5
	creatures = []
	plants = []
	events = []
	archive = {}
	samples = []
	_alive.clear()
	_gardens.clear()
	_herds.clear()
	# Best-candidate sampling keeps a natural scatter without clumping stems.
	for i in 216:
		var best := Vector2.ZERO
		var space := -1.0
		for candidate in 6:
			var pos := _scatter(19.7)
			var nearest := 1600.0
			for p in plants:
				nearest = minf(nearest, pos.distance_squared_to(p.pos))
			if nearest > space:
				best = pos
				space = nearest
		var nectar := 0.5 + 0.35 * sin(best.y * 0.43) + _rng.randf_range(-0.15, 0.15)
		var p := {"index": i, "pos": best, "food": _rng.randf_range(0.1, 0.72), "nectar": nectar,
			"warmth": _temperature(best), "boost": 0.0, "pollen": 0.0}
		plants.append(p)
		_bin(_gardens, p)
	for i in 72:
		_founder(_scatter(19.0))
	_log("The first voices stir", 1)
	_sample()


func _scatter(radius: float) -> Vector2:
	return Vector2.from_angle(TAU * _rng.randf()) * (radius * sqrt(_rng.randf()))


func _temperature(pos: Vector2) -> float:
	return clampf(climate + pos.x * 0.022 + sin(pos.y * 0.35) * 0.09, 0.0, 1.0)


func _founder(pos: Vector2) -> void:
	var diet := _rng.randf()
	var genes := [fposmod(diet * 0.64 + _rng.randf_range(-0.12, 0.12), 1.0),
		_rng.randf(), _rng.randf(), _rng.randf(), diet,
		clampf(_temperature(pos) + _rng.randf_range(-0.3, 0.3), 0.0, 1.0),_rng.randf(),_rng.randf()]
	var c := _spawn(pos, genes, [], 0)
	c.age = _rng.randf_range(6, 82)
	c.energy = _rng.randf_range(0.36, 0.85)
	c.ready = tick + _rng.randi_range(20, 350)


func _spawn(pos: Vector2, genes: Array, parents: Array, generation: int) -> Dictionary:
	_last_id += 1
	var serial := (_last_id * 2257 + absi(seed_id % 6656)) % 6656
	var label: String = ONSET[serial % 26] + STEM[floori(serial / 26.0) % 16] + CODA[floori(serial / 416.0) % 16]
	var c := {"id": _last_id, "name": label, "pos": pos.limit_length(RADIUS),
		"vel": Vector2.ZERO, "aim": Vector2.ZERO, "home": pos, "energy": 0.43,
		"age": 0.0, "generation": generation, "parents": parents, "children": 0,
		"genes": genes, "state": "exploring", "bond": 0, "ready": tick,
		"memory": -1, "taste": genes[DIET], "call": 0, "mutant": false,
		"fear": 0, "lifespan": _rng.randf_range(151, 218) + genes[SIZE] * 42.0}
	var family := []
	for id in parents: family.append(_alive[id])
	towns.initiate(c,family,self)
	creatures.append(c)
	_alive[c.id] = c
	archive[c.id] = {"name": label, "parents": parents, "generation": generation,
		"genes": genes, "born": tick, "died": -1}
	# Even the longest lifetimes are shorter than this rolling window in normal play.
	var old := _last_id - ARCHIVE_LIMIT
	if old > 0 and not _alive.has(old):
		archive.erase(old)
	return c


func _bin(grid: Dictionary, item: Dictionary) -> void:
	var key := Vector2i((item.pos / CELL).floor())
	if not grid.has(key):
		grid[key] = []
	grid[key].append(item)


func _near(grid: Dictionary, pos: Vector2) -> Array:
	var key := Vector2i((pos / CELL).floor())
	var nearby := []
	for i in range(-1, 2):
		for j in range(-1, 2):
			var zone := key + Vector2i(i, j)
			if grid.has(zone):
				nearby.append_array(grid[zone])
	return nearby


func find_creature(id: int) -> Dictionary:
	return _alive.get(id, {})


func _log(message: String, id: int) -> void:
	events.append({"tick": tick, "text": message, "id": id})
	if events.size() > 160:
		events.pop_front()


func _say(c:Dictionary, topic:int, target:Vector2) -> void:
	if tick-c.spoke < 55+(c.id%44) and not (topic==3 and c.meaning!=3): return
	var heard:int = speech.speak(c,topic,target,_near(_herds,c.pos),tick,_rng)
	if c.spoke!=tick: return
	calls += 1
	understood += heard
	phrases.append({"word":c.said,"speaker":c.name,"id":c.id,"heard":heard,"topic":topic,"tick":tick})
	if phrases.size()>72: phrases.pop_front()
	if heard and understood==heard: _log("A word finds an answer",c.id)


func _sample() -> void:
	var means := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var generation := 0
	for c in creatures:
		generation = maxi(generation, c.generation)
		for g in means.size():
			means[g] += c.genes[g]
	if not creatures.is_empty():
		for g in means.size():
			means[g] /= creatures.size()
	samples.append({"tick": tick, "population": creatures.size(), "genes": means, "generation": generation})
	if samples.size() > 360:
		samples.pop_front()


# Update seasonal phase and resource stocks once per simulated second.
func _season() -> void:
	var phase := tick * TAU / 1800.0
	climate = 0.5 + 0.21 * sin(phase) + 0.08 * sin(phase * 0.29)
	for p in plants:
		p.warmth = clampf(_temperature(p.pos) + minf(p.boost, 0.0), 0, 1)
		var match_score := 1.0 - absf(p.warmth - p.nectar)
		var growth: float = 0.003 + 0.0085 * match_score + p.boost * 0.04 + p.pollen * 0.006
		p.food = clampf(p.food + growth, 0, 1)
		p.boost = move_toward(p.boost, 0.0, 0.025)
		p.pollen = maxf(0.0, p.pollen - 0.1)


func step() -> void:
	tick += 1
	if tick % 10 == 0:
		_season()
		towns.season(self)
	_herds.clear()
	for c in creatures:
		_bin(_herds, c)
	# Capture original size. Newborns can only act from the next tick.
	for i in creatures.size():
		var c: Dictionary = creatures[i]
		if c.energy <= 0:
			continue
		if (c.id + tick) % 5 == 0:
			_decide(c)
		var vel: Vector2 = c.vel.lerp(c.aim, 0.37)
		c.vel = vel
		c.pos = (c.pos + vel * DT).limit_length(RADIUS)
		c.age += DT
		var genes: Array = c.genes
		var exposure := absf(_temperature(c.pos) - genes[THERMAL])
		var drain: float = 0.0053 + 0.002 * genes[SIZE] + 0.001 * genes[AGILITY] + 0.009 * exposure * exposure
		# Specialisation costs energy even between tasks. Shelter buffers the climate.
		drain += 0.0006*(genes[6]+genes[7])
		if c.sheltered: drain -= 0.006*exposure*exposure + 0.0007
		c.energy -= DT * (drain + 0.0015 * vel.length_squared())
	for i in range(creatures.size()-1, -1, -1):
		var c: Dictionary = creatures[i]
		if c.energy <= 0 or c.age > c.lifespan:
			creatures.remove_at(i)
			deaths += 1
			_alive.erase(c.id)
			archive[c.id].died = tick
			if c.id <= _last_id - ARCHIVE_LIMIT:
				archive.erase(c.id)
			if creatures.is_empty():
				_log("Silence. The last voice fades", c.id)
			elif c.children >= 4 or deaths % 12 == 0:
				_log("%s fades, leaving %d offspring" % [c.name, c.children], c.id)
	if tick % 100 == 0:
		_sample()


# Inherit one copy per locus. Pigment is circular while other loci have endpoints.
func _pair(a: Dictionary, b: Dictionary) -> void:
	if creatures.size() >= LIMIT:
		return
	var genes := []
	var scale := 0.23 if a.mutant or b.mutant else 0.043
	for i in a.genes.size():
		var value: float = a.genes[i] if _rng.randf() < 0.5 else b.genes[i]
		value += _rng.randfn(0.0, scale)
		genes.append(fposmod(value, 1.0) if i == HUE else clampf(value, 0.0, 1.0))
	var gen := maxi(a.generation, b.generation) + 1
	var child := _spawn((a.pos+b.pos)*0.5 + _scatter(0.6), genes, [a.id, b.id], gen)
	child.bond = a.id
	child.memory = a.memory
	child.taste = lerpf(child.taste, a.taste, 0.25)
	births += 1
	for parent in [a, b]:
		parent.energy -= 0.32
		parent.children += 1
		parent.ready = tick + _rng.randi_range(290, 480)
		parent.mutant = false
	a.bond = b.id
	b.bond = a.id
	if gen > _record:
		_record = gen
		_log("%s opens generation %d" % [child.name, gen], child.id)
	elif births % 7 == 0 or scale > 0.2:
		_log("%s and %s welcome %s" % [a.name, b.name, child.name], child.id)


func _receptive(c: Dictionary) -> bool:
	return c.ready <= tick and c.age >= MATURITY and c.energy > 0.72


func _move(c: Dictionary, state: String, delta: Vector2, speed: float, avoid: Vector2) -> void:
	c.state = state
	var heading := delta.limit_length(1.0) + avoid
	if c.pos.length_squared() > 361 and heading.dot(c.pos) > 0:
		heading = heading.slide(c.pos.normalized()) - c.pos * 0.02
	c.aim = heading.limit_length(1.0) * speed


# Priority order resolves conflicts between flight, hunger, affiliation and reproduction.
func _decide(c: Dictionary) -> void:
	var genes: Array = c.genes
	var pos: Vector2 = c.pos
	var speed: float = 0.95 + genes[AGILITY] * 0.93 - genes[SIZE] * 0.15
	var avoid := Vector2.ZERO
	var danger := {}
	var prey := {}
	var mate := {}
	var friend := find_creature(c.bond)
	var seeking := _receptive(c)
	var best := -INF
	var closest := 12.25
	var risk := 3.61
	if friend.is_empty():
		c.bond = 0
	for n in _near(_herds, pos):
		if n.id == c.id or n.energy <= 0:
			continue
		var delta: Vector2 = n.pos - pos
		var d := delta.length_squared()
		if d > CELL * CELL:
			continue
		if d < 0.9:
			avoid -= delta.normalized() * (1.0 - d)
		if n.call > tick and c.bond == 0 and genes[SOCIAL] > 0.25:
			c.bond = n.id
			friend = n
		var related: bool = n.id in c.parents or c.id in n.parents
		var can_raid: bool = n.id != c.bond and not related
		if (can_raid and n.genes[DIET] > 0.72 and n.energy < 0.56 and n.fear <= tick
				and genes[DIET] <= 0.72 and d < risk):
			risk = d
			danger = n
		if can_raid and genes[DIET] > 0.72 and n.genes[DIET] <= 0.72 and d < closest:
			prey = n
			closest = d
		if seeking and not related and _receptive(n):
			var hue := absf(n.genes[HUE] - genes[HUE])
			var score := -0.06 * d - minf(hue, 1-hue) + (0.6 if n.id == c.bond else 0.0)
			if score > best:
				best = score
				mate = n
	if not danger.is_empty() and (c.energy > 0.16 or c.fear > tick):
		_move(c, "fleeing", pos-danger.pos, speed*1.4, avoid)
		_say(c,1,danger.pos)
	elif c.energy < 0.56 and not prey.is_empty() and tick >= c.fear:
		if closest < 1.0:
			var bite := minf(prey.energy, 0.055 + 0.11 * genes[SIZE])
			prey.energy -= bite
			c.energy += bite * 0.73
			prey.fear = tick+40
			c.fear = tick+150
		_move(c, "hunting", prey.pos-pos, speed*1.55, avoid)
	elif (not friend.is_empty() and friend.energy < 0.33 and c.energy > 0.56
			and genes[SOCIAL] > 0.32 and pos.distance_squared_to(friend.pos) < 16.0):
		if pos.distance_squared_to(friend.pos) < 1.5:
			c.energy -= 0.2
			friend.energy += 0.18
			friend.memory = c.memory
			_log("%s shares a meal with %s" % [c.name, friend.name], c.id)
		_move(c, "sharing", friend.pos-pos, speed, avoid)
	elif c.expedition and c.energy>0.38 and towns.journey(self,c,speed,avoid):
		return
	elif not mate.is_empty():
		if pos.distance_squared_to(mate.pos) < 1.5:
			_pair(c, mate)
		_move(c, "courting", mate.pos-pos, speed, avoid)
	elif c.call > tick:
		_move(c, "calling", Vector2.ZERO, 0.75, avoid)
	elif towns.work(self,c,speed,avoid):
		return
	elif c.energy < 0.78 and _forage(c, speed, avoid):
		return
	elif (not friend.is_empty() and (c.age < MATURITY or genes[SOCIAL] > 0.32)
			and pos.distance_squared_to(friend.pos) > 3.0):
		_move(c, "following", friend.pos-pos, speed, avoid)
	elif c.energy > 0.82 and not seeking:
		_move(c, "resting", Vector2.ZERO, 0.5, avoid)
	else:
		if pos.distance_squared_to(c.home) < 1.0 or c.state != "exploring":
			c.home = (pos + _scatter(8)).limit_length(18.0)
		_move(c, "exploring", c.home-pos, speed, avoid)


func _forage(c: Dictionary, speed: float, avoid: Vector2) -> bool:
	var pos: Vector2 = c.pos
	var garden := {}
	var best := -INF
	if c.memory >= 0:
		var remembered: Dictionary = plants[c.memory]
		if remembered.food > 0.24 and pos.distance_squared_to(remembered.pos) < 64:
			garden = remembered
			best = 0.06
	for p in _near(_gardens, pos):
		var d := pos.distance_squared_to(p.pos)
		if d > 25.0 or p.food < 0.05:
			continue
		var score: float = (p.food * (1.0 - 0.54 * absf(p.nectar - c.taste))
			- 0.011 * d - 0.12 * absf(p.warmth - c.genes[THERMAL]))
		if score > best:
			best = score
			garden = p
	if garden.is_empty():
		return false
	if pos.distance_squared_to(garden.pos) > 0.77:
		_move(c, "grazing", garden.pos-pos, speed, avoid)
		return true
	var diet: float = c.genes[DIET]
	var bite := minf(garden.food, 0.18 + c.genes[SIZE] * 0.13)
	var gain := bite * (1.0 - 0.65 * absf(diet - garden.nectar))
	if diet > 0.72:
		gain *= 0.47
	if diet > 0.4 and diet <= 0.72 and c.memory >= 0 and plants[c.memory].pos != garden.pos:
		garden.pollen = 1.0
	c.energy = minf(c.energy+gain, 1.0)
	garden.food -= bite
	c.memory = garden.index
	c.taste = lerpf(c.taste, garden.nectar, 0.12)
	_move(c, "feeding", Vector2.ZERO, 0.7, avoid)
	towns.harvest(c,bite)
	if garden.food>0.08 or (bite>0.10 and c.genes[SOCIAL]>0.52): _say(c,0,garden.pos)
	return true


func intervene(kind: int, pos: Vector2) -> void:
	pos = pos.limit_length(RADIUS)
	var focus := 0
	match kind:
		0, 1:
			for p in plants:
				if pos.distance_squared_to(p.pos) <= 16.0:
					p.boost = 1.0 if kind == 0 else -1.0
					p.food = 1.0 if kind == 0 else 0.0
		2, 3:
			for c in creatures:
				if pos.distance_squared_to(c.pos) <= 16.0:
					if kind == 2:
						if not focus:
							focus = c.id
							c.call = tick + 60
						else:
							c.bond = focus
					else:
						c.mutant = true
		4:
			for i in mini(6, LIMIT-creatures.size()):
				_founder((pos + _scatter(3.0)).limit_length(19.5))
				focus = _last_id
		_:
			return
	_log(["A bloom unfurls", "Shadow falls", "The chorus sounds", "A prism shimmers", "New voices arrive"][kind], focus)


# Exclude spatial caches. They hold references into the authoritative arrays.
func dump() -> Dictionary:
	return {"tick": tick, "seed_id": seed_id, "state": _rng.state, "births": births,
		"deaths": deaths, "climate": climate, "last": _last_id, "record": _record,
		"creatures": creatures, "plants": plants, "events": events,
		"archive": archive, "samples": samples,"sites":sites,"founded":founded,
		"phrases":phrases,"calls":calls,"understood":understood}.duplicate(true)


func restore(data: Dictionary) -> void:
	var d := data.duplicate(true)
	tick = d.tick
	seed_id = d.seed_id
	_rng.seed = seed_id
	_rng.state = d.state
	births = d.births
	deaths = d.deaths
	climate = d.climate
	_last_id = d.last
	_record = d.record
	creatures = d.creatures
	plants = d.plants
	events = d.events
	archive = d.archive
	samples = d.samples
	sites = d.get("sites",[])
	founded = d.get("founded",0)
	phrases = d.get("phrases",[])
	calls = d.get("calls",0)
	understood = d.get("understood",0)
	if not d.has("sites"):
		_migrate_first_light()
	_alive.clear()
	_gardens.clear()
	_herds.clear()
	for c in creatures:
		_alive[c.id] = c
	for p in plants:
		_bin(_gardens, p)

# Preserve the six original loci, identities, RNG and timeline of v1 worlds.
# Historical samples remain six-wide because new traits were never observed.
func _migrate_first_light() -> void:
	var traits := RandomNumberGenerator.new()
	traits.seed = seed_id
	for c in creatures:
		c.genes.append(traits.randf())
		c.genes.append(traits.randf())
		archive[c.id].genes = c.genes
		towns.initiate(c,[],self)
