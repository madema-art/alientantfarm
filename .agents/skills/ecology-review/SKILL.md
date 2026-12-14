---
name: ecology-review
description: Check selection, generational turnover, deterministic replay and bounded state after a simulation change.
---
Use Godot 4.7.2 from the project root. Read docs/ecology.md. Run bash distribution/test.sh before and after the change. Preserve seed 123 as a comparable baseline. Run godot --headless --script res://tests/run.gd -- --soak and compare survivors, peak population, generations, file size and throughput. Inspect failures in the first divergent step. Add targeted cases with exact step numbers and intervention positions. Treat extinction as a possible outcome. Do not seed replacements to make tests pass. Keep old save fixtures with the schema version when adding migrations.
