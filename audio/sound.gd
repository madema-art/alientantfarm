extends Node
## A score running in listening time, with ecology-driven phrasing. Only
## animal calls use the simulation clock. Pausing leaves the soundscape alive.

const Instruments := preload("res://audio/instruments.gd")
const Terrain := preload("res://view/terrain.gd")
# Semitones above D. Shared tones carry over the changes.
const CHORDS := [
	[0, 7, 14, 16, 19], [-3, 4, 12, 14, 19], [-7, 0, 9, 16, 19],
	[-5, 2, 9, 14, 16], [0, 7, 11, 16, 21], [-10, -3, 7, 12, 16]
]
const PATHS := [[1, 2, 4], [2, 3, 5], [0, 3, 5], [0, 1], [1, 2, 5], [0, 3]]

var _thread := Thread.new()
var _closing := false
var _samples := {}
var _buses: Array[StringName] = []
var _volumes := Vector3(0.65, 0.8, 0.75)
var _water := AudioStreamPlayer.new()
var _air := AudioStreamPlayer.new()
var _ensemble: Array[AudioStreamPlayer] = []
var _voices: Array[AudioStreamPlayer3D] = []
var _rng := RandomNumberGenerator.new()
var _phrase: Array[Dictionary] = []
var _chord := 0
var _until_chord := 0.0
var _until_echo := 7.0
var _until_call := 0.55
var _word_wait := 0.0
var _checked_tick := -1
var _last_clock := 0.0
var _last_singer := -1
var _reply := 0


func _ready() -> void:
	_rng.randomize()
	for layer in ["Score", "Lagoon", "Voices"]:
		var index := AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(index, "AAF %s %s" % [layer, get_instance_id()])
		_buses.append(AudioServer.get_bus_name(index))
		if layer != "Lagoon":
			var space := AudioEffectReverb.new()
			space.room_size = 0.83 if layer == "Score" else 0.56
			space.damping = 0.62
			space.wet = 0.29 if layer == "Score" else 0.14
			AudioServer.add_bus_effect(index, space)
	levels(_volumes.x, _volumes.y, _volumes.z)
	for i in 12:
		var player := AudioStreamPlayer.new()
		player.bus = _buses[0]
		_ensemble.append(player)
		add_child(player)
	for player in [_water, _air]:
		player.bus = _buses[1]
		add_child(player)
	for i in 4:
		var singer := AudioStreamPlayer3D.new()
		singer.bus = _buses[2]
		singer.unit_size = 6.0
		singer.max_distance = 48.0
		singer.max_db = -13.0
		singer.attenuation_filter_cutoff_hz = 2700.0
		singer.panning_strength = 1.4
		add_child(singer)
		_voices.append(singer)
	if _thread.start(Instruments.build, Thread.PRIORITY_LOW) != OK:
		_load_bank(Instruments.build())


# Stop before quitting so the mixer can retire active playbacks.
func shutdown() -> void:
	_closing = true
	for player in get_children():
		player.stop()


func _exit_tree() -> void:
	if _thread.is_started():
		_thread.wait_to_finish()
	for bus in _buses:
		var index := AudioServer.get_bus_index(bus)
		if index > 0:
			AudioServer.remove_bus(index)
	_buses.clear()


func levels(music: float, ambient: float, voices: float) -> void:
	_volumes = Vector3(music, ambient, voices).clamp(Vector3.ZERO, Vector3.ONE)
	for i in _buses.size():
		var index := AudioServer.get_bus_index(_buses[i])
		AudioServer.set_bus_volume_linear(index, maxf(_volumes[i], 0.0001))
		AudioServer.set_bus_mute(index, _volumes[i] == 0.0)


func _load_bank(data: Dictionary) -> void:
	for instrument in data:
		var sample := AudioStreamWAV.new()
		sample.format = AudioStreamWAV.FORMAT_16_BITS
		sample.mix_rate = Instruments.RATE
		sample.stereo = instrument in ["current", "bow", "glass"]
		sample.data = data[instrument]
		if instrument == "current":
			sample.loop_mode = AudioStreamWAV.LOOP_FORWARD
			sample.loop_end = data[instrument].size() >> 2
		_samples[instrument] = sample
	_water.stream = _samples.current
	_water.volume_db = -60.0
	_water.play()


