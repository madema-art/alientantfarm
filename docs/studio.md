# Kinship engineering notes

## Runtime

The root scene composes a simulation, presentation, input mapping and a save vault. Only the simulation owns biological time. Each render advances up to 25 steps from at most 250 ms of wall time multiplied by the selected rate. A long suspend slows the world instead of accumulating an unbounded backlog. The camera and renderer sample interpolated motion. Menus freeze play while the soundscape continues. Audio synthesis uses a short-lived worker to generate reusable samples. Scene objects and playback stay on the main thread.

Terrain uses a shared analytic height function. All worlds share the same geographic relief. Their populations and resource distributions vary with seed. Individual movement runs on the tangent plane with a circular coastal constraint. The view batches bodies by inherited morphology and distance. It tiers shape detail independently of simulation and drives animation from behavior. An additional instanced contact pass grounds silhouettes. Vegetation, water and sky have separate shaders. Measure the cost of the grass and shadow passes before increasing density.

World files in Godot user data start with AAFW, a little-endian 32-bit schema version and a SHA-256 digest of a Godot Variant payload. Version 1 includes simulation RNG state, ancestry, history, selected view and pins. Object instantiation is disabled during decoding. The digest detects corruption and is not an authenticity guarantee. Treat saves as local user data. The vault verifies a temporary write, rotates the prior readable file and replaces it. On load it falls back to the backup if the primary is unreadable. New schemas should validate and migrate old payloads in memory before writing, preserving an original backup. There is no legacy format preceding version 1. Settings live in a separate ConfigFile.

## Version 2 migration

The vault accepts versions 1 and 2 and writes version 2. On first load the simulation assigns the extra aptitudes from an independent seeded generator. Historical samples retain their original traits. New community and vocabulary records start empty. The normal save path preserves a separate .aaf.v1 file if a valid old slot or backup is present and no such file exists. Keep that file separate from the normal .bak rotation. A version 1 build cannot read the new format.

The compressed fixture in tests/fixtures was written by First Light commit 7358c2d at tick 400 of seed 3141, with a pinned founder and a camera target. It contains no player data. The migration check verifies identity, the original genes, RNG continuity across a second save, slot restoration and the two backup paths.

## Workstreams

The art review, ecology review and release check skills live under .agents/skills. Creative direction owns the palette and observation experience. Simulation work owns scientific references, deterministic decisions and population tests. Creature and environment work share scale, ground coordinates and the clock. Audio consumes read-only life state. QA reviews both a newly seeded world and one that has been running for many generations. Release engineering checks a fresh install and an in-place upgrade. No agent needs an external model service.

## Priorities

1. Validate native 4K on the target PC, tune the worst render pass, measure overnight memory and input latency, and check an actual Xbox controller and audio device. Use the benchmark CSV and log the hardware and driver. Verify a real release update after a reviewed release exists.
2. Improve crowded close-up visibility, add input remapping, UI scale and contrast controls, and compare camera motion at high time multipliers. Expand coverage of changed resolutions and save interruptions.
3. Compare more independent seeds and long-term lineages before widening the habitat or increasing density. Profile spatial queries first. Only introduce worker parallelism with a deterministic merge and replay coverage.
4. Extend terrain variation, inherited morphology and long-term historical summaries. Preserve existing worlds through fixture-tested migrations. Evaluate authored audio layers and synchronized animations against the existing procedural baseline.
