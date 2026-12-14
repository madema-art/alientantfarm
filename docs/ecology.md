# Ecology and simulation tests

This engineering note contains gameplay details.

## Design influences

The design borrows questions from artificial life. Can small differences in locomotion change which families persist? Can the same inherited tendencies give different results after a creature has learned where to eat? Can a flourishing population consume its own advantage?

* The [Wolf Sheep Predation model](https://github.com/NetLogo/models/blob/master/Sample%20Models/Biology/Wolf%20Sheep%20Predation.nlogox) shows how resource renewal and mortality can sustain fluctuations or cause extinction. Our plants store a continuously divisible stock with different thermal responses. A failed season can favor a different diet.
* [Wolf Sheep Stride Inheritance](https://github.com/NetLogo/models/blob/master/Sample%20Models/Biology/Evolution/Wolf%20Sheep%20Stride%20Inheritance.nlogox) puts inherited locomotion under selection. We couple size and agility to energy costs. Faster travel has an immediate benefit but consumes more of the energy required to reproduce.
* [Flocking](https://github.com/NetLogo/models/blob/master/Sample%20Models/Biology/Flocking.nlogox) and [Reynolds' 1987 work](https://doi.org/10.1145/37401.37406) illustrate coordinated group motion with local rules. Here short-range separation competes with attraction to specific familiar individuals. Young depend on a parental lead and may inherit a useful feeding location.
* The sandbox borrows the pleasure of reading individual lives from Creatures, the visibility of change from Spore and the freedom to leave an experiment running from WorldBox. Interventions change local conditions, taking inspiration from indirect influence in Black & White and the ecological feedback in Ecosystem.

All game code and tuning were written for this project. The cited models serve as conceptual references only. This is an invented ecology with compressed lifetimes and abstract energy units.

## First Light baseline and runtime contract

The caller owns timing and advances `sim/world.gd` by discrete 100 ms steps. Movement, metabolic cost, aging and the death pass run every step. Decisions run at 2 Hz per individual, staggered by permanent ID. Plant renewal runs at 1 Hz. A regular grid of 5 m squares limits searches to adjacent buckets. The flora grid is static. Each step rebuilds the mobile index with live references and resolves consumption in stable array order. This ordering can give earlier actors priority at a contested food source. Births append after the step has captured the previous population count. Newborns first act on a subsequent step.

Rendering and audio may inspect the live dictionaries but must never mutate them. Queue player actions at a specific tick when testing reproducibility. Save only after a complete step. A restored world rebuilds the derived lookup tables and restores its private RNG state. For equal seeds and inputs, regression tests compare all persistent state within a single engine build. Different engine versions, processor architectures or floating-point implementations may diverge over time.

The six loci encode pigmentation, mass, agility, sociality, diet and temperature preference. Each newborn inherits one sampled parental value per locus with continuous perturbation. Pigmentation affects mate choice. Diet determines how much nourishment an individual can extract, whether travel between plants improves regrowth and whether it can raid nearby individuals. Thermal mismatch increases metabolic losses. Experience shifts food preference and the last successful feeding site can influence a return trip. An established bond can affect mating, movement and emergency transfers of food. These are individual rules, with no target population, guaranteed recovery or assigned evolutionary endpoint.

The model intentionally bounds resource use. A 400-individual ceiling protects against repeated introductions. Ancestry retains the most recent 4,096 IDs plus any older survivors. Treat a missing ancestral ID as an expired record. IDs are never reused in a world. Display names can recur. The journal keeps 160 entries and population trends cover 360 samples at ten-second intervals. Birth and death counters persist across the entire run. Introduced founders count toward population separately from births.

## Regression protocol

Run from the repository root with Godot 4.7.2.

```sh
godot --headless --script res://tests/run.gd
godot --headless --script res://tests/run.gd -- --soak
```

The first command compares trajectories before and after real file operations, checks independent worlds, corrupts a scratch save to require backup recovery, exercises each intervention and validates population, resource, behavior and heredity invariants. It uses a fresh test directory inside Godot user data and leaves player slots untouched. The second adds 90,000 steps, or 2½ hours of simulated time. Inspect the full process log for script errors alongside exit status.

For tuning, keep the same starting seeds and compare trajectories. A single final count can hide a near collapse. Check per-locus means and diet distribution, the lowest population, turnover, frequency of contacts, long dry spells and several generation changes. Avoid tuning every seed to the same outcome. The regression seed should persist through the soak, while an experimental world can go extinct.

### Reference observations

Godot 4.7.2 headless, Linux. At 30,000 steps without interventions, seeds 123, 432 and 993 had respectively 167, 179 and 167 living individuals. Their deepest surviving generations were 52, 52 and 49. In the first tuning pass frequent raids overwhelmed most other strategies. Reducing transfer efficiency, limiting repeat raids and reducing the food gained by raiders from plants allowed more diverse trajectories. These are sample outcomes, not acceptance criteria for other seeds.

The extended seed 432 run reached 90,000 ticks with a peak population of 197, a final population of 164, 7,645 births, 7,553 deaths and surviving generation 147. The serialized world payload occupied 1,228,604 bytes after archive rollover. Simulation throughput averaged 782 ticks per second while other cloud work was running. This measures simulation only, with no rendering or Windows performance implication.

## Kinship 0.2

The six original loci are joined by two inherited aptitudes. Craft changes fibre collection, building efficiency and fin reach. Speech changes learning, transmission and the appearance of the antennae. Both carry a metabolic cost. Learned vocabulary and practiced skill remain distinct from these loci. See [local vocabularies](language.md) for how a community develops shared associations.

Each bite yields a limited amount of fibre. Builders carry that material, move to a court, spend energy and gain practice. A shared work word raises the effective contribution. The court retains craft knowledge that can teach later builders. Shelter reduces the effect of extreme temperatures. Gardens improve nearby food renewal. The tallest structures require maintenance, especially at the thermal extremes. An abandoned settlement can disappear.

A settlement with enough nearby inhabitants can send a scout toward food. A pioneer has to arrive with material. Nearby listeners who recognize the expedition call can follow. The new court records its settlement of origin and can draw on a surplus there. Shared terminology makes handoffs less wasteful. Time and resource constraints make growth uneven. The simulated island supports at most 18 concurrent sites. No progression occurs in a world that has lost every inhabitant.

On the final headless seed 123 run at 3,000 ticks, 88 individuals were alive at generation eight. Eighteen sites were present at four different stages. A total of 1,708 calls yielded 5,719 correct listener interpretations. In separate seed 123, 432, 993 and 72817 trials all four worlds reached the site cap by tick 8,000. Mature populations can fill the entire island, with further play focused on turnover and adaptation. The 90,000-tick seed 432 run reached generation 151 with 181 alive, a peak of 205 and a 1,477,044-byte world payload. These are comparison points for this engine build.

The regression suite includes isolated vocabulary and construction checks, UI navigation, a binary snapshot round trip during expansion, and v1 migration. For future simulation changes run the soak separately with the command above.
