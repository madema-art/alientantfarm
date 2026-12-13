extends SceneTree
## Use a graphical driver. Compare physical readback against the benchmark overlay.
func _initialize() -> void:
	_measure.call_deferred()

func _measure() -> void:
	var recorder := preload("res://diagnostics.gd").new()
	root.add_child(recorder)
	await RenderingServer.frame_post_draw
	var pixels := root.get_texture().get_image().get_size()
	recorder._window = Time.get_ticks_usec()-1000000
	recorder._window_frames = 1
	recorder._report(Time.get_ticks_usec(),72)
	var row:String = recorder.lines()[0]
	print("Readback ",pixels," | ",row)
	quit(0 if row.begins_with("%dx%d "%[pixels.x,pixels.y]) else 1)
