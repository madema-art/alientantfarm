extends Control

const INK := Color("071825")
const GLASS := Color("081b2af1")
const EDGE := Color("95d6d64a")
const SEA := Color("87efd9")
const PAPER := Color("fff5df")
const GOLD := Color("ffd794")
const SOFT := Color("afc9d1")
const TRAITS := ["Pigment","Size","Agility","Social","Diet","Heat","Craft","Speech"]
const TOPICS := ["Food","Danger","Build","Settle"]
const HINTS := ["Follow a life","Feed the land","Cast a cold shadow","Draw voices together","Disturb inheritance","Welcome new life"]
const ICON := preload("res://art/icon.png")
var body := FontVariation.new()
var display := FontVariation.new()
var game
var buttons := []
var covers := []
var choice := 0
var keyboard := false
var styles := {}

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	body.base_font = preload("res://art/Manrope.ttf")
	body.variation_opentype = {0x77676874:570}
	display.base_font = preload("res://art/Cormorant.ttf")
	display.variation_opentype = {0x77676874:540}

func reset_focus() -> void:
	choice = 0
	buttons.clear()
	keyboard = game.controller
	queue_redraw()

func move_focus(direction:int) -> void:
	if buttons:
		choice = posmod(choice+direction,buttons.size())
		keyboard = true

func activate() -> void:
	if buttons:
		game.action(buttons[choice%buttons.size()].cmd)

func hit(p:Vector2) -> String:
	for b in buttons:
		if b.box.has_point(p): return b.cmd
	return ""

func blocked(p:Vector2) -> bool:
	for rect in covers:
		if rect.has_point(p): return true
	return false

func _text(x:float,y:float,s:String,px:int=19,color:Color=PAPER,width:float=-1,serif:bool=false) -> void:
	draw_string(display if serif else body,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_CENTER if width>0 else HORIZONTAL_ALIGNMENT_LEFT,width,px,color)

func _box(r:Rect2,fill:Color=GLASS,border:Color=EDGE,radius:int=19) -> void:
	var key := [fill,border,radius]
	if not styles.has(key):
		var style := StyleBoxFlat.new()
		style.bg_color = fill
		style.border_color = border
		style.set_border_width_all(1)
		style.set_corner_radius_all(radius)
		styles[key] = style
	draw_style_box(styles[key],r)

func _panel(r:Rect2) -> void:
	covers.append(r)
	_box(r)

func _button(x:float,y:float,w:float,label:String,cmd:String,selected:bool=false,h:float=44) -> void:
	var r := Rect2(x,y,w,h)
	var hot:bool = (game.page!="" and (keyboard or game.controller) and choice==buttons.size()) or (not game.controller and r.has_point(get_local_mouse_position()))
	buttons.append({"box":r,"cmd":cmd})
	_box(r,SEA if selected else (Color("204756") if hot else Color("102939ed")),GOLD if hot else (SEA if selected else EDGE),mini(22,int(h/2)))
	_text(x,y+h*0.5+6,label,18,INK if selected else (GOLD if hot else PAPER),w)

func _bar(x:float,y:float,w:float,value:float,color:Color=SEA) -> void:
	draw_line(Vector2(x,y),Vector2(x+w,y),EDGE,5,true)
	draw_line(Vector2(x,y),Vector2(x+w*value,y),color,5,true)

