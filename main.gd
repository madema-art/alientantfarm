extends Node3D

const World := preload("res://sim/world.gd")
const Terrain := preload("res://view/terrain.gd")
const SPEEDS := [0,1,2,5,10]
const NAMES := ["Nacre","Vesper","Lumen","Tethys","Mirage","Orison"]
const POWERS := ["Observe","Bloom","Eclipse","Chorus","Prism","Arrival"]
var prefs_path := "user://preferences.cfg"

var world := World.new()
var vault := preload("res://vault.gd").new()
var lens := preload("res://view/lens.gd").new()
var terrain := Terrain.new()
var settlements := preload("res://view/settlements.gd").new()
var fauna := preload("res://view/fauna.gd").new()
var sound := preload("res://audio/sound.gd").new()
var diagnostics := preload("res://diagnostics.gd").new()
var hud := preload("res://ui.gd").new()
var settings := ConfigFile.new()
var volumes := [0.65,0.80,0.75]
var slot := -1
var slots := []
var stars := []
var keepsakes := {}
var relative := 0
var relatives := []
var closing := false
var page := "title"
var section := 0
var scroll := 0
var pending := 0
var speed := 1
var previous_speed := 1
var power := 0
var clean := false
var controller := false
var previous_page := ""
var show_stats := false
var acc := 0.0
var save_timer := 0.0
var notice := ""
var notice_time := 0.0
var pulse := Vector2.ZERO
var pulse_age := 9.0
var last_event := -1
var ephemeral := false
var args := OS.get_cmdline_user_args()

func _ready() -> void:
	get_tree().auto_accept_quit = false
	ephemeral = "--smoke" in args or "--benchmark" in args or "--capture" in args
	if not ephemeral:
		settings.load(prefs_path)
		for i in 3:
			volumes[i] = settings.get_value("mix",str(i),volumes[i])
		if settings.get_value("display","fullscreen",OS.get_name()=="Windows"):
			_fullscreen(true)
	world.setup(72817)
	add_child(preload("res://view/atmosphere.gd").new())
	for node in [lens,terrain,settlements,fauna,sound,diagnostics]:
		add_child(node)
	sound.levels(volumes[0],volumes[1],volumes[2])
	lens.update_view(1.0,world,true,1.0)
	diagnostics.finished.connect(_exit_game)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud.game = self
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if "--benchmark" in args:
		slot = 0
		page = ""
		show_stats = true
		lens.director = true
		diagnostics.begin_benchmark()
	elif "--smoke" in args:
		_smoke()
	elif "--capture" in args:
		_capture()

func _fullscreen(enabled:bool) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if enabled else DisplayServer.WINDOW_MODE_WINDOWED)

