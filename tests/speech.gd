extends SceneTree
## Isolated naming-game tests. No renderer or live world required.

const Speech = preload("res://sim/speech.gd")
const POSTURES := ["feeding", "fleeing", "building", "settling"]
var speech := Speech.new()
var rng := RandomNumberGenerator.new()
var failures := 0
var checks := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _init() -> void:
	rng.seed = 123
	_observation()
	_conflict()
	_families()
	_transmission()
	print("Language • %d checks • %d failed" % [checks, failures])
	quit(1 if failures else 0)


func _creature(id: int, x: float, parents := [], aptitude := 1.0) -> Dictionary:
	var c := {"id": id, "energy": 1.0, "pos": Vector2(x, 0), "state": "exploring",
		"genes": [0, 0, 0, aptitude, 0, 0, 0, aptitude]}
	speech.init_creature(c, parents, rng)
	return c


func _observation() -> void:
	var a := _creature(1, 0)
	var b := _creature(2, 1)
	var novice := _creature(3, 1, [], 0.0)
	var distant := _creature(4, 4.5)
	var group := [a, b, novice, distant]
	var target := Vector2(3, 1)
	_check(a.words.count("") == 4, "founders have no dictionary")
	_check(speech.speak(a, 0, target, group, 10, rng) == 0, "novel word")
	_check(b.words[0] == "" and b.message == -1, "no context, no inference")
	a.state = "feeding"
	_check(speech.speak(a, 0, target, group, 60, rng) == 0, "observe before understanding")
	_check(b.words[0] == a.said and b.heard < 0, "learn without retroactive response")
	_check(novice.words[0] == "" and distant.words[0] == "", "aptitude and sight")
	_check(speech.speak(a, 0, target, group, 110, rng) == 1, "one trained listener")
	_check(novice.words[0] == a.said, "repetition compensates for low aptitude")
	_check(b.message == 0 and b.destination == target and b.heard == 110, "reference and time")
	b.pos.x = 5.0
	novice.pos.x = 5.01
	a.state = "exploring"
	_check(speech.speak(a, 0, target, group, 160, rng) == 1, "five metre acoustic boundary")
	_check(a.heard < 0 and novice.heard < 0 and distant.heard < 0, "no self or distant decode")
	_check(b.heard == 160, "established word understood without visual cue")


func _conflict() -> void:
	var a := _creature(1, 0)
	var b := _creature(2, 1)
	a.state = "fleeing"
	speech.speak(a, 1, Vector2.ZERO, [], 50, rng)
	b.words[2] = a.said
	b.fluency[2] = 2.0
	_check(speech.speak(a, 1, Vector2.ZERO, [b], 100, rng) == 0, "error not credited")
	_check(b.message == 2 and b.heard == 100, "homophone follows individual knowledge")
	for tick in [150, 200, 250]:
		speech.speak(a, 1, Vector2.ZERO, [b], tick, rng)
	_check(b.message == 1 and b.words[1] == a.said and b.words[2] == "", "correct false friend")


func _families() -> void:
	var p := _creature(1, 0)
	for i in 4:
		speech.speak(p, i, Vector2.ZERO, [], i * 60, rng)
	var retained := 0
	var changed := 0
	for id in range(2, 130):
		var child := _creature(id, 0, [p])
		for i in 4:
			if child.words[i] == p.words[i]:
				retained += 1
			elif child.words[i] != "":
				changed += 1
	_check(retained > 400 and changed > 0, "cultural continuity and copying variation")
	_check(p.words.count("") == 0, "independent child dictionaries")


func _lesson(group: Array, turn: int) -> int:
	var topic := turn % 4
	var c: Dictionary = group[turn % group.size()]
	c.state = POSTURES[topic]
	return speech.speak(c, topic, c.pos, group, turn * 60, rng)


func _transmission() -> void:
	var east := []
	var west := []
	for id in range(1, 6):
		east.append(_creature(id, 8.0 + 0.2 * id))
		west.append(_creature(10 + id, -8.0 + 0.2 * id))
	for turn in 40:
		_lesson(east, turn)
		_lesson(west, turn)
	_check(east[0].words != west[0].words, "isolated vocabularies diverge")
	for c in east:
		_check(c.words == east[0].words and "" not in c.words, "local convention spreads")
	var visitor: Dictionary = west.pop_back()
	visitor.pos = east[0].pos
	east.append(visitor)
	var clone: Array = bytes_to_var(var_to_bytes(east))
	var saved := rng.state
	for turn in range(40, 240):
		_lesson(east, turn)
	_check(visitor.words == east[0].words, "migrant learns the local dialect")
	rng.state = saved
	for turn in range(40, 240):
		_lesson(clone, turn)
	_check(east == clone, "serialized learning resumes identically")
	for c in east:
		for field in ["words", "alternates", "fluency", "evidence"]:
			_check(c[field].size() == 4, "bounded lexical memory")