func _draw() -> void:
	buttons.clear()
	covers.clear()
	if game.clean: return
	if game.page=="title":
		_title()
	elif game.page=="":
		_play()
	else:
		draw_rect(Rect2(Vector2.ZERO,size),Color("0211229a"))
		_menu()
	if game.show_stats:
		var x := size.x-500
		_box(Rect2(x,117,472,172))
		var y := 149
		for line in game.diagnostics.lines():
			_text(x+20,y,line,16)
			y += 28
	if game.notice_time>0 and game.page!="title":
		var w := body.get_string_size(game.notice,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+52
		var y :float = 100 if game.page=="" else size.y-80
		_box(Rect2((size.x-w)*0.5,y,w,44))
		_text((size.x-w)*0.5,y+29,game.notice,18,GOLD,w)

func _title() -> void:
	var x := size.x*0.237
	var y := size.y*0.49
	var span := x*2+345
	draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(span,0),Vector2(span,size.y),Vector2(0,size.y)]),PackedColorArray([Color("021120ff"),Color("02112000"),Color("02112000"),Color("021120ff")]))
	draw_rect(Rect2(Vector2.ZERO,size),Color("06132630"))
	draw_texture_rect(ICON,Rect2(x-48,y-311,96,96),false)
	_text(x-360,y-108,"A L I E N",96,PAPER,720,true)
	_text(x-360,y-17,"ANT FARM",109,PAPER,720,true)
	draw_line(Vector2(x-152,y+23),Vector2(x-14,y+23),GOLD,1.4,true)
	draw_line(Vector2(x+14,y+23),Vector2(x+152,y+23),GOLD,1.4,true)
	_diamond(Vector2(x,y+23),5,GOLD)
	_button(x-157,y+71,314,"Continue" if game.settings.has_section_key("world","recent") else "Enter the world","play",true,54)
	_button(x-157,y+137,314,"Worlds","slots",false,49)
	_button(x-157,y+198,314,"Settings","options",false,49)
	_button(x-157,y+259,314,"Exit","quit",false,49)
	_text(34,size.y-28,"K I N S H I P      /      0.2.1",14,SOFT)

func _diamond(p:Vector2,r:float,c:Color) -> void:
	draw_colored_polygon(PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r,p+Vector2.DOWN*r,p+Vector2.LEFT*r]),c)

func _glyph(center:Vector2,kind:int,tint:Color) -> void:
	match kind:
		0:
			for sign_y in [-1,1]:
				draw_arc(center+Vector2(0,sign_y*12),22,sign_y*-PI*0.5-0.97,sign_y*-PI*0.5+0.97,24,tint,2,true)
			draw_circle(center,5,tint)
		1:
			for i in 6:
				draw_circle(center+Vector2.from_angle(i*PI/3)*10,6,tint,false,1.8,true)
			draw_circle(center,3,tint)
		2:
			draw_arc(center,16,0.68,5.6,40,tint,2,true)
			draw_arc(center+Vector2(12,0),10,1.56,4.72,30,tint,2,true)
		3:
			_diamond(center,4,tint)
			for i in [10,17]:
				for j in [0,PI]: draw_arc(center,i,j-0.86,j+0.86,20,tint,2,true)
		4:
			for i in 3:
				var a := Vector2.from_angle(i*TAU/3-PI/2)*18
				var b := a.rotated(TAU/3)
				draw_line(center+a,center+b,tint,2,true)
				draw_line(center+a,center,tint,1.6,true)
		5:
			draw_circle(center,15,tint,false,1.6,true)
			for i in 3: _diamond(center+Vector2.from_angle(i*TAU/3-PI/2)*7,4,tint)