func _notification(what:int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		action("quit")

func _toast(message:String, length:float=3.0) -> void:
	notice = message
	notice_time = length

func _save() -> bool:
	if slot < 0 or ephemeral:
		return true
	save_timer = 0.0
	if not vault.write(slot,{"world":world.dump(),"stars":stars,"keepsakes":keepsakes,"view":[lens.pivot,lens.yaw,lens.pitch,lens.target_distance,lens.subject,lens.settlement]}):
		_toast("Save failed   /   Check storage and try again",10)
		return false
	return true

func _slots() -> void:
	slots.clear()
	for i in NAMES.size():
		var file := vault.read(i)
		if file.is_empty():
			slots.append("Unavailable" if vault.occupied(i) else "")
		else:
			slots.append("%d living    /    %s" % [file.world.creatures.size(),stamp(file.world.tick)])

func stamp(tick:int) -> String:
	var sec := floori(tick*0.1)
	return "%02d:%02d:%02d" % [floori(sec/3600.0),floori(sec/60.0)%60,sec%60]

func _open(i:int, fresh:bool=false) -> void:
	if not _save():
		return
	var data := {} if fresh else vault.read(i)
	if not fresh and data.is_empty() and vault.occupied(i):
		_toast("Could not read this world. Its files have been preserved.")
		return
	slot = i
	lens.release()
	lens.pivot = Vector2.ZERO
	lens.pitch = 0.46
	lens.target_distance = 16
	lens.yaw = 0
	stars = []
	keepsakes = {}
	if data.is_empty():
		world.setup(randi_range(1,2147483646))
	else:
		world.restore(data.world)
		stars = data.stars
		keepsakes = data.get("keepsakes",{})
		var view:Array = data.view
		lens.pivot = view[0]
		lens.yaw = view[1]
		lens.pitch = view[2]
		lens.target_distance = view[3]
		lens.subject = view[4]
		if view.size()>5: lens.settlement = view[5]
	last_event = world.tick
	speed = 1
	acc = 0
	pulse_age = 9
	power = 0
	save_timer = 0
	settings.set_value("world","recent",slot)
	_persist()
	_page("")
	_toast("Welcome to "+NAMES[slot]+"     /     "+("Menu for controls" if controller else "Press ? for controls"),5)
	if data.is_empty():
		_save()

func _persist() -> void:
	if not ephemeral:
		settings.save(prefs_path)

func _page(next:String) -> void:
	previous_page = page
	page = next
	scroll = 0
	clean = false
	hud.reset_focus()

func _select(id:int) -> void:
	var c := world.find_creature(id)
	if c.is_empty():
		_toast("No longer living")
		return
	lens.director = false
	lens.follow(id)
	power = 0
	_page("")

func action(cmd:String) -> void:
	var parts := cmd.split(":")
	var arg := int(parts[1]) if parts.size()>1 else 0
	match parts[0]:
		"play": _open(settings.get_value("world","recent",0))
		"slots":
			if _save():
				_slots()
				_page("slots")
		"open": _open(arg)
		"new":
			pending = arg
			_page("confirm")
		"confirm": _open(pending,true)
		"branch":
			if vault.occupied(arg) or not _save(): return
			var old := slot
			slot = arg
			if _save():
				settings.set_value("world","recent",slot)
				_persist()
				_page("")
				_toast("Continuing in "+NAMES[slot]+"   /   "+NAMES[old]+" preserved")
			else:
				slot = old
		"family":
			relative = arg
			relatives.clear()
			for id in world.archive:
				if relative in world.archive[id].parents: relatives.append(id)
			_page("family")
		"menu","options","help","journal": _page(parts[0])
		"section":
			section = arg
			scroll = 0
			hud.reset_focus()
		"scroll":
			scroll = maxi(0,scroll+arg)
			hud.reset_focus()
		"back":
			match page:
				"": _page("menu")
				"title": pass
				"confirm": _page("slots")
				"family": _page("" if previous_page=="" else "journal")
				"help": _page("" if previous_page=="" else "menu")
				"menu","journal": _page("")
				_: _page("title" if slot < 0 else "menu")
		"resume": _page("")
		"save":
			if _save(): _toast("Saved   /   "+NAMES[slot])
		"quit":
			if _save(): _exit_game()
		"speed":
			speed = clampi(arg,0,SPEEDS.size()-1)
			if speed > 0: previous_speed = speed
		"pause": action("speed:%d" % (previous_speed if speed==0 else 0))
		"power":
			power = posmod(arg,POWERS.size())
			if power: lens.release()
		"select": _select(arg)
		"release": lens.release()
		"star":
			if arg in stars:
				stars.erase(arg)
				keepsakes.erase(arg)
				scroll = 0
				hud.reset_focus()
			elif stars.size() < 64:
				stars.append(arg)
				keepsakes[arg] = world.archive[arg]
			else:
				_toast("Collection full   /   Unpin a name first")
		"visit":
			for site in world.sites:
				if site.id==arg:
					lens.release()
					lens.pivot = site.pos
					lens.settlement = site.id
					lens.pitch = 0.42
					lens.target_distance = 10.2
					power = 0
					_page("")
					break
		"towns","voices":
			section = 3 if cmd=="towns" else 4
			_page("journal")
		"home": lens.overview()
		"director":
			lens.settlement = 0
			lens.director = not lens.director
			lens.cut_in = 0
			power = 0
		"hide":
			clean = not clean
			Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if clean else Input.MOUSE_MODE_VISIBLE
		"full":
			var enable := DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN
			_fullscreen(enable)
			settings.set_value("display","fullscreen",enable)
			_persist()
		"volume":
			var index := absi(arg)-1
			volumes[index] = clampf(volumes[index]+signi(arg)*0.05,0,1)
			sound.levels(volumes[0],volumes[1],volumes[2])
			settings.set_value("mix",str(index),volumes[index])
			_persist()

func cursor() -> Vector2:
	return hud.size * 0.5 if controller else hud.get_local_mouse_position()

func _touch() -> void:
	if power == 0:
		var id := lens.pick(cursor(),world.creatures)
		var focus := lens.site_at(cursor(),world.sites)
		if focus: action("visit:%d"%focus)
		elif id: _select(id)
		else: lens.release()
	else:
		var p := lens.ground(cursor())
		if p.is_finite():
			world.intervene(power-1,p)
			pulse = p
			pulse_age = 0
		else:
			_toast("Aim at the island")

func _input(e:InputEvent) -> void:
	var key:bool = e is InputEventKey and e.pressed and not e.echo
	var pad:bool = e is InputEventJoypadButton and e.pressed
	var mouse:bool = e is InputEventMouseButton and e.pressed
	if e is InputEventMouseMotion:
		controller = false
		if page == "":
			if e.button_mask & MOUSE_BUTTON_MASK_RIGHT: lens.orbit(e.relative*0.005)
			if e.button_mask & MOUSE_BUTTON_MASK_MIDDLE: lens.pan(-e.relative*0.001)
		return
	if not (pad or key or mouse):
		return
	controller = pad
	if key and e.keycode == KEY_F11:
		action("full")
		return
	if key and e.keycode == KEY_F3:
		show_stats = not show_stats
		return
	if clean:
		if mouse and e.button_index in [4,5]:
			lens.zoom(-0.14 if e.button_index==4 else 0.14)
		elif (key and e.keycode in [KEY_H,KEY_ESCAPE]) or (pad and e.button_index in [JOY_BUTTON_B,JOY_BUTTON_BACK]) or (mouse and e.button_index==1):
			action("hide")
		elif key and e.keycode == KEY_SPACE:
			action("pause")
		return
	if mouse:
		match e.button_index:
			MOUSE_BUTTON_LEFT:
				var cmd:String = hud.hit(e.position)
				if cmd: action(cmd)
				elif page=="" and not hud.blocked(e.position): _touch()
			MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
				if page=="": lens.zoom(-0.14 if e.button_index==4 else 0.14)
		return
	if page != "":
		if page=="journal" and ((key and e.keycode==KEY_TAB) or (pad and e.button_index==JOY_BUTTON_Y)):
			action("back")
		elif (key and e.keycode in [KEY_ESCAPE,KEY_BACKSPACE]) or (pad and e.button_index in [JOY_BUTTON_B,JOY_BUTTON_START]):
			action("back")
		elif (pad and e.button_index==JOY_BUTTON_A) or (key and e.keycode in [KEY_ENTER,KEY_SPACE]):
			hud.activate()
		elif (pad and e.button_index in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_LEFT]) or (key and e.keycode in [KEY_UP,KEY_LEFT]):
			hud.move_focus(-1)
		elif (pad and e.button_index in [JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_RIGHT]) or (key and e.keycode in [KEY_TAB,KEY_DOWN,KEY_RIGHT]):
			hud.move_focus(1)
		return
	if pad:
		match e.button_index:
			JOY_BUTTON_START: action("menu")
			JOY_BUTTON_BACK: action("hide")
			JOY_BUTTON_A: _touch()
			JOY_BUTTON_B:
				if power: action("power:0")
				else: action("release")
			JOY_BUTTON_X: action("pause")
			JOY_BUTTON_Y: action("journal")
			JOY_BUTTON_LEFT_STICK:
				if lens.subject: action("family:%d"%lens.subject)
			JOY_BUTTON_LEFT_SHOULDER: action("power:%d"%(power-1))
			JOY_BUTTON_RIGHT_SHOULDER: action("power:%d"%(power+1))
			JOY_BUTTON_DPAD_LEFT: action("speed:%d"%(speed-1))
			JOY_BUTTON_DPAD_RIGHT: action("speed:%d"%(speed+1))
			JOY_BUTTON_DPAD_UP: action("director")
			JOY_BUTTON_DPAD_DOWN: action("home")
			JOY_BUTTON_RIGHT_STICK:
				if lens.subject: action("star:%d"%lens.subject)
	else:
		match e.keycode:
			KEY_ESCAPE: action("menu")
			KEY_TAB: action("journal")
			KEY_V: action("towns")
			KEY_L:
				if lens.subject: action("family:%d"%lens.subject)
			KEY_SLASH,KEY_F1: action("help")
			KEY_SPACE: action("pause")
			KEY_H: action("hide")
			KEY_C: action("director")
			KEY_HOME: action("home")
			KEY_F5: action("save")
			KEY_F:
				if lens.subject: action("star:%d"%lens.subject)
			KEY_EQUAL,KEY_KP_ADD: action("speed:%d"%(speed+1))
			KEY_MINUS,KEY_KP_SUBTRACT: action("speed:%d"%(speed-1))
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6: action("power:%d"%(e.keycode-KEY_1))

