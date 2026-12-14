extends Node
## Timing observer. No simulation state or clock changes.
signal finished(code:int)

const INTERVAL_US := 1_000_000
const DURATION_US := 60 * INTERVAL_US

var _view: RID
var _measuring := false
var _overlay_until := 0
var _csv: FileAccess
var _start := 0
var _last := 0
var _window := 0
var _frames := PackedFloat32Array()
var _window_frames := 0
var _steps := 0
var _total_steps := 0
var _sim := 0
var _cpu := 0.0
var _gpu := 0.0
var _cpu_samples := 0
var _gpu_samples := 0
var _display: Array[String] = ["Sampling...", "", "", "", ""]


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		_view = get_viewport().get_viewport_rid()


func _measure(enabled: bool) -> void:
	if _view.is_valid() and _measuring != enabled:
		RenderingServer.viewport_set_measure_render_time(_view, enabled)
		_measuring = enabled


func _exit_tree() -> void:
	_measure(false)


func begin_benchmark() -> void:
	if _csv:
		return
	var stamp := Time.get_datetime_string_from_system(true).replace(":", "-")
	_csv = FileAccess.open("user://benchmark-%sZ.csv" % stamp, FileAccess.WRITE)
	if not _csv:
		push_error("Cannot open benchmark CSV: %s" % error_string(FileAccess.get_open_error()))
		finished.emit(1)
		return
	_csv.store_csv_line(["elapsed_s", "width", "height", "population", "frames", "fps",
		"frame_ms", "viewport_cpu_ms", "viewport_gpu_ms", "steps_s", "sim_ms_step",
		"engine_mib", "video_mib", "system_available_mib", "draw_calls"])
	print("Recording benchmark: ", _csv.get_path_absolute())
	_last = 0
	_reset_window()
	_measure(true)


func _reset_window() -> void:
	_window_frames = 0
	_steps = 0
	_sim = 0
	_cpu = 0.0
	_gpu = 0.0
	_cpu_samples = 0
	_gpu_samples = 0


func lines() -> Array[String]:
	_overlay_until = Time.get_ticks_usec() + 2 * INTERVAL_US
	return _display


func sample(_delta: float, population: int, steps: int, sim_usec: int) -> void:
	# Use monotonic time. Engine delta can be clamped during stalls.
	var now := Time.get_ticks_usec()
	if not _csv and now >= _overlay_until:
		if _last:
			_measure(false)
			_reset_window()
			_last = 0
		return
	if not _last:
		_measure(true)
		_start = now
		_last = now
		_window = now
		return
	if _csv:
		_frames.append((now - _last) / 1000.0)
		_total_steps += steps
	_last = now
	_window_frames += 1
	_steps += steps
	_sim += sim_usec
	if _measuring:
		var cpu := RenderingServer.viewport_get_measured_render_time_cpu(_view)
		var gpu := RenderingServer.viewport_get_measured_render_time_gpu(_view)
		if is_finite(cpu) and cpu > 0.0:
			_cpu += cpu
			_cpu_samples += 1
		if is_finite(gpu) and gpu > 0.0:
			_gpu += gpu
			_gpu_samples += 1
	var complete := _csv != null and now - _start >= DURATION_US
	if complete or now - _window >= INTERVAL_US:
		_report(now, population)
		_window = now
		_reset_window()
	if complete:
		_finish(now - _start)


func _mean(total: float, count: int) -> String:
	return "%.3f" % (total / count) if count else "n/a"


func _mib(bytes: float) -> String:
	return "%.1f" % (bytes / 1048576.0) if bytes > 0 else "n/a"


func _report(now: int, population: int) -> void:
	# ViewportTexture.get_size applies the canvas stretch a second time in 4.7.2.
	var size := get_window().size
	var seconds := (now - _window) / 1e6
	var fps := _window_frames / seconds
	var steps_s := _steps / seconds
	var cpu := _mean(_cpu, _cpu_samples)
	var gpu := _mean(_gpu, _gpu_samples)
	var sim := _mean(_sim / 1000.0, _steps)
	var mem := _mib(OS.get_static_memory_usage()) if OS.is_debug_build() else "n/a"
	var video := _mib(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
	var available := _mib(OS.get_memory_info().get("available", -1))
	var calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	_display = [
		"%dx%d   %.1f fps   %.2f ms" % [size.x, size.y, fps, 1000.0 / fps],
		"Render ms   CPU %s   GPU %s" % [cpu, gpu],
		"%d lives   %.1f steps/s   %s ms/step" % [population, steps_s, sim],
		"MiB   Engine %s   Video %s" % [mem, video],
		"Available %s MiB   %d draws" % [available, calls],
	]
	if _csv:
		_csv.store_csv_line(["%.4f" % ((now - _start) / 1e6), str(int(size.x)),
			str(int(size.y)), str(population), str(_window_frames), "%.3f" % fps,
			"%.3f" % (1000.0 / fps), cpu, gpu, "%.3f" % steps_s, sim, mem, video,
			available, str(calls)])
		_csv.flush()
		if _csv.get_error() != OK:
			push_error("Benchmark CSV write failed")
			finished.emit(1)


func _finish(duration: int) -> void:
	_csv.close()
	_frames.sort()
	var n := _frames.size()
	print("Benchmark %.2fs | %d frames | %.2f fps | p95 %.2f ms | p99 %.2f ms | %.2f steps/s" % [
		duration / 1e6, n, n * 1e6 / duration, _frames[ceili(n * 0.95) - 1],
		_frames[ceili(n * 0.99) - 1], _total_steps * 1e6 / duration])
	print("CSV: ", _csv.get_path_absolute())
	_csv = null
	finished.emit(0)
