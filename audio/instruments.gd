extends RefCounted
## Build the sample bank once, away from the render thread. No scene or audio
## server access here. All samples are 16-bit little-endian PCM.

const RATE := 16000

static func build() -> Dictionary:
	var bank := {
		"current": _water(),
		"glass": _note(true),
		"bow": _note(false),
		"echo": _echo()
	}
	for call in ["peep", "trill", "croon", "alarm", "reply"]:
		bank[call] = _call(call)
	for consonant in ONSETS:
		for vowel in VOWELS:
			bank[consonant + vowel] = _syllable(consonant, vowel)
	return bank


# Two independently filtered noise fields. Crossfade a rendered tail into
# the head so the filters never start from zero at the loop seam.
static func _water() -> PackedByteArray:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12089
	var frames := 17 * RATE
	var data := PackedByteArray()
	data.resize(frames * 4)
	for ear in 2:
		var slow := 0.0
		var mid := 0.0
		var fast := 0.0
		for i in frames + RATE:
			var noise := rng.randf_range(-1.0, 1.0)
			slow += 0.009 * (noise - slow)
			mid += 0.057 * (noise - mid)
			fast += 0.24 * (noise - fast)
			var angle := TAU * i / frames
			var tide := 0.7 + 0.21 * sin(2.0 * angle) + 0.09 * cos(5.0 * angle + ear)
			var value := (mid - slow) * 0.95 + (fast - mid) * 0.21 * tide
			var offset := (i % frames) * 4 + ear * 2
			var sample := clampf(value * tide, -1.0, 1.0) * 32767.0
			if i >= frames:
				sample = lerpf(sample, data.decode_s16(offset), float(i - frames) / RATE)
			data.encode_s16(offset, roundi(sample))
	return data


static func _note(glass: bool) -> PackedByteArray:
	var length := 4.7 if glass else 8.0
	var data := PackedByteArray()
	data.resize(roundi(length * RATE) * 4)
	for i in roundi(length * RATE):
		var t := float(i) / RATE
		var a := TAU * t * (587.33 if glass else 146.832)
		var value: float
		var side: float
		if glass:
			var env := smoothstep(0.0, 0.011, t) * exp(-1.43 * t)
			# A struck hollow resonator; overtones disappear before the body.
			value = env * (0.56 * sin(a) + exp(-3.2 * t) * (
				0.22 * sin(2.008 * a) + 0.13 * sin(3.91 * a)))
			side = env * 0.085 * sin(1.001 * a)
		else:
			var env := smoothstep(0.0, 1.85, t) * smoothstep(0.0, 5.6, length - t)
			var breath := sin(t * 2.05)
			value = env * (0.43 * sin(a) + 0.21 * sin(2.001 * a + 0.4 * breath)
				+ 0.095 * sin(3.0 * a) + 0.045 * sin(5.004 * a + breath))
			side = 0.13 * env * sin(1.003 * a + breath)
		var fade := smoothstep(0.0, 0.07, length - t)
		data.encode_s16(4 * i, roundi((value - side) * 32767 * fade))
		data.encode_s16(4 * i + 2, roundi((value + side) * 32767 * fade))
	return data


static func _echo() -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(5 * RATE * 2)
	for i in 5 * RATE:
		var t := float(i) / (5 * RATE)
		var a := TAU * (526.0 * t + 31.0 * sin(t * 3.14) + 0.1 * sin(t * 34.0))
		var env := pow(sin(PI * t), 2.0)
		var value := 0.47 * sin(a) + 0.2 * sin(2.003 * a) + 0.07 * sin(5.0 * a)
		data.encode_s16(i * 2, roundi(32767 * value * env))
	return data