func _axis(axis:JoyAxis) -> float:
	var devices := Input.get_connected_joypads()
	if devices.is_empty(): return 0
	var value := Input.get_joy_axis(devices[0],axis)
	if absf(value)<0.16: return 0
	controller = true
	return signf(value)*pow((absf(value)-0.16)/0.84,1.5)

func _motion(dt:float) -> void:
	var move := Vector2(_axis(JOY_AXIS_LEFT_X),_axis(JOY_AXIS_LEFT_Y))
	move.x += int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A))
	move.y += int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W))
	if move.length_squared()>0.0001: lens.pan(move.limit_length()*dt*0.72)
	var turn := Vector2(_axis(JOY_AXIS_RIGHT_X),_axis(JOY_AXIS_RIGHT_Y))
	turn.x += int(Input.is_key_pressed(KEY_E))-int(Input.is_key_pressed(KEY_Q))
	turn.y += int(Input.is_key_pressed(KEY_DOWN))-int(Input.is_key_pressed(KEY_UP))
	if turn.length_squared()>0.0001: lens.orbit(turn*dt*1.65)
	var zoom := _axis(JOY_AXIS_TRIGGER_LEFT)-_axis(JOY_AXIS_TRIGGER_RIGHT)
	if zoom: lens.zoom(zoom*dt*1.7)

