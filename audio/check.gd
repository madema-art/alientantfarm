extends SceneTree
## godot --headless --max-fps 60 --script res://audio/check.gd
## Measure actual dummy mixer output. This does not test Windows hardware.

const Sound := preload("res://audio/sound.gd")
const World := preload("res://sim/world.gd")
var failed := false

func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	var original := AudioServer.bus_count
	var sound := Sound.new()
	var camera := Camera3D.new()
	var world := World.new()
	world.setup(3479)
	root.add_child(camera)
	root.add_child(sound)
	camera.position = Vector3(0, 5, 2)
	sound._rng.seed = 11902
	sound.levels(0.6, 0.0, 0.5)
	_require(AudioServer.is_bus_mute(original + 1), "ambient mute")
	_require(not AudioServer.is_bus_mute(original + 2), "voices independent of ambient")
	sound.levels(1.0, 1.0, 1.0)
	var peaks := [-200.0, -200.0, -200.0]
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 6500:
		var clock := (Time.get_ticks_msec() - start) / 1000.0
		if clock > world.tick * World.DT:
			world.step()
		sound.sync(world.creatures, clock, world.climate, camera)
		for i in 3:
			peaks[i] = maxf(peaks[i], AudioServer.get_bus_peak_volume_left_db(original + i, 0))
		await process_frame
	print("Score, environment and voice peaks (dBFS) ", peaks)
	for db in peaks:
		_require(db > -75.0 and db < 0.0, "audible signal with headroom")
	sound.shutdown()
	await create_timer(0.15).timeout
	sound.free()
	_require(AudioServer.bus_count == original, "private buses retired")
	quit(1 if failed else 0)


func _require(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failed = true
