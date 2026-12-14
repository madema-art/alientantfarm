# Local vocabularies

Development notes containing gameplay details.

## How a shared word develops

This is a small [naming game](https://doi.org/10.1103/PhysRevE.73.015102) with spatially limited encounters, individual learning and cultural transmission. The simulation supplies four possible contexts. Speakers invent the sounds for them. No global translation table associates any particular sound with a behavior. Each word consists of one or two consonant-vowel syllables, sometimes extending a syllable already in local use. The model supports divergent vocabularies and imperfect contact between groups. It has no grammar or general reasoning about arbitrary concepts.

The speaker points toward a location while calling. The hearing radius is five metres. Each listener interprets the word using its own previous associations, without receiving the speaker's topic. A known word can convey a reference beyond sight. When two dialects use the same sound differently, a listener can react to the wrong meaning. Only correct matches count toward the world's comprehension total, so one call can contribute zero, one or several successes. An unknown call leaves the last decoded message untouched.

After interpreting the sound, a witness can associate it with a visible action. A feeding posture suggests food, fleeing suggests danger, carrying or working suggests a building site and an expedition suggests a frontier. A witness cannot learn through sound alone. Sight for these cues ranges from 2 to 3.9 metres depending on aptitude and sociality. The same traits affect how much evidence a single encounter provides. This abstraction assumes the animal can recognize a nearby posture and follow a gesture.

Each topic has a preferred form and at most one competing form. Successful use reinforces the preferred form. Repeated contrary observations can weaken a false association and replace it. A previous favorite can survive as a recognizable synonym. Young sample the preferred forms of their actual parents with occasional copying errors. The inherited aptitude affects transmission rates. The sounds themselves are learned. A family can lose a term or carry it to a new settlement.

## Integration and checks

Use `init_creature` once for each founder or newborn. Pass parent dictionaries after resolving their IDs. When calling `speak`, set the speaker's visible state first. Supply the current local neighbors, the target position, tick and the world's seeded RNG. The module filters the spatial candidates, updates listener records and returns the number of correct interpretations. It owns no world state. All persistent vocabulary, evidence and reference records live on creature dictionaries. Save and restore them with the simulation.

From the repository root run:

```sh
godot --headless --script res://tests/speech.gd
```

The isolated fixture uses seed 123. At ticks 10, 60 and 110 it separates hearing a sound, seeing its use and subsequently acting on it. At tick 160 it checks listeners at 5 and 5.01 metres. Other trials force a false interpretation, let two separated groups converge internally, transfer a visitor between them, sample parental copying and compare the full learned state after serialization. Run the main simulation tests too when changing the call sites or decision priorities.