func _play() -> void:
	var w:float = size.x
	var h:float = size.y
	var sim = game.world
	var lens = game.lens
	var c:Dictionary = sim.find_creature(lens.subject)
	if game.power and game.pulse_age<1.3:
		_ring(game.pulse,game.pulse_age*3.8,Color(SEA,1-game.pulse_age/1.3))
	if game.power and game.cursor().y < h-120:
		var aim:Vector2 = lens.ground(game.cursor())
		if aim.is_finite(): _ring(aim,4,Color(GOLD,0.76))
	elif game.controller:
		draw_circle(size*0.5,7,PAPER,false,2,true)
	if c:
		var p:Vector2 = lens.screen_point(c.pos,1.65)
		if p.is_finite(): _diamond(p,6,GOLD)
	_panel(Rect2(28,26,375,68))
	draw_texture_rect(ICON,Rect2(44,37,46,46),false)
	_text(105,71,game.NAMES[game.slot],35,PAPER,-1,true)
	_text(265,54,"%d  living"%sim.creatures.size(),17,SEA)
	_text(265,78,game.stamp(sim.tick),16,SOFT)
	for i in 5:
		_button(w-479+i*68,34,62,["II","1×","2×","5×","10×"][i],"speed:%d"%i,game.speed==i)
	_button(w-127,34,99,"Menu","menu")
	if c:
		_detail(c)
	elif lens.settlement:
		for s in sim.sites:
			if s.id==lens.settlement:
				_settlement(s)
				break
	if sim.sites:
		_button(412,37,154,"%d towns"%sim.sites.size() if sim.sites.size()!=1 else "1 town","towns")
	_speech(sim,lens,c)
	_button(28,h-77,122,"Journal","journal")
	_button(160,h-77,136,"Cinema","director",lens.director)
	_button(w-277,h-77,123,"Overview","home")
	_button(w-144,h-77,116,"Hide UI","hide")
	var x := w*0.5-318
	_panel(Rect2(x,h-119,636,99))
	for i in 6:
		var r := Rect2(x+9+i*104,h-111,98,83)
		var hot :bool = r.has_point(get_local_mouse_position()) and not game.controller
		var active:bool = i==game.power
		buttons.append({"box":r,"cmd":"power:%d"%i})
		var color := INK if active else (GOLD if hot else SEA)
		if hot or active: _box(r,SEA if active else Color("184255"),SEA if active else EDGE,14)
		_glyph(r.position+Vector2(49,29),i,color)
		_text(r.position.x,h-43,game.POWERS[i],17,color if active else PAPER,98)
		if hot or (game.controller and active):
			_box(Rect2(x+166,h-176,304,42))
			_text(x+166,h-149,"%d   /   %s"%[i+1,HINTS[i]],16,GOLD,304)

func _ring(p:Vector2,radius:float,tint:Color) -> void:
	var prev := Vector2.INF
	for i in 81:
		var pos:Vector2 = game.lens.screen_point(p+Vector2.from_angle(i*TAU/80)*radius,0.16)
		if pos.is_finite() and prev.is_finite(): draw_line(prev,pos,tint,2,true)
		prev = pos

func _detail(c:Dictionary) -> void:
	var y := 120.0
	_panel(Rect2(28,y,322,612))
	_text(51,y+47,c.name,36,PAPER,-1,true)
	_button(286,y+15,44,"×","release",false,39)
	_text(52,y+81,"%s    /    Gen %d"%[c.state.capitalize(),c.generation],18,SEA)
	_text(52,y+117,"Energy",16,SOFT)
	_bar(143,y+111,180,c.energy,GOLD)
	_text(52,y+151,"%ds old     ·     %d offspring"%[c.age,c.children],17)
	for i in 8:
		_text(52,y+188+26*i,TRAITS[i],15,SOFT)
		_bar(143,y+182+26*i,180,c.genes[i])
	var kin := []
	for id in c.parents: kin.append(game.creature_name(id))
	_text(52,y+403,"Parents    "+("   ·   ".join(kin) if kin else "Founder"),15,PAPER)
	_text(52,y+429,"Bond        "+(game.creature_name(c.bond) if c.bond else "—"),15,PAPER)
	_text(52,y+457,"Deliveries  %d    ·    Skill  %d%%"%[c.courses,roundi(100*c.skills)],16,GOLD)
	for i in 4:
		var x := 52+137*(i%2)
		var yy := y+494+29*floori(i/2.0)
		_text(x,yy,TOPICS[i],14,SOFT)
		_text(x+60,yy,c.words[i] if c.words[i] else "—",18,SEA)
	_button(50,y+551,120,"Family","family:%d"%c.id,false,37)
	_button(178,y+551,150,"Unpin" if c.id in game.stars else "Pin to journal","star:%d"%c.id,c.id in game.stars,37)