func sync(creatures: Array, clock: float, climate: float, camera: Camera3D) -> void:
	if _closing:
		return
	if _thread.is_started() and not _thread.is_alive():
		_load_bank(_thread.wait_to_finish())
	if _samples.is_empty():
		return
	var dt := minf(get_process_delta_time(), 0.25)
	_water.volume_db = move_toward(_water.volume_db, -14.0 + climate * 4.0, dt * 10.0)
	_water.pitch_scale = move_toward(_water.pitch_scale, 0.75 + climate * 0.4, dt * 0.04)
	_until_echo -= dt
	if _until_echo <= 0.0:
		_until_echo = _rng.randf_range(13.0, 37.0)
		_air.stream = _samples.echo
		_air.pitch_scale = _rng.randf_range(0.82, 1.29)
		_air.volume_db = _rng.randf_range(-29.0, -22.0)
		_air.play()
	_score(dt, climate, minf(creatures.size() / 150.0, 1.0))
	if clock < _last_clock:
		_reply = 0
		_last_singer = -1
		_checked_tick = -1
		_word_wait = 0.0
	_word_wait = maxf(0.0, _word_wait - dt)
	if clock > _last_clock and _volumes.z > 0.0 and _word_wait <= 0.0:
		var tick := floori(clock * 10.0)
		if tick > _checked_tick:
			_hear_word(creatures, camera, tick)
			_checked_tick = tick
	_until_call = maxf(0.0, _until_call - dt)
	if clock > _last_clock and _volumes.z > 0.0 and _until_call <= 0.0:
		_listen(creatures, camera)
	_last_clock = clock


func _score(dt: float, climate: float, activity: float) -> void:
	_until_chord -= dt
	if _until_chord <= 0.0:
		var span := _rng.randf_range(7.6, 11.0) - climate
		_until_chord = span
		if _rng.randf() < 0.12:
			_until_chord += _rng.randf_range(7.0, 17.0)
		var chord: Array = CHORDS[_chord]
		# A bowed root and evolving inner voices, with gaps for wildlife.
		_schedule(0.0, "bow", chord[0], -19.0)
		_schedule(0.65, "bow", chord[1], -23.0)
		if _rng.randf() < 0.83:
			_schedule(_rng.randf_range(1.1, 2.1), "bow", chord[2], -26.0)
		if _rng.randf() < 0.46 + activity * 0.45:
			var start := _rng.randf_range(1.8, 4.0)
			var degree := _rng.randi_range(2, 4)
			for i in _rng.randi_range(1, 4):
				_schedule(start, "glass", chord[degree] - 12, -24.0 - 2.0 * i)
				start += _rng.randi_range(1, 3) * span / 16.0
				degree = clampi(degree + (1 if _rng.randf() < 0.35 else -1), 1, 4)
		var next: Array = PATHS[_chord]
		_chord = next[_rng.randi_range(0, next.size() - 1)]
	for i in range(_phrase.size() - 1, -1, -1):
		var note := _phrase[i]
		note.delay -= dt
		if note.delay > 0.0:
			continue
		for player in _ensemble:
			if not player.playing:
				player.stream = _samples[note.instrument]
				player.pitch_scale = note.pitch
				player.volume_db = note.gain
				player.play()
				break
		_phrase.remove_at(i)


func _schedule(delay: float, instrument: String, semitones: int, gain: float) -> void:
	_phrase.append({"delay":delay, "instrument":instrument,
		"pitch":pow(2.0, semitones / 12.0), "gain":gain + _rng.randf_range(-1.0, 1.0)})