func _process(delta:float) -> void:
	var dt := minf(delta,0.25)
	if page == "": _motion(dt)
	var rate:int = 1 if slot<0 else (SPEEDS[speed] if page=="" else 0)
	if closing: rate = 0
	acc += dt * rate
	var before := Time.get_ticks_usec()
	var steps := 0
	while acc >= 0.1 and steps < 25:
		world.step()
		acc -= 0.1
		steps += 1
	var elapsed := Time.get_ticks_usec()-before
	var alpha := clampf(acc*10,0,1)
	var clock := (world.tick+alpha)*0.1
	if slot>=0 and lens.subject and world.find_creature(lens.subject).is_empty():
		_toast(creature_name(lens.subject)+" has passed into memory")
		lens.subject = 0
	for id in stars:
		if world.archive.has(id): keepsakes[id] = world.archive[id]
	if lens.settlement:
		var occupied := false
		for site in world.sites:
			if site.id==lens.settlement:
				occupied = true
				break
		if not occupied: lens.settlement = 0
	if page=="" or slot<0:
		lens.update_view(dt,world,slot<0,alpha)
	terrain.sync(world.plants,clock,world.climate)
	settlements.sync(world.sites,clock,lens)
	fauna.sync(world.creatures,alpha,clock,lens)
	sound.sync(world.creatures,clock,world.climate,lens)
	diagnostics.sample(delta,world.creatures.size(),steps,elapsed)
	notice_time -= delta
	pulse_age += dt
	if slot>=0 and page=="":
		save_timer += delta
		if save_timer >= 90: _save()
		if world.events and world.events.back().tick > last_event:
			last_event = world.events.back().tick
			if notice_time <= 0:
				_toast(world.events.back().text,3.6)
	hud.queue_redraw()

func creature_name(id:int) -> String:
	return world.archive.get(id,keepsakes.get(id,{})).get("name","Unknown")

func _exit_game(code:int=0) -> void:
	if closing: return
	closing = true
	sound.shutdown()
	await get_tree().create_timer(0.16).timeout
	get_tree().quit(code)

func _smoke() -> void:
	await get_tree().process_frame
	var ok := world.creatures.size()>0 and hud.buttons.size()>0
	slot = 0
	for panel in ["","journal","menu","options","help"]:
		_page(panel)
		await get_tree().process_frame
	for i in 6:
		action("power:%d"%i)
		await get_tree().process_frame
	var id:int = world.creatures.front().id
	_select(id)
	action("star:%d"%id)
	await get_tree().process_frame
	action("family:%d"%id)
	await get_tree().process_frame
	action("back")
	action("journal")
	for i in 5:
		action("section:%d"%i)
		await get_tree().process_frame
	_page("")
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	_input(key)
	ok = ok and speed==0 and id in stars
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_X
	button.pressed = true
	_input(button)
	ok = ok and speed==1
	_page("slots")
	slots = ["", "Test", "", "", "", ""]
	await get_tree().process_frame
	action("new:1")
	await get_tree().process_frame
	ok = ok and page=="confirm" and hud.buttons.size()==2
	print("Smoke checks passed" if ok else "Smoke checks failed")
	_exit_game(0 if ok else 1)

func _capture() -> void:
	for frame in ["title","hud","close","island","history","menu","family","village","overview","towns","voices","speaker","carrier"]:
		match frame:
			"hud":
				slot = 0
				page = ""
				lens.pitch = 0.45
				lens.target_distance = 14
			"close": _select(world.creatures[0].id)
			"island": lens.overview()
			"history": action("journal")
			"menu": action("menu")
			"family": action("family:1")
			"village":
				world.setup(123)
				for i in 3000: world.step()
				speed = 0
				var town:Dictionary = world.sites[0]
				for site in world.sites:
					if site.level>town.level: town = site
				action("visit:%d"%town.id)
				notice_time = 0
				last_event = world.tick
			"overview": lens.overview()
			"towns","voices": action(frame)
			"carrier":
				for i in 35:
					var found := false
					for c in world.creatures:
						if c.state=="carrying":
							_select(c.id)
							lens.yaw = atan2(-c.vel.x,-c.vel.y)+0.52
							lens.target_distance = 3.2
							found = true
							break
					if found: break
					world.step()
			"speaker":
				for c in world.creatures:
					if c.said and world.tick-c.spoke<18:
						_select(c.id)
						break
		lens.update_view(1,world,slot<0,1)
		for i in 3: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_cache_dir().path_join(frame+".png"))
	_exit_game()