func _menu() -> void:
	var wide:bool = game.page in ["journal","help","slots","family"]
	var w := 794 if wide else 554
	var x := (size.x-w)*0.5
	var y := (size.y-666)*0.5
	_panel(Rect2(x,y,w,666))
	var titles := {"family":"Lineage","menu":"At rest","help":"Field guide","options":"Settings","slots":"Worlds","journal":"Field journal","confirm":"Begin again?"}
	_text(x,y+74,titles[game.page],55,PAPER,w,true)
	draw_line(Vector2(x+45,y+102),Vector2(x+w-45,y+102),EDGE,1.5)
	match game.page:
		"menu":
			var labels := ["Resume","Save now","Worlds","Settings","Controls","Save and exit"]
			for i in 6:
				_button(x+86,y+143+i*80,w-172,labels[i],["resume","save","slots","options","help","quit"][i],i==0,54)
			return
		"confirm":
			_text(x,y+248,"Replace "+game.NAMES[game.pending]+"?",28,GOLD,w)
			_text(x,y+299,"Its current history will be lost.",21,PAPER,w)
			_button(x+92,y+386,w-184,"Keep this world","back",true)
			_button(x+92,y+452,w-184,"Replace world","confirm")
			return
		"slots":
			for i in game.slots.size():
				var detail:String = game.slots[i]
				var yy :float = y+131+i*73
				_text(x+51,yy+33,game.NAMES[i],32,PAPER,-1,true)
				_text(x+222,yy+30,detail if detail else "Unexplored",17,SOFT)
				if detail!="Unavailable":
					_button(x+494,yy,134,"Create" if not detail else "Enter","open:%d"%i,game.slot==i)
					if not detail and game.slot>=0: _button(x+640,yy,107,"Fork","branch:%d"%i)
					if detail: _button(x+640,yy,107,"Reset","new:%d"%i)
		"options":
			for i in 3:
				var yy := y+152+i*90
				_text(x+52,yy+29,["Music","Ambience","Voices"][i],19)
				_button(x+180,yy,46,"−","volume:%d"%(-i-1))
				_bar(x+242,yy+22,140,game.volumes[i])
				_button(x+399,yy,46,"+","volume:%d"%(i+1))
				_text(x+457,yy+28,"%d%%"%roundi(game.volumes[i]*100),17,SOFT)
			_button(x+65,y+466,w-130,"Toggle fullscreen     /     F11","full")
		"help":
			var rows := [
				["Move","W A S D  /  middle drag","Left stick"],
				["Orbit","Right drag  /  Q E  /  ↑ ↓","Right stick"],
				["Zoom","Mouse wheel","Triggers"],
				["Choose power","1 – 6","LB  /  RB"],
				["Use or follow","Left click","A"],
				["Pin individual","F","Right stick click"],
				["Pause  /  speed","Space  /  − +","X  /  D-pad ← →"],
				["Cinema  /  overview","C  /  Home","D-pad ↑ ↓"],
				["Journal  /  hide UI","Tab  /  H","Y  /  View"],
				["Menu  /  return","Esc","Menu  /  B"]]
			for i in rows.size():
				for j in 3: _text(x+[43,271,549][j],y+151+43*i,rows[i][j],18,[SEA,PAPER,SOFT][j])
		"journal": _journal(x,y)
		"family": _family(x,y)
	_button(x+w*0.5-90,y+590,180,"Back","back")

