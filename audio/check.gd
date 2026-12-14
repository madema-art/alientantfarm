extends SceneTree
## godot --headless --max-fps 60 --script res://audio/check.gd
## Measure actual dummy mixer output. This does not test Windows hardware.

const Sound := preload("res://audio/sound.gd")
const Speech := preload("res://sim/speech.gd")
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
	if not sound._samples.is_empty():
		await _speech(sound, camera, original + 2)
	else:
		_require(false, "sound bank ready")
	sound.shutdown()
	await create_timer(0.15).timeout
	sound.free()
	_require(AudioServer.bus_count == original, "private buses retired")
	quit(1 if failed else 0)


func _require(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failed = true


func _speech(sound: Node, camera: Camera3D, bus: int) -> void:
	var motifs := {}
	for onset in Speech.ONSETS:
		for vowel in Speech.VOWELS:
			var clip: AudioStreamWAV = sound._word(onset + vowel)
			motifs[hash(clip.data)] = true
	_require(motifs.size() == 50, "distinct syllable bank")
	var expected: PackedByteArray = sound._word("ko").data
	expected.append_array(sound._word("la").data)
	_require(sound._word("kola").data == expected, "word preserves syllable order")
	_require(sound._word("ko").data.size() < expected.size(), "syllable is immutable")
	_require(sound._word("zz") == null, "unknown syllable skipped")
	camera.position = Vector3(0, 0.85, 3)
	var speaker := {"id":998, "pos":Vector2.ZERO, "said":"kola", "spoke":101, "meaning":3,
		"genes":[0.6, 0.6, 0.5, 0.5, 0.5, 0.5, 0.5, 0.9], "energy":0.7}
	sound._until_call = 5.0
	sound._word_wait = 0.0
	sound._last_singer = -1
	# Let any earlier short calls finish before checking the new speech.
	await create_timer(1.5).timeout
	sound.levels(1.0, 1.0, 0.0)
	sound.sync([speaker], 10.1, 0.5, camera)
	_require(AudioServer.is_bus_mute(bus) and sound._last_singer == -1, "mute covers speech")
	sound.levels(1.0, 1.0, 1.0)
	var far := speaker.duplicate()
	far.pos = Vector2(0.0, -18.0)
	sound.sync([{}, far], 10.2, 0.5, camera)
	_require(sound._last_singer == -1, "no remote or missing speech")
	sound._word_wait = 0.0
	speaker.spoke = 103
	sound.sync([speaker], 10.3, 0.5, camera)
	_require(sound._last_singer == 998, "near word selected")
	speaker.id = 999
	speaker.spoke = 104
	sound.sync([speaker], 10.4, 0.5, camera)
	_require(sound._last_singer == 998, "competing words throttled")
	var peak := -200.0
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 650:
		peak = maxf(peak, AudioServer.get_bus_peak_volume_left_db(bus, 0))
		await process_frame
	print("Speech voice peak (dBFS) ", peak)
	_require(peak > -45.0 and peak < 0.0, "spatial word reaches voice bus")
	sound._word_wait = 0.0
	sound.sync([speaker], 12.0, 0.5, camera)
	_require(sound._last_singer == 998, "stale speech is dropped after fast-forward")
