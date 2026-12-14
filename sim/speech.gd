extends RefCounted
## Small naming game. Knowledge travels with individuals, including after migration.
## Production uses the favored form. A second, weaker form can be understood.

const ONSETS := "fklmnrstvy"
const VOWELS := "aeiou"
const APTITUDE := 7
const SOCIAL := 3
const NEVER := -1000000
const RECOGNITION := 0.6


func init_creature(c: Dictionary, parents: Array, rng: RandomNumberGenerator) -> void:
	c.words = ["", "", "", ""]
	c.fluency = [0.0, 0.0, 0.0, 0.0]
	c.alternates = ["", "", "", ""]
	c.evidence = [0.0, 0.0, 0.0, 0.0]
	c.said = ""
	c.spoke = NEVER
	c.meaning = -1
	c.heard = NEVER
	c.message = -1
	c.destination = Vector2.ZERO
	# Early exposure to the parents' current vocabulary. No language on founding.
	if parents.is_empty():
		return
	var aptitude: float = c.genes[APTITUDE]
	for topic in 4:
		if rng.randf() > 0.47 + 0.45 * aptitude:
			continue
		var forms := []
		for p in parents:
			if p.words[topic] != "" and p.words[topic] not in c.words:
				forms.append(p.words[topic])
		if forms.is_empty():
			continue
		var form: String = forms[rng.randi_range(0, forms.size() - 1)]
		# Copy errors can establish new dialects in isolated families.
		if rng.randf() < 0.02 + 0.07 * (1.0 - aptitude):
			var offset := rng.randi_range(0, form.length() - 1)
			var pool := VOWELS if offset % 2 else ONSETS
			var shift := rng.randi_range(1, pool.length() - 1)
			var change := pool[(pool.find(form[offset]) + shift) % pool.length()]
			form = form.left(offset) + change + form.substr(offset + 1)
		if form not in c.words:
			c.words[topic] = form
			c.fluency[topic] = 0.85


func _syllable(rng: RandomNumberGenerator) -> String:
	return ONSETS[rng.randi_range(0, ONSETS.length()-1)] + VOWELS[rng.randi_range(0, VOWELS.length()-1)]


func _invent(c: Dictionary, rng: RandomNumberGenerator) -> String:
	var stem := _syllable(rng)
	var model: String = c.words[rng.randi_range(0, 3)]
	if not model.is_empty() and rng.randf() < 0.55:
		# Extend a familiar local syllable to a new context.
		stem = model.left(2) + _syllable(rng)
	elif rng.randf() < 0.55:
		stem += _syllable(rng)
	# At most eight occupied forms. Probe the syllable ring on collisions.
	for i in 9:
		if stem not in c.words and stem not in c.alternates:
			return stem
		stem = ONSETS[(ONSETS.find(stem[0]) + 1) % ONSETS.length()] + stem.substr(1)
	return stem


func _visible_context(state: String) -> int:
	match state:
		"feeding": return 0
		"fleeing": return 1
		"carrying", "building", "repairing": return 2
		"settling": return 3
	return -1


func _decode(listener: Dictionary, form: String) -> int:
	var slot: int = listener.words.find(form)
	if slot >= 0:
		return slot
	slot = listener.alternates.find(form)
	return slot if slot >= 0 and listener.evidence[slot] >= RECOGNITION else -1


func _observe(listener: Dictionary, form: String, topic: int, strength: float) -> void:
	var own: Array = listener.words
	var weight: Array = listener.fluency
	var other: Array = listener.alternates
	var score: Array = listener.evidence
	var conflict := own.find(form)
	if conflict == topic:
		weight[topic] = minf(weight[topic] + strength, 3.0)
		score[topic] *= 0.75
		return
	if conflict >= 0:
		# A homophone was used differently. Repeated evidence can undo a false friend.
		weight[conflict] -= strength
		if weight[conflict] > 0:
			return
		own[conflict] = ""
		weight[conflict] = 0.0
	var former := other.find(form)
	if former >= 0 and former != topic:
		other[former] = ""
		score[former] = 0.0
	if other[topic] != form:
		# A single newcomer cannot evict a well-attested local synonym.
		score[topic] = maxf(score[topic] - strength, 0.0)
		if score[topic] > 0:
			return
		other[topic] = form
	score[topic] += strength
	weight[topic] = maxf(0.0, weight[topic] - 0.18 * strength)
	if score[topic] >= RECOGNITION and score[topic] > weight[topic]:
		var old: String = own[topic]
		var previous: float = weight[topic]
		own[topic] = form
		weight[topic] = minf(score[topic], 3.0)
		other[topic] = old
		score[topic] = previous * 0.7


func speak(c: Dictionary, meaning: int, target: Vector2, neighbors: Array,
		tick: int, rng: RandomNumberGenerator) -> int:
	if c.words[meaning] == "":
		c.words[meaning] = _invent(c, rng)
		c.fluency[meaning] = 0.8
	c.said = c.words[meaning]
	c.spoke = tick
	c.meaning = meaning
	var understood := 0
	var context := _visible_context(c.state)
	for n in neighbors:
		if n.id == c.id or n.energy <= 0:
			continue
		var distance_squared: float = n.pos.distance_squared_to(c.pos)
		if distance_squared > 25.0:
			continue
		# Interpret with prior knowledge before learning. A mistaken reading
		# affects behavior too, but only correct readings count as successes.
		var guess := _decode(n, c.said)
		if guess >= 0:
			n.heard = tick
			n.message = guess
			n.destination = target
			if guess == meaning:
				understood += 1
		if context < 0:
			continue
		var attention: float = 0.6 * n.genes[APTITUDE] + 0.4 * n.genes[SOCIAL]
		var sight := 2.0 + 1.9 * attention
		if distance_squared <= sight * sight:
			_observe(n, c.said, context, 0.4 + 0.68 * attention)
	if understood:
		c.fluency[meaning] = minf(c.fluency[meaning] + 0.18, 3.0)
	return understood