func _journal(x:float,y:float) -> void:
	var sim = game.world
	for i in 5:
		_button(x+46+i*141,y+122,134,["History","Population","Pinned","Towns","Voices"][i],"section:%d"%i,game.section==i)
	if game.section>=3:
		_society(x,y,sim)
		return
	if game.section==1:
		var peak := 1
		for sample in sim.samples: peak = maxi(peak,sample.population)
		_text(x+54,y+214,"%d living     /     %d births     /     %d deaths     /     Gen %d"%[sim.creatures.size(),sim.births,sim.deaths,sim.samples.back().generation],21)
		var origin := Vector2(x+58,y+370)
		for level in [0.0,0.5,1.0]:
			var left := origin-Vector2(0,level*121)
			draw_line(left,left+Vector2(665,0),EDGE)
		for i in range(1,sim.samples.size()):
			var a := Vector2(665.0*(i-1)/(sim.samples.size()-1),-121.0*sim.samples[i-1].population/peak)
			var b := Vector2(665.0*i/(sim.samples.size()-1),-121.0*sim.samples[i].population/peak)
			draw_line(origin+a,origin+b,SEA,2,true)
		_text(x+54,y+400,"Population    /    %s  –  %s    /    peak %d"%[game.stamp(sim.samples.front().tick),game.stamp(sim.samples.back().tick),peak],16,SOFT)
		_text(x+54,y+441,"Average inherited traits     ·     gold marks the first sample shown",17,GOLD)
		for i in 8:
			var xx:float = x+54+(i%4)*176
			var yy:float = y+480+floori(i/4.0)*55
			_text(xx,yy,TRAITS[i],16,SOFT)
			if i < sim.samples.back().genes.size():
				_bar(xx,yy+15,147,sim.samples.back().genes[i])
			if i < sim.samples.front().genes.size():
				_diamond(Vector2(xx+sim.samples.front().genes[i]*147,yy+15),5,GOLD)
		return
	var events:bool = game.section==0
	var count:int = sim.events.size() if events else game.stars.size()
	if count==0: _text(x,y+350,"Follow a life and pin its name here.",22,SOFT,794)
	for i in mini(6,count-game.scroll):
		var index:int = count-game.scroll-1-i
		var yy := y+192+i*54
		var id:int
		if events:
			var event:Dictionary = sim.events[index]
			id = event.id
			_text(x+50,yy+25,game.stamp(event.tick),16,SOFT)
			_text(x+154,yy+25,event.text,17)
		else:
			id = game.stars[index]
			var record:Dictionary = sim.archive.get(id,game.keepsakes.get(id,{}))
			_text(x+50,yy+28,game.creature_name(id),26,GOLD,-1,true)
			_text(x+215,yy+25,"Gen %d"%record.generation if record else "Archived",17)
			if record: _button(x+331,yy,120,"Family","family:%d"%id,false,36)
			_button(x+465,yy,120,"Unpin","star:%d"%id,false,36)
		if events and sim.archive.has(id): _button(x+490,yy,108,"Family","family:%d"%id,false,36)
		if sim.find_creature(id): _button(x+609,yy,132,"Follow","select:%d"%id,false,36)
		elif id: _text(x+623,yy+25,"In memory",16,SOFT)
	if game.scroll>0: _button(x+45,y+522,150,"Newer","scroll:-6")
	if game.scroll+6<count: _button(x+599,y+522,150,"Older","scroll:6")

func _family(x:float,y:float) -> void:
	var id:int = game.relative
	var sim = game.world
	var record:Dictionary = sim.archive.get(id,game.keepsakes.get(id,{}))
	if not record: return
	var living:bool = not sim.find_creature(id).is_empty()
	_text(x,y+143,"P A R E N T S",15,SOFT,794)
	if not record.parents:
		_text(x,y+198,"Founder",25,SEA,794,true)
	for i in record.parents.size():
		var parent:int = record.parents[i]
		var xx :float = x+153+253*i
		if sim.archive.has(parent) or game.keepsakes.has(parent):
			_button(xx,y+164,235,game.creature_name(parent),"family:%d"%parent)
		else:
			_text(xx,y+193,"Beyond the archive",16,SOFT,235)
		draw_line(Vector2(xx+118,y+214),Vector2(x+397,y+244),EDGE,2,true)
	_text(x,y+286,record.name,44,GOLD,794,true)
	_text(x,y+316,"Gen %d    /    %s    /    #%d"%[record.generation,"Living" if living else "In memory",id],17,SOFT,794)
	if living: _button(x+576,y+255,130,"Follow","select:%d"%id)
	_text(x,y+369,"R E C O R D E D    O F F S P R I N G     /     %d"%game.relatives.size(),15,SOFT,794)
	for i in mini(6,game.relatives.size()-game.scroll):
		var child:int = game.relatives[game.scroll+i]
		var xx := x+52+234*(i%3)
		var yy := y+395+57*floori(i/3.0)
		_button(xx,yy,222,game.creature_name(child),"family:%d"%child,not sim.find_creature(child).is_empty())
	if game.scroll>0: _button(x+45,y+522,150,"Previous","scroll:-6")
	if game.scroll+6<game.relatives.size(): _button(x+599,y+522,150,"More","scroll:6")

