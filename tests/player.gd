extends SceneTree
var game
var scratch := ""

func _initialize():
	run.call_deferred()

func click(cmd):
	await process_frame
	await process_frame
	for entry in game.hud.buttons:
		if entry.cmd==cmd:
			var click_event=InputEventMouseButton.new()
			click_event.button_index=MOUSE_BUTTON_LEFT
			click_event.position=entry.box.get_center()
			click_event.pressed=true
			game._input(click_event)
			return
	printerr("Missing button ",cmd)
	quit(2)

func run():
	game=load("res://main.tscn").instantiate()
	scratch = OS.get_cache_dir().path_join("aaf-play-%s-%s"%[OS.get_process_id(),Time.get_ticks_usec()])
	if DirAccess.make_dir_recursive_absolute(scratch)!=OK:
		quit(2)
		return
	game.vault.root = scratch
	game.prefs_path = scratch.path_join("preferences.cfg")
	root.add_child(game)
	await click("play")
	assert(game.slot==0)
	assert(game.page=="")
	await click("speed:0")
	assert(game.speed==0)
	game.action("select:1")
	await click("star:1")
	assert(1 in game.stars)
	await click("menu")
	await click("slots")
	await click("branch:1")
	assert(game.slot==1)
	assert(game.vault.read(0).world==game.vault.read(1).world)
	assert(game.vault.read(1).keepsakes[1].name==game.world.creatures[0].name)
	game.world.intervene(4,Vector2.ZERO)
	await click("menu")
	await click("slots")
	await click("open:0")
	assert(game.slot==0)
	assert(game.stars==[1])
	assert(game.world.creatures.size()==72)
	assert(game.vault.read(1).world.creatures.size()==78)
	assert(game.lens.subject==1)
	await click("family:1")
	assert(game.page=="family")
	await click("back")
	await click("menu")
	await click("options")
	await click("volume:-1")
	assert(game.volumes[0]<0.65)
	await click("back")
	await click("resume")
	await click("hide")
	assert(game.clean)
	game.action("hide")
	game.action("speed:0")
	game.world.setup(123)
	for i in 200: game.world.step()
	await click("towns")
	assert(game.section==3)
	await click("visit:1")
	assert(game.lens.settlement==1 and not game.lens.subject)
	await click("voices")
	assert(game.section==4)
	await click("scroll:6")
	assert(game.scroll==6)
	await click("back")
	assert(game.page=="")
	game.action("quit")
	assert(FileAccess.file_exists(game.prefs_path))
	print("Mouse navigation, two independent worlds, lineage, preferences, save/load passed")

func _finalize():
	if scratch and DirAccess.dir_exists_absolute(scratch):
		for file in DirAccess.get_files_at(scratch):
			DirAccess.remove_absolute(scratch.path_join(file))
		DirAccess.remove_absolute(scratch)
