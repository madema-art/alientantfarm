# Measuring performance

Press **F3** in play for a readout refreshed every second. Toggle it off after testing. Viewport timestamp collection stops after two seconds without overlay activity, unless recording. Measurements have a cost.

For a 60-second recording from the default Windows installation, set the desktop to 3840 × 2160, close the game, then run in PowerShell:

```powershell
$game = 'D:\Alien Ant Farm\AlienAntFarm.exe'
Start-Process -FilePath $game -ArgumentList '--fullscreen','--','--benchmark' -Wait
$folder = Join-Path $env:APPDATA 'Godot\app_userdata\Alien Ant Farm'
Get-ChildItem -LiteralPath $folder -Filter 'benchmark-*.csv' | Sort-Object LastWriteTime -Descending | Select-Object -First 1
```

From the repository use `godot --path . --fullscreen -- --benchmark` for development. The standalone `--` before the user flag is required. The game writes a UTC-stamped CSV under `user://`, prints a summary including 95th and 99th percentile frame times and exits. On Windows look in `logs\godot.log` under the same folder for printed output.

Confirm the **width and height in the CSV** before calling a run 4K. Each row covers roughly one real second, with a possible shorter final interval. For comparisons, keep camera path, starting population, speed, hardware, driver, power mode, VSync and display settings the same. Compare several runs including a repeat after shaders have warmed. Record the release version and adapter alongside the CSV.

* Frame time includes stalls and any frame cap. Average FPS across the run is total frames divided by final elapsed seconds. Evaluate the 16.67 ms budget for 60 Hz alongside high-percentile frame times, which expose stutters.
* Viewport CPU and GPU times are the renderer's timestamp averages, potentially delayed several frames. They exclude simulation, and may overlap. Avoid summing them. Unsupported counters appear as `n/a`. Software drivers may report GPU timestamps for software work. Neither these nor headless runs establish hardware performance.
* Steps/s counts completed simulation steps per wall second. Simulation ms/step divides measured simulation work by completed steps. Paused windows with no steps show `n/a` there. Population and draw calls are sampled at the interval end.
* Memory is in MiB. Godot static allocations are debug-only. Video memory is an engine estimate. System available memory includes swap where reported by the OS. For process working set in release builds, use Windows Task Manager during the run.

To check the resolution readout after viewport changes, use a graphical session and run `godot --audio-driver Dummy --resolution 3840x2160 --script res://tests/pixels.gd`. This reads one frame back from the driver and compares its dimensions with the diagnostic line. It uses a synthetic interval and does not test performance.
