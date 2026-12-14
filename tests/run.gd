extends SceneTree

const Sim = preload("res://sim/world.gd")
const Vault = preload("res://vault.gd")
var failures := 0
var checks := 0


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAILED " + label)


func _init() -> void:
	_replay()
	_powers()
	_lifecycle()
	if "--soak" in OS.get_cmdline_user_args():
		_soak()
	print("Alien Ant Farm • %d checks • %d failed" % [checks, failures])
	quit(1 if failures else 0)


func _replay() -> void:
	var a := Sim.new()
	var b := Sim.new()
	a.setup(73091)
	b.setup(73091)
	for i in 313:
		a.step()
		b.step()
	_check(a.dump() == b.dump(), "equal seed reproduces initial trajectory")
	b.setup(73092)
	_check(b.plants[0].pos != a.plants[0].pos, "different seeds vary habitat")
	for power in 5:
		a.intervene(power, a.creatures[0].pos)
	var saved := {"world": a.dump()}
	# Real file operations in a new directory, never the player's slots.
	var vault := Vault.new()
	vault.root = OS.get_user_data_dir().path_join("check-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	var made := DirAccess.make_dir_absolute(vault.root) == OK
	_check(made, "create isolated save directory")
	if not made:
		return
	_check(vault.write(1, saved), "first save")
	_check(vault.write(2, {"world": b.dump()}), "second world")
	var loaded := vault.read(1)
	_check(loaded == saved, "lossless snapshot")
	_check(vault.read(2).get("world") == b.dump(), "slot isolation")
	if not loaded.is_empty():
		b.restore(loaded.world)
		for i in 750:
			a.step()
			b.step()
		_check(a.dump() == b.dump(), "save and resume preserves all state and RNG")
	_check(vault.write(1, {"world": a.dump()}), "refresh and rotate save")
	var filename := vault.root.path_join("habitat-1.aaf")
	var file := FileAccess.open(filename, FileAccess.READ_WRITE)
	if file:
		file.seek_end(-1)
		var byte := file.get_8()
		file.seek_end(-1)
		file.store_8(byte ^ 0xff)
		file.close()
	_check(file != null and vault.read(1) == saved, "failed checksum recovers previous save")
	for name in DirAccess.get_files_at(vault.root):
		DirAccess.remove_absolute(vault.root.path_join(name))
	DirAccess.remove_absolute(vault.root)


func _powers() -> void:
	var w := Sim.new()
	w.setup(23)
	var p: Dictionary = w.plants[0]
	var before := w.plants.duplicate(true)
	w.intervene(0, p.pos)
	_check(p.food == 1 and p.boost > 0, "bloom")
	w.intervene(1, p.pos)
	_check(p.food == 0 and p.boost < 0, "eclipse")
	for i in w.plants.size():
		if before[i].pos.distance_to(p.pos) > 4:
			_check(before[i] == w.plants[i], "field radius")
	var first: Dictionary = w.creatures[0]
	w.intervene(2, first.pos)
	_check(first.call > 0, "chorus")
	w.intervene(3, first.pos)
	_check(first.mutant, "prism")
	var count := w.creatures.size()
	w.intervene(4, Vector2.ZERO)
	_check(w.creatures.size() == count + 6, "arrival")
	for i in 180:
		w.intervene(4, Vector2.ZERO)
	_check(w.creatures.size() == Sim.LIMIT and w.events.size() == 160, "intervention limits")
	for c in w.creatures:
		c.age = 500.0
	w.step()
	_check(w.creatures.is_empty(), "extinction")
	for i in 1000:
		w.step()
	_check(w.creatures.is_empty(), "no hidden spontaneous spawning")
	w.intervene(4, Vector2.ZERO)
	_check(w.creatures.size() == 6 and w.creatures[0].id > Sim.LIMIT, "resettlement preserves identity sequence")


func _lifecycle() -> void:
	var w := Sim.new()
	w.setup(123)
	var initial := w.creatures.size()
	var states := {}
	for i in 3000:
		w.step()
		if i % 100 == 0:
			_check(w.creatures.size() == initial + w.births - w.deaths, "population ledger")
			for c in w.creatures:
				states[c.state] = true
				_check(c.pos.is_finite() and c.pos.length() < 20.001, "world boundary")
				_check(c.energy > 0 and c.energy <= 1, "energy budget")
				_check(w.find_creature(c.id) == c and w.archive.has(c.id), "individual index")
			for p in w.plants:
				_check(p.food >= 0 and p.food <= 1, "renewable resource bounds")
	_check(w.births > 50 and w.deaths > 50 and w.creatures.size() > 20, "autonomous turnover")
	_check(w.sites.size() > 3 and w.founded >= w.sites.size(),"pioneers founded daughter settlements")
	_check(w.calls>0 and w.understood>0 and w.phrases.size()==72,"local communication")
	_check(states.has_all(["carrying","building","settling"]),"cooperative work and settlement")
	_check(w.samples.size() == 31 and w.samples.back().generation >= 3, "multigeneration history")
	_check(states.has_all(["hunting", "fleeing", "courting", "feeding", "following"]), "social and trophic states")
	for c in w.creatures:
		_check(c.parents.size() == 2, "founders succeeded")
		if c.parents.size() != 2:
			continue
		var a: Dictionary = w.archive[c.parents[0]]
		var b: Dictionary = w.archive[c.parents[1]]
		_check(c.generation == maxi(a.generation, b.generation)+1, "lineage depth")
		var deviation := 0.0
		_check(c.genes.size()==8,"eight inherited traits")
		for i in 8:
			var allele: float = c.genes[i]
			_check(allele >= 0 and allele <= 1, "genetic bounds")
			var da := absf(a.genes[i]-allele)
			var db := absf(b.genes[i]-allele)
			# Hue wraps around zero, unlike mass and the other bounded loci.
			if i==Sim.HUE:
				da = minf(da,1.0-da)
				db = minf(db,1.0-db)
			deviation += minf(da,db)
		_check(deviation > 0 and deviation < 1, "offspring resemble parents with variation")
	print("Seed 123 • 3000 ticks • born %d • lost %d • alive %d • generation %d" % [
		w.births, w.deaths, w.creatures.size(), w.samples.back().generation])


func _soak() -> void:
	var w := Sim.new()
	w.setup(432)
	var start := Time.get_ticks_msec()
	var peak := 0
	for i in 90000:
		w.step()
		peak = maxi(peak, w.creatures.size())
		if (i+1) % 10000 == 0:
			print("Tick %d • alive %d • born %d • lost %d • generation %d" % [
				w.tick, w.creatures.size(), w.births, w.deaths, w.samples.back().generation])
			_check(w.archive.size() <= Sim.ARCHIVE_LIMIT + Sim.LIMIT, "bounded ancestry")
			_check(w.events.size() <= 160 and w.samples.size() <= 360, "bounded history")
	_check(w.births > Sim.ARCHIVE_LIMIT, "archive rollover exercised")
	_check(w.creatures.size() > 0 and peak <= Sim.LIMIT, "soak population")
	print("Soak • peak %d • %d ticks/s • %d save bytes" % [
		peak, roundi(w.tick * 1000.0 / (Time.get_ticks_msec()-start)), var_to_bytes(w.dump()).size()])
