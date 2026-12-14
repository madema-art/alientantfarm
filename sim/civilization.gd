extends RefCounted
## All enduring state belongs to the world, its buildings and their inhabitants.
## This controller is stateless so forks and resumed games start with identical plans.
const LIMIT := 18
const COST := [6.0, 16.0, 36.0]
const STAGES := ["Foundation", "Shelter", "Garden", "Spire"]
const ROOTS := ["Aro", "Beli", "Cae", "Dai", "Elu", "Fei", "Iri", "Luma", "Mira", "Osa", "Piri", "Rua", "Sai", "Tala", "Vae", "Zu"]
const ENDINGS := ["na", "reth", "ris", "lo", "va", "mei", "lin", "sha", "ri", "ya", "th", "su", "wen"]
const CRAFT := 6

func initiate(c:Dictionary, parents:Array, world) -> void:
	world.speech.init_creature(c,parents,world._rng)
	c.town = parents[0].town if parents else 0
	c.cargo = 0.0
	c.courses = 0
	c.work_after = world.tick + 40 + (c.id*17)%126
	c.expedition = 0
	c.frontier = Vector2.ZERO
	c.sheltered = false
	c.skills = 0.0
	c.answer = -1

func nearest(sites:Array, point:Vector2, radius:float) -> Dictionary:
	var result := {}
	var best := radius*radius
	for site in sites:
		var d := point.distance_squared_to(site.pos)
		if d < best:
			best = d
			result = site
	return result

func found(world, c:Dictionary, point:Vector2, parent:int) -> Dictionary:
	var id:int = world.founded+1
	var key := posmod(id*37 + world.seed_id,208)
	var label:String = ROOTS[key%16]+ENDINGS[floori(key/16.0)]
	var site := {"id":id,"pos":point,"level":0,"progress":0.0,"integrity":1.0,
		"name":label,"parent":parent,"hue":c.genes[0],"founded":world.tick,
		"founder":c.name,"last_work":world.tick,"locals":0,"workers":0,
		"stores":0.0,"launch":0,"tradition":c.skills,"word":"","accord":0.0}
	world.founded = id
	world.sites.append(site)
	world._log("%s founds %s"%[c.name,label],c.id)
	return site

# A foraging trip yields a limited amount of structural fibre as well as food.
func harvest(c:Dictionary, bite:float) -> void:
	c.cargo = minf(1.0,c.cargo + bite*(2.5+1.7*c.genes[CRAFT]))

func contribute(world, c:Dictionary, site:Dictionary) -> void:
	var amount:float = c.cargo*(0.64+0.54*c.genes[CRAFT]+0.3*c.skills)
	c.cargo = 0.0
	c.energy -= 0.036
	c.work_after = world.tick + 55 + int((1.0-c.genes[3])*75)
	c.skills = minf(1.0,maxf(c.skills,site.tradition*0.65)+0.085)
	c.courses += 1
	site.tradition = maxf(site.tradition,c.skills)
	site.workers += 1
	site.last_work = world.tick
	# A local convention survives individual builders. Shared words let them
	# coordinate joints, but copying a custom is optional, and crews can change it.
	var form:String = c.words[2]
	if form:
		if site.word==form:
			site.accord = minf(1.0,site.accord+0.12)
			amount *= 1.0+0.45*site.accord
		else:
			site.accord -= 0.16
			if site.accord<=0.0:
				site.word = form
				site.accord = 0.24
	site.integrity = minf(1.0,site.integrity+0.17*amount)
	c.town = site.id
	c.state = "building" if site.level<3 else "repairing"
	if site.level < 3:
		site.progress += amount/COST[site.level]
		if site.progress>=1.0:
			site.level += 1
			site.progress = 0.0
			world._log("%s raises a %s"%[site.name,STAGES[site.level].to_lower()],c.id)
	else:
		site.stores = minf(5.0,site.stores+amount*0.45)
	world._say(c,2,site.pos)

# Scout within one journey. A rich patch is attractive only if it has room.
func scout(world, site:Dictionary) -> Vector2:
	var best := 0.14
	var candidate := Vector2.INF
	for p in world._near(world._gardens,site.pos):
		var d:float = site.pos.distance_squared_to(p.pos)
		if d < 32 or d > 90 or p.pos.length_squared()>324: continue
		var score:float = p.food+0.25*p.boost+world._rng.randf()*0.09
		if score > best and nearest(world.sites,p.pos,5.5).is_empty():
			candidate = p.pos
			best = score
	return candidate

func journey(world,c:Dictionary,speed:float,avoid:Vector2) -> bool:
	var near := nearest(world.sites,c.frontier,5.0)
	var delta:Vector2 = c.frontier-c.pos
	if (near and near.pos.distance_to(c.frontier)>1.0) or (not near and world.sites.size()>=LIMIT):
		c.expedition = 0
		return false
	if delta.length_squared()>1.25:
		world._move(c,"settling",delta,speed,avoid*0.5)
		world._say(c,3,c.frontier)
	else:
		if not near: near = found(world,c,c.frontier,c.expedition)
		c.expedition = 0
		c.town = near.id
		world._move(c,"settling",Vector2.ZERO,0.3,avoid)
		if c.cargo>=0.25: contribute(world,c,near)
	return true