func _speech(sim,lens,subject:Dictionary) -> void:
	# Caption a single nearby speaker. Keep the landscape free of labels at scale.
	if lens.distance>18.0 or game.power: return
	var speaker := subject
	if not speaker:
		var distance := 25.0
		for c in sim.creatures:
			if sim.tick-c.spoke>18: continue
			var d:float = lens.pivot.distance_squared_to(c.pos)
			if d<distance:
				distance = d
				speaker = c
	if not speaker or sim.tick-speaker.spoke>22 or not speaker.said: return
	var p:Vector2 = lens.screen_point(speaker.pos,1.64)
	if not p.is_finite() or p.x<100 or p.x>size.x-100 or p.y<208 or p.y>size.y-140: return
	if p.x<450 and (subject or lens.settlement): return
	_box(Rect2(p.x-65,p.y-61,130,45),GLASS,SEA)
	_text(p.x-65,p.y-31,"“"+speaker.said+"”",22,SEA,130)
	_diamond(p-Vector2(0,14),4,SEA)

func _settlement(site:Dictionary) -> void:
	var sim = game.world
	var stage:String = sim.towns.STAGES[site.level]
	_panel(Rect2(28,120,344,373))
	_text(51,170,site.name,40,PAPER,-1,true)
	_button(307,136,44,"×","release",false,39)
	_text(52,204,"%s    /    %d nearby"%[stage,site.locals],18,SEA)
	_text(52,244,"Founded by "+site.founder,17)
	var source := "Independent"
	for other in sim.sites:
		if other.id==site.parent: source = "From "+other.name
	if site.parent and source=="Independent": source = "Origin lost"
	_text(52,273,source+"   ·   "+game.stamp(site.founded),16,SOFT)
	_text(52,310,"Condition",16,SOFT)
	_bar(157,304,185,site.integrity,GOLD)
	_text(52,338,"Stores" if site.level==3 else "Next stage",16,SOFT)
	_bar(157,332,185,site.stores/5.0 if site.level==3 else site.progress)
	_text(52,375,"%d deliveries"%site.workers,17)
	_text(52,404,"Work call     "+("“"+site.word+"”" if site.word else "—"),18,GOLD)
	_button(50,431,141,"Towns","towns")
	_button(202,431,145,"Voices","voices")

func _society(x:float,y:float,sim) -> void:
	var towns:bool = game.section==3
	var rows:Array = sim.sites if towns else sim.phrases
	var count := rows.size()
	if not count:
		_text(x,y+342,"No settlements yet" if towns else "Listening for the first words…",22,SOFT,794)
		return
	var heading := "%d settlements    /    %d founded over time"%[count,sim.founded] if towns else "%d calls    /    %d correct interpretations"%[sim.calls,sim.understood]
	_text(x+50,y+204,heading,18,GOLD)
	for i in mini(6,count-game.scroll):
		var r:Dictionary = rows[count-game.scroll-i-1]
		var yy := y+225+48*i
		if towns:
			_text(x+51,yy+25,r.name,25,PAPER,-1,true)
			_text(x+212,yy+25,sim.towns.STAGES[r.level],17,SEA)
			_text(x+344,yy+25,"%d nearby"%r.locals,16,SOFT)
			_text(x+466,yy+25,"“"+r.word+"”" if r.word else "—",18,GOLD)
			_button(x+610,yy,130,"Visit","visit:%d"%r.id,false,36)
		else:
			_text(x+51,yy+25,game.stamp(r.tick),15,SOFT)
			_text(x+151,yy+25,r.speaker,17,PAPER)
			_text(x+277,yy+25,"“"+r.word+"”",19,SEA)
			_text(x+374,yy+25,TOPICS[r.topic],16,SOFT)
			_text(x+474,yy+25,"%d understood"%r.heard,15,GOLD)
			if sim.find_creature(r.id):
				_button(x+610,yy,130,"Follow","select:%d"%r.id,false,36)
	if game.scroll>0: _button(x+45,y+522,150,"Newer","scroll:-6")
	if game.scroll+6<count: _button(x+599,y+522,150,"Older","scroll:6")