# Weighted reservoir sampling favours nearby, active creatures without
# sorting the population. Skip silent states and avoid repetitive soloists.
func _listen(creatures: Array, camera: Camera3D) -> void:
	var best: Dictionary = {}
	var total := 0.0
	_until_call = _rng.randf_range(1.2, 3.8)
	var listener := camera.global_position
	for animal in creatures:
		if animal.state == "resting" or animal.id == _last_singer:
			continue
		var distance := listener.distance_squared_to(Vector3(animal.pos.x, 1.0, animal.pos.y))
		if distance > 2200.0:
			continue
		var weight := 1.0 / (8.0 + distance)
		if animal.state in ["calling", "courting", "fleeing", "sharing"]:
			weight *= 4.0
		if animal.id == _reply:
			best = animal
			break
		total += weight
		if _rng.randf() * total < weight:
			best = animal
	var responding: bool = not best.is_empty() and best.id == _reply
	_reply = 0
	if best.is_empty():
		_last_singer = -1
		return
	for singer in _voices:
		if singer.playing:
			continue
		var sound := "peep"
		match best.state:
			"calling", "courting": sound = "trill"
			"following", "sharing": sound = "reply"
			"feeding", "grazing": sound = "croon"
			"fleeing": sound = "alarm"
		if responding:
			sound = "reply"
		elif best.bond > 0 and _rng.randf() < 0.43:
			_reply = best.bond
			_until_call = _rng.randf_range(0.65, 1.1)
		_last_singer = best.id
		_word_wait = maxf(_word_wait, 0.95)
		singer.stream = _samples[sound]
		singer.pitch_scale = _register(best) * _rng.randf_range(0.96, 1.04)
		singer.volume_db = -20.0 + best.energy * 5.0
		singer.global_position = Vector3(best.pos.x, Terrain.height(best.pos) + 0.7, best.pos.y)
		singer.play()
		break


func _register(animal: Dictionary) -> float:
	var timbre := 1.19 - 0.48 * float(animal.genes[1]) + 0.18 * float(animal.genes[2])
	return timbre * (0.92 + (int(animal.id) % 17) * 0.01)


# The written word is the score. Join at most two CVs on demand. There is
# no queue, per-creature audio node or growing cache of learned words.
func _word(word: String) -> AudioStreamWAV:
	if word.length() not in [2, 4]:
		return null
	var first: AudioStreamWAV = _samples.get(word.left(2))
	if first == null or word.length() == 2:
		return first
	var second: AudioStreamWAV = _samples.get(word.right(2))
	if second == null:
		return null
	var data := first.data
	data.append_array(second.data)
	var pair := AudioStreamWAV.new()
	pair.mix_rate = Instruments.RATE
	pair.format = AudioStreamWAV.FORMAT_16_BITS
	pair.data = data
	return pair


# At fast-forward, choose a single fresh utterance near the lens, favouring
# central speakers. A real-time cooldown drops competing and stale speech.
func _hear_word(creatures: Array, camera: Camera3D, tick: int) -> void:
	_word_wait = 0.1
	var eye := camera.global_position
	var forward := -camera.global_basis.z
	var best: Dictionary = {}
	var closest := INF
	for animal in creatures:
		var spoke: int = animal.get("spoke", -1)
		if spoke <= _checked_tick or spoke < tick - 5 or spoke > tick or animal.get("said", "") == "":
			continue
		var delta := Vector3(animal.pos.x, 0.7, animal.pos.y) - eye
		var distance := delta.length()
		if distance >= 16.0:
			continue
		var facing := forward.dot(delta) / maxf(distance, 0.01)
		if facing < 0.55:
			continue
		var cost := distance + 24.0 * (1.0 - facing) + (4.0 if animal.id == _last_singer else 0.0)
		if cost < closest:
			best = animal
			closest = cost
	if best.is_empty():
		return
	var clip := _word(best.said)
	if clip == null:
		return
	for singer in _voices:
		if singer.playing:
			continue
		var aptitude := float(best.genes[7]) if best.genes.size() > 7 else 0.5
		# Faster warnings and rounded, slower settlement calls. Aptitude
		# stabilises pitch without changing the learned vowel sequence.
		var inflection: float = [1.04, 1.21, 1.0, 0.90][clampi(best.get("meaning", 0), 0, 3)]
		var wobble := lerpf(0.056, 0.008, aptitude)
		singer.stream = clip
		singer.pitch_scale = _register(best) * inflection * _rng.randf_range(1.0 - wobble, 1.0 + wobble)
		singer.volume_db = -17.0 + best.energy * 3.0
		singer.global_position = Vector3(best.pos.x, Terrain.height(best.pos) + 0.7, best.pos.y)
		singer.play()
		_last_singer = best.id
		_reply = 0
		_word_wait = _rng.randf_range(1.8, 3.6)
		_until_call = _word_wait + _rng.randf_range(-0.3, 0.95)
		break
