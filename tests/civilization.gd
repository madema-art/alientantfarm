extends SceneTree
const World := preload("res://sim/world.gd")
var checks := 0
var failures := 0

func check(ok:bool,what:String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)

func _init() -> void:
	var w := World.new()
	w.setup(94)
	var a:Dictionary = w.creatures[0]
	var b:Dictionary = w.creatures[1]
	a.genes[6] = 0.0
	b.genes[6] = 1.0
	a.energy = 0.8
	a.age = 50
	a.work_after = 0
	a.pos = Vector2.ZERO
	check(not w.towns.work(w,a,1.0,Vector2.ZERO) and not w.sites,"no free construction")
	w.towns.harvest(a,0.19)
	w.towns.harvest(b,0.19)
	check(a.cargo>0 and a.cargo<b.cargo,"craft changes usable yield")
	var home := w.towns.found(w,a,Vector2.ZERO,0)
	w.towns.contribute(w,a,home)
	check(a.cargo==0 and a.energy<0.8 and home.progress>0 and home.workers==1,"building consumes supplies and energy")
	var previous:float = home.progress
	w.towns.contribute(w,b,home)
	check(home.progress>previous and home.workers==2,"pooled construction")
	# A learned warning must change movement, with no direct threat present.
	a.state = "fleeing"
	b.pos = Vector2(0.5,0)
	b.genes[4] = 0.12
	b.genes[7] = 1.0
	for time in [10,20,30]:
		w.speech.speak(a,1,Vector2(1,0),[b],time,w._rng)
	w.tick = 30
	check(w.towns.respond(w,b,1,Vector2.ZERO) and b.aim.x<0,"understood threat changes movement")
	w.tick = 110
	check(not w.towns.respond(w,b,1,Vector2.ZERO),"messages expire")
	home.level = 3
	home.stores = 4.0
	var outpost := w.towns.found(w,b,Vector2(8,0),home.id)
	w.towns.season(w)
	check(home.stores<4.0 and outpost.stores>0.0,"trade along founding route")
	check(a.sheltered,"shelter active in range")
	a.pos = Vector2(12,0)
	w.towns.season(w)
	check(not a.sheltered,"shelter local to court")
	for c in w.creatures: c.age = 500
	for i in 1800: w.step()
	check(w.sites.is_empty() and w.creatures.is_empty(),"empty towns decay without builders")
	w.setup(123)
	for i in 1700: w.step()
	var has_child := false
	for s in w.sites:
		has_child = has_child or s.parent>0
		check(s.parent<s.id and s.pos.length()<=19.0,"settlement provenance")
		for n in w.sites:
			if n.id>s.id: check(n.pos.distance_to(s.pos)>=5.0,"separate courts")
	check(has_child,"autonomous expansion")
	var replay := World.new()
	replay.restore(bytes_to_var(var_to_bytes(w.dump())))
	for i in 450:
		w.step()
		replay.step()
	check(w.dump()==replay.dump(),"settlement replay after binary round trip")
	print("Civilization • %d checks • %d failed"%[checks,failures])
	quit(1 if failures else 0)