func respond(world,c:Dictionary,speed:float,avoid:Vector2) -> bool:
	if world.tick-c.heard>65 or c.message<0: return false
	var delta:Vector2 = c.destination-c.pos
	match c.message:
		0:
			if c.energy<0.64 and delta.length_squared()>1.0:
				world._move(c,"seeking food",delta,speed,avoid)
				return true
		1:
			if delta.length_squared()<14 and c.genes[4]<=0.72 and world.tick-c.heard<25:
				world._move(c,"alert",-delta,speed*1.2,avoid)
				return true
		2:
			if c.energy>0.56 and c.cargo>=0.3 and c.work_after<=world.tick:
				var site := nearest(world.sites,c.destination,1.0)
				if site and site.level<3:
					c.town = site.id
					if delta.length_squared()>1.5:
						world._move(c,"carrying",delta,speed,avoid)
						return true
		3:
			if c.answer!=c.heard and c.cargo>=0.25 and c.age>14 and c.energy>0.58 and c.genes[3]>0.24:
				c.answer = c.heard
				var source := nearest(world.sites,c.pos,6.0)
				if source and c.destination.length_squared()<=361:
					c.frontier = c.destination
					c.expedition = source.id
					return journey(world,c,speed,avoid)
	return false

# Called on the staggered decision cadence after immediate survival needs.
func work(world,c:Dictionary,speed:float,avoid:Vector2) -> bool:
	if respond(world,c,speed,avoid): return true
	if c.age<15 or c.work_after>world.tick or c.energy<0.60 or c.cargo<0.3:
		return false
	var nearby := nearest(world.sites,c.pos,6.8)
	if not nearby:
		if world.sites.size()>=3 or c.pos.length_squared()>324 or c.genes[CRAFT]+c.genes[3]<0.95:
			return false
		nearby = found(world,c,c.pos,0)
	var delta:Vector2 = nearby.pos-c.pos
	if nearby.level>=2 and nearby.locals>=3 and nearby.launch<=world.tick and delta.length_squared()<9.0 and world.sites.size()<LIMIT:
		nearby.launch = world.tick+85
		var target := scout(world,nearby)
		if target.is_finite():
			nearby.launch = world.tick+595
			c.expedition = nearby.id
			c.frontier = target
			return journey(world,c,speed,avoid)
	if nearby.level==3 and nearby.stores>=4.5 and nearby.integrity>0.84:
		return false
	if delta.length_squared()>1.5:
		world._move(c,"carrying",delta,speed,avoid*0.55)
	else:
		world._move(c,"building",Vector2.ZERO,0.4,avoid)
		contribute(world,c,nearby)
	return true

func season(world) -> void:
	var living_sites := {}
	for i in range(world.sites.size()-1,-1,-1):
		var site:Dictionary = world.sites[i]
		# Higher canopies need a steady supply of fibre. Loss of a tier
		# strands invested labour but leaves a court that can be rebuilt.
		if site.level==3:
			# Exposed towers lose fibre during extreme seasons, especially on
			# the outer shoal. Local builders can keep pace if food is plentiful.
			var stress := smoothstep(0.29,0.49,absf(world._temperature(site.pos)-0.5))
			site.integrity -= 0.010 + 0.0005*site.locals + 0.056*stress
		elif site.level==2:
			site.integrity -= 0.0025
		site.locals = 0
		var idle:int = world.tick-site.last_work
		if idle>180:
			site.integrity -= 0.009 if site.level else 0.018
		if site.integrity<=0.0:
			if site.level>=2 and idle<700:
				site.level -= 1
				site.progress = 0.28
				site.integrity = 0.46
				site.stores = 0.0
				world._log(site.name+" sheds its crown",0)
				continue
			world._log("The reef reclaims "+site.name,0)
			world.sites.remove_at(i)
			continue
		living_sites[site.id] = site
		if site.level>=2:
			for p in world._near(world._gardens,site.pos):
				if site.pos.distance_squared_to(p.pos)<10.24 and p.boost>=0.0:
					p.food = minf(1.0,p.food+0.003*site.integrity)
	# Exchange surplus down the original founding route. A shared work
	# word cuts the food spoiled by a poorly coordinated handoff.
	for child in world.sites:
		var origin:Dictionary = living_sites.get(child.parent,{})
		if not origin or origin.stores<1.5 or child.stores>0.55: continue
		origin.stores -= 0.12
		child.stores += 0.11 if child.word and child.word==origin.word else 0.08
	for c in world.creatures:
		if c.town and not living_sites.has(c.town): c.town = 0
		var site := nearest(world.sites,c.pos,4.5)
		c.sheltered = false
		if not site: continue
		site.locals += 1
		c.town = site.id
		if site.level>=1 and site.pos.distance_squared_to(c.pos)<8.0:
			c.sheltered = true
			if c.energy<0.42 and site.stores>0.1:
				site.stores -= 0.1
				c.energy += 0.08