static func _call(shape: String) -> PackedByteArray:
	var duration: float = {"peep":0.24, "trill":0.57, "croon":0.8, "alarm":0.32, "reply":0.46}[shape]
	var frames := roundi(duration * RATE)
	var data := PackedByteArray()
	data.resize(frames * 2)
	var phase := 0.0
	for i in frames:
		var x := float(i) / frames
		var frequency := 660.0 + 190.0 * sin(PI * x)
		var gain := 1.0
		match shape:
			"trill":
				frequency = 730.0 + 128.0 * sin(x * 31.4) - 135.0 * x
				gain = 0.54 + 0.43 * sin(x * 31.4)
			"croon":
				frequency = 407.0 + 96.0 * sin(x * 4.2) + 16.0 * sin(x * 35.0)
			"alarm":
				frequency = 1030.0 - 372.0 * x + 19.0 * sin(54.0 * x)
				gain = 0.65 + 0.30 * sin(x * 80.0)
			"reply":
				frequency = 570.0 + 154.0 * x + 54.0 * sin(x * 12.57)
				gain = pow(sin(x * 6.283), 2.0)
		phase += TAU * frequency / RATE
		var env := smoothstep(0.0, 0.13, x) * smoothstep(0.0, 0.52, 1.0 - x)
		var value := sin(phase + 0.3 * sin(phase * 2.0)) * 0.53 + sin(phase * 2.0) * 0.23
		data.encode_s16(2 * i, roundi(32767 * env * gain * value))
	return data


# Vowels settle on different notes and pairs of resonant harmonics. The
# consonant shapes the initial pitch bend, air noise and throat closure.
# Render every CV pair once. Decay to zero at each end permits arbitrary
# syllable order without clicks or a dictionary of whole-word recordings.
const VOWELS := {
	"a": Vector3(329.63, 2, 4), "e": Vector3(392.00, 2, 5),
	"i": Vector3(440.00, 1, 6), "o": Vector3(293.66, 2, 3),
	"u": Vector3(246.94, 1, 3)
}
const ONSETS := {
	"f": Vector3(0.84, 0.12, 0.15), "k": Vector3(1.45, 0.19, 0.9),
	"l": Vector3(0.62, 0.01, 0.96), "m": Vector3(0.76, 0.00, 0.55),
	"n": Vector3(1.13, 0.02, 0.55), "r": Vector3(1.28, 0.04, 0.87),
	"s": Vector3(1.25, 0.17, 0.08), "t": Vector3(1.65, 0.2, 0.6),
	"v": Vector3(0.71, 0.09, 0.46), "y": Vector3(1.49, 0.0, 1.0)
}

static func _syllable(consonant: String, vowel: String) -> PackedByteArray:
	var note: Vector3 = VOWELS[vowel]
	var onset: Vector3 = ONSETS[consonant]
	var rng := RandomNumberGenerator.new()
	rng.seed = consonant.unicode_at(0) * 31 + vowel.unicode_at(0)
	var stop := consonant in ["k", "t"]
	var frames := roundi(RATE * (0.21 if stop else 0.265))
	var data := PackedByteArray()
	data.resize(frames * 2)
	var phase := 0.0
	for i in frames:
		var x := float(i) / frames
		var transition := smoothstep(0.0, 0.16 if stop else 0.39, x)
		var bend := lerpf(onset.x, 1.0, transition) + 0.064 * sin(TAU * (x - 0.17))
		phase += TAU * note.x * bend / RATE
		var throat := lerpf(onset.z, 1.0, transition)
		if consonant == "r":
			throat *= 0.74 + 0.24 * sin(TAU * 6 * x)
		var harmonics := 0.2 * sin(note.y * phase) + 0.105 * sin(note.z * phase)
		var breath := rng.randf_range(-1, 1) * onset.y * (1.0 - transition)
		var voice := (0.43 * sin(phase) + transition * harmonics) * throat
		var env := smoothstep(0.0, 0.033 if stop else 0.09, x) * smoothstep(0.0, 0.35, 1.0 - x)
		data.encode_s16(i * 2, roundi(32767.0 * env * (voice + breath)))
	return data
