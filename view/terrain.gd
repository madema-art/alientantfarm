extends Node3D
## The shoal. World positions in the biosphere are metres on the XZ plane.
## Shared geometry is shaded by season, local food conditions and wind.

const SEA := -1.35
const GRID_STEP := 0.16
const UP := Vector3.UP
const LAND := preload("res://view/terrain_land.gdshader")
const SURF := preload("res://view/terrain_ocean.gdshader")
const FRONDS := preload("res://view/terrain_flora.gdshader")
const SPORES := preload("res://view/terrain_motes.gdshader")

var dice := RandomNumberGenerator.new()
var forage: MultiMesh
var materials: Array[ShaderMaterial] = []
var sea_mat: ShaderMaterial
var fronds: ShaderMaterial
var plant_status := PackedVector4Array()
var positions := PackedVector2Array()
var field: Image
var field_texture: ImageTexture
var brushes: Array[Image] = []
var grass: ShaderMaterial
var noise_map: Texture2D
var contact_map: Image
var coast_plants: ShaderMaterial
var land: ShaderMaterial

# The coast bends only outside the habitat so the simulation needs no collision map.
static func shore(p: Vector2) -> float:
	return 21.55 + 0.65 * sin(p.x * 0.77 + p.y * 0.32) + 0.44 * cos(p.y * 0.91 - p.x * 0.23) + 0.13 * sin(2.2 * p.y + p.x)

static func height(p: Vector2) -> float:
	var h := 0.29 * sin(p.x * 0.46 - p.y * 0.37) + 0.21 * cos(p.y * 0.73 + p.x * 0.19)
	h += 0.075 * cos(1.23 * p.x) * sin(p.y * 1.52) + 0.04 * sin(p.x * 2.2 - p.y * 1.65)
	if p.length_squared() > 400.0:
		var coast := p.length() - shore(p)
		h -= 2.8 * smoothstep(-0.25, 1.6, coast)
	return h

func _mat(shader: Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	materials.append(mat)
	return mat

func _ready() -> void:
	dice.seed = 32719
	var noise := FastNoiseLite.new()
	noise.frequency = 0.016
	noise.fractal_octaves = 5
	var img := noise.get_seamless_image(512, 512)
	img.generate_mipmaps()
	noise_map = ImageTexture.create_from_image(img)
	fronds = _mat(FRONDS)
	coast_plants = _mat(FRONDS)
	coast_plants.set_shader_parameter("intertidal", true)
	grass = _mat(FRONDS)
	grass.set_shader_parameter("understory", true)
	sea_mat = _mat(SURF)
	sea_mat.set_shader_parameter("foam", noise_map)
	var plane := PlaneMesh.new()
	plane.size = Vector2(460, 460)
	plane.material = sea_mat
	var sea := MeshInstance3D.new()
	sea.mesh = plane
	sea.position.y = SEA
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)
	contact_map = Image.create_empty(768, 768, false, Image.FORMAT_RGBA8)
	contact_map.fill(Color.WHITE)
	_grass()
	_canopy()
	_roots()
	_shelf()
	contact_map = null
	field = Image.create_empty(192, 192, false, Image.FORMAT_RGBA8)
	field.fill(Color.BLACK)
	field_texture = ImageTexture.create_from_image(field)
	land.set_shader_parameter("tides", field_texture)
	grass.set_shader_parameter("tides", field_texture)
	for tint in [Color.RED, Color.BLUE]:
		for level in 20:
			brushes.append(_brush(10, (level + 1) * 0.0425, tint))
	_horizon()
	_motes()

func sync(plants: Array, clock: float, climate: float) -> void:
	for mat in materials:
		mat.set_shader_parameter("phase", clock)
	fronds.set_shader_parameter("season", climate)
	grass.set_shader_parameter("season", climate)
	coast_plants.set_shader_parameter("season", climate)
	land.set_shader_parameter("season", climate)
	if forage == null or forage.instance_count != plants.size():
		if forage:
			forage.instance_count = plants.size()
		else:
			forage = _batch(_anemone(), plants.size(), false)
		positions.resize(plants.size())
		plant_status.resize(plants.size())
		positions.fill(Vector2.INF)
	# Powers can alter the food supply even with time stopped. Watch values, not time.
	var changed := false
	for i in plants.size():
		var p: Dictionary = plants[i]
		var pos: Vector2 = p.pos
		var status := Vector4(p.food, p.warmth, p.nectar, p.get("boost", 0.0))
		if status == plant_status[i] and pos == positions[i]:
			continue
		if status.w != plant_status[i].w or pos != positions[i]:
			changed = true
		plant_status[i] = status
		positions[i] = pos
		var s := (0.4 + status.x * 0.82) * (0.85 + 0.28 * status.z)
		var tint := Color("ff3290").lerp(Color("ffa831"), status.y)
		tint = tint.lerp(Color("fff276"), status.z * 0.41)
		tint = Color("56888b").lerp(tint, status.x)
		tint = tint.lerp(Color("7b9cff"), maxf(0.0, -status.w))
		var scale_3d := Vector3(s, s * (1.25 - 0.42 * status.z), s)
		_place(forage, i, pos, i * 1.7123, scale_3d, tint)
	if changed:
		_paint_tides()

func _paint_tides() -> void:
	# A tiny two-channel field maps local resource interventions onto living terrain.
	field.fill(Color.BLACK)
	for i in plant_status.size():
		var change := plant_status[i].w
		if change == 0.0:
			continue
		var level := clampi(ceili(absf(change) * 20) - 1, 0, 19)
		var brush := brushes[level if change > 0 else level + 20]
		var dest := Vector2i((positions[i]+Vector2.ONE*24.0)*4.0) - Vector2i.ONE * 10
		field.blend_rect(brush, Rect2i(0,0,20,20), dest)
	field_texture.update(field)

func _shelf() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 304
	for z in N + 1:
		for x in N + 1:
			var p := (Vector2(x,z) - Vector2.ONE * (N / 2)) * GRID_STEP
			var h := height(p)
			var dx := h - height(p + Vector2(GRID_STEP, 0))
			var dz := h - height(p + Vector2(0, GRID_STEP))
			st.set_normal(Vector3(dx, GRID_STEP, dz).normalized())
			st.set_uv(p)
			st.add_vertex(Vector3(p.x, h, p.y))
			if z > 0 and x > 0 and p.length_squared() < 24 * 24:
				var k := z * (N + 1) + x
				_quad(st, k - N - 2, k - N - 1, k, k - 1)
	land = _mat(LAND)
	land.set_shader_parameter("grain", noise_map)
	contact_map.generate_mipmaps()
	land.set_shader_parameter("contact", ImageTexture.create_from_image(contact_map))
	st.set_material(land)
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	add_child(node)

func _batch(mesh: Mesh, n: int, shadow: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = n
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	if not shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if mesh.surface_get_material(0) == grass:
		node.visibility_range_end = 33.0
	node.extra_cull_margin = 1
	add_child(node)
	return mm

func _place(mm: MultiMesh, i: int, p: Vector2, yaw: float, scale_3d: Vector3, tint: Color, dy := 0.0) -> void:
	var b := Basis(UP, yaw).scaled(scale_3d)
	mm.set_instance_transform(i, Transform3D(b, Vector3(p.x, height(p) + dy, p.y)))
	mm.set_instance_color(i, tint)

func _quad(st: SurfaceTool, a: int, b: int, c: int, d: int) -> void:
	st.add_index(a)
	st.add_index(b)
	st.add_index(c)
	st.add_index(c)
	st.add_index(d)
	st.add_index(a)

# UV channels encode light emission and wind response for the shared frond shader.
var cursor := 0

func _start() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(fronds)
	cursor = 0
	return st

func _vertex(st: SurfaceTool, v: Vector3, normal: Vector3, tint: Color, light: float, sway: float) -> void:
	st.set_normal(normal.normalized())
	st.set_color(tint)
	st.set_uv(Vector2(light, sway))
	st.add_vertex(v)
	cursor += 1

# Tapered, swept tubes, also used for closed shells and seed capsules.
func _sweep(st: SurfaceTool, path: Array, widths: Array, colors: Array, sides: int, light := 0.0, sway := 0.0, rib := 0.0) -> void:
	var across := Vector3.RIGHT
	for j in path.size():
		var lo := maxi(0, j-1)
		var hi := mini(path.size()-1, j+1)
		var delta: Vector3 = path[hi] - path[lo]
		var axis := delta.normalized()
		var slope: float = (widths[lo] - widths[hi]) / delta.length()
		if absf(axis.dot(across)) > 0.995:
			across = Vector3.FORWARD
		across = across.slide(axis).normalized()
		var t := float(j) / (path.size()-1)
		var color: Color = colors[j]
		for k in sides:
			var a := TAU * k / sides
			var n := across.rotated(axis, a)
			var flute := 1.0 - rib * (k % 2)
			var v: Vector3 = path[j] + n * widths[j] * flute
			_vertex(st, v, n + axis * slope, color * flute, light * t, sway * t)
			if j > 0:
				var now := cursor - 1
				var after := now + 1 if k < sides-1 else now + 1 - sides
				_quad(st, now - sides, now, after, after - sides)

func _tuft() -> ArrayMesh:
	var st := _start()
	st.set_material(grass)
	for i in 7:
		var a := i * 2.399
		var r := Vector3(cos(a), 0, sin(a))
		var w := r.cross(UP) * dice.randf_range(0.017, 0.045)
		var base := r * i * 0.025 - UP * 0.035
		var tip := UP * dice.randf_range(0.12, 0.32)
		var arch := r * dice.randf_range(0.07, 0.19)
		var mid := base + tip * 0.66 + arch * 0.28
		var start := cursor
		for sign_x in [-1.0, 1.0]:
			_vertex(st, base + w * sign_x, UP - r * 0.4, Color("12394b"), 0.0, 0.0)
		for sign_x in [-1.0, 1.0]:
			_vertex(st, mid + w * sign_x * 0.74, UP, Color("286974"), 0.06, 0.019)
		_vertex(st, base + tip + arch, UP + r * 0.4, Color("65cba3"), 0.13, 0.068)
		_quad(st, start, start + 1, start + 3, start + 2)
		st.add_index(start+2)
		st.add_index(start+3)
		st.add_index(start+4)
	return st.commit()

# Bake soft local occlusion into one texture rather than casting tiny dynamic shadows.
func _brush(radius: int, darkness: float, tint := Color.BLACK) -> Image:
	var img := Image.create_empty(2*radius, 2*radius, false, Image.FORMAT_RGBA8)
	for y in 2*radius:
		for x in 2*radius:
			var d := Vector2(x-radius,y-radius).length_squared() / (radius*radius)
			img.set_pixel(x,y,Color(tint,darkness*pow(maxf(0,1.0-d),3)))
	return img

func _dab(brush: Image, p: Vector2) -> void:
	var dest := Vector2i((p+Vector2.ONE*24.0)*16.0) - brush.get_size()/2
	contact_map.blend_rect(brush, Rect2i(Vector2i.ZERO, brush.get_size()), dest)

func _grass() -> void:
	var shadow := _brush(7, 0.44)
	var blade := _tuft()
	# Sector bounds let the renderer discard off-camera clumps on close approaches.
	for x in range(-3,3):
		for z in range(-3,3):
			var points: Array[Vector2] = []
			for i in 515:
				var p := (Vector2(x,z) + Vector2(dice.randf(), dice.randf())) * 7.0
				if p.length() < 20.8 and height(p) > -0.65 and height(p) * 1.4 + dice.randf() > 0.05:
					points.append(p)
			if points.is_empty():
				continue
			var mm := _batch(blade, points.size(), false)
			for i in points.size():
				var p := points[i]
				_dab(shadow, p)
				var amber := smoothstep(0.22, 0.56, height(p))
				var tint := Color("bce0ff").lerp(Color("fecd7e"), amber)
				var size := dice.randf_range(0.56, 1.24)
				_place(mm, i, p, dice.randf()*TAU, Vector3.ONE * size, tint)

func _anemone() -> ArrayMesh:
	var st := _start()
	for i in 11:
		var a := i * 2.4
		var r := Vector3(cos(a), 0, sin(a))
		var w := r.cross(UP)
		var reach := 0.14 + i * 0.028
		var lift := 0.49 - i * 0.033
		for j in 6:
			var t := j / 5.0
			var shape := sin(t * PI)
			var width := (0.005 + 0.09 * shape) * reach * 3.5
			var v := UP * (lift * t - 0.042 + 0.04 * sin(2 * PI * t)) + r * reach * t
			var col := Color("356797").lerp(Color("fff4fb"), t)
			for k in 3:
				var s := k - 1.0
				_vertex(st, v + width * s * w + (UP - r) * absf(s) * shape * 0.018, UP - r * (1.0-t) + w*s*0.48, col, t*t*0.82, t*0.047)
				var q := cursor - 1
				if k > 0 and j > 0:
					_quad(st, q-4, q-3, q, q-1)
	_sweep(st, [UP*0.14, UP*0.3, UP*0.38, UP*0.43, UP*0.46],
		[0.005, 0.089, 0.126, 0.075, 0.0],
		[Color("ab4565"), Color("fa9d45"), Color("fff4b1"), Color.WHITE, Color.WHITE], 16, 1.36, 0.036, 0.16)
	return st.commit()

func _bell(st: SurfaceTool, center: Vector3, scale_bell: float) -> void:
	# Pleated mantle of the shoreline colonies. The fluting forks into golden gills.
	const SIDES := 80
	var bands := [
		[0.0, 0.48, "eb98af", 0.35],
		[0.25, 0.46, "d6789c", 0.13],
		[0.46, 0.37, "a74b92", 0.03],
		[0.58, 0.26, "912983", 0.04],
		[0.78, 0.14, "ff628e", 0.18],
		[0.96, 0.08, "ff8972", 0.42],
		[1.02, 0.04, "ffc474", 0.72],
		[1.0, -0.02, "ff8c6e", 0.7],
		[0.78, -0.04, "f75985", 0.44],
		[0.42, -0.12, "cd527d", 0.38],
		[0.18, -0.23, "7a426f", 0.22],
		[0.09, -0.43, "373862", 0.0],
	]
	for j in bands.size():
		var band: Array = bands[j]
		for i in SIDES:
			var a := TAU * i / SIDES
			var r := Vector3(cos(a), 0, sin(a))
			var d: float = band[0]
			var wrinkle := d * d * (0.13 * sin(4.0*a) + 0.07 * sin(7.0*a))
			var fold := sin(20.0*a) * d
			var v: Vector3 = r * d * (1.0 + wrinkle * 0.38) + UP * (band[1] + wrinkle + fold * 0.037)
			var normal := UP * clampf(6-j,-1,1) + r * d + r.cross(UP)*fold*0.25
			var tint := Color(band[2]).lerp(Color("ffebad"), maxf(0,fold)*0.84)
			_vertex(st, center + scale_bell*v, normal, tint, band[3], 0.068 + d*0.075)
			if j > 0:
				var q := cursor - 1
				var after := q+1 if i < SIDES-1 else q+1-SIDES
				_quad(st, q-SIDES, q, after, after-SIDES)
	for i in 11:
		var a := i * TAU / 11.0
		var r := Vector3(cos(a), 0, sin(a))
		var root := center + r * scale_bell * 0.69
		var tip := root - UP * scale_bell * (0.45 + sin(i*4.8)*0.22)
		_sweep(st, [root, root.lerp(tip, 0.57) + r * 0.04, tip, tip - UP * 0.08, tip - UP*0.15],
			[0.016,0.01,0.013,0.043,0.001],
			[Color("823758"),Color("d35671"),Color("ff9964"),Color("fffabb"),Color.WHITE], 6, 1.15, 0.16)

func _forest() -> ArrayMesh:
	var st := _start()
	st.set_material(coast_plants)
	for i in 3:
		var yaw := i * 2.43
		var r := Vector3(cos(yaw), 0, sin(yaw))
		var center := UP * (3.27 - 0.86 * i) + r * (0.48 + i*0.41)
		var spread := 1.36 - i*0.27
		var curve := [UP*-0.58, r*0.17, center * 0.35 - r*0.23, center * 0.65 + r*0.12, center - UP * 0.28, center]
		var radii := [0.52,0.35,0.19,0.14,0.19,0.26]
		var bark := [Color("102334"),Color("202b50"),Color("353570"),Color("434174"),Color("a65c7e"),Color("fa8087")]
		var path := []
		var widths := []
		var colors := []
		for j in 5:
			var start: Vector3 = curve[j]
			for k in 3:
				var t := k / 3.0
				path.append(start.cubic_interpolate(curve[j+1], curve[maxi(j-1,0)], curve[mini(j+2,5)], t))
				widths.append(lerpf(radii[j], radii[j+1], t))
				colors.append(bark[j].lerp(bark[j+1], t))
		_sweep(st, path, widths, colors, 20, 0.10, 0.074, 0.18)
		_bell(st, center, spread)
	return st.commit()

func _canopy() -> void:
	var shadow := _brush(32, 0.63)
	var mm := _batch(_forest(), 15, true)
	for i in mm.instance_count:
		var a := TAU * i / mm.instance_count + dice.randf_range(-0.12,0.12)
		var p := Vector2.from_angle(a) * dice.randf_range(20.42, 20.69)
		_dab(shadow, p)
		var size := dice.randf_range(0.58,1.4) * (0.54 if p.y > 13.0 else 1.0)
		var tint := Color.WHITE.lerp(Color("7fb6ff"), dice.randf() * 0.8)
		_place(mm, i, p, a, Vector3.ONE * size, tint)

func _roots() -> void:
	# Colonies of ribbed shell chimneys, with bright openings and darker flanks.
	var st := _start()
	st.set_material(coast_plants)
	for k in 6:
		var pos := Vector3(sin(k*2.4),0,cos(k*2.4)) * 0.18 * k
		var d := UP * (1.55 - 0.19 * k)
		var tip := pos * 1.36 + d
		var radius := 0.35 - 0.028 * k
		_sweep(st, [pos-UP*0.56, pos+d*0.1, pos*1.1+d*0.5, tip-d*0.18, tip, tip+d*0.03, tip-d*0.04],
			[radius, radius, radius*0.85, radius*0.63, radius*0.68, radius*0.48, 0.0],
			[Color("152339"),Color("263959"),Color("375881"),Color("397894"),Color("65c4b1"),Color("a6ffdb"),Color("45928e")], 18, 0.35, 0.0, 0.12)
	var shadow := _brush(20, 0.56)
	var mm := _batch(st.commit(), 91, true)
	for i in mm.instance_count:
		var a := TAU * (i + dice.randf()) / mm.instance_count
		var p := Vector2.from_angle(a) * dice.randf_range(20.36, 21.64)
		_dab(shadow, p)
		var size := dice.randf_range(0.23,1.19)
		_place(mm, i, p, a, Vector3.ONE * size, Color.WHITE.lerp(Color("f7a2bc"), dice.randf()))

func _motes() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.26
	quad.material = _mat(SPORES)
	var mm := _batch(quad, 658, false)
	for i in mm.instance_count:
		var p := Vector2.from_angle(i*2.4) * sqrt(dice.randf()) * 23.0
		var tint := Color("86fff6").lerp(Color("ffe89f"), dice.randf())
		_place(mm, i, p, 0.0, Vector3.ONE, tint, dice.randf_range(0.22,4.9))

# Volcanic shoals beyond the tidal shelf give the horizon parallax on low shots.
func _horizon() -> void:
	var st := _start()
	var distant := _mat(preload("res://view/terrain_horizon.gdshader"))
	st.set_material(distant)
	for i in 13:
		var base := Vector3(sin(i*2.4),0,cos(i*2.4)) * 1.12 * i
		var uplift := UP * (10.0 - 0.75 * i)
		var axis := Vector3(-1,0,0.5) * (0.91 + 0.25*sin(i*3.76))
		var tip := base + uplift + axis * 2.2
		_sweep(st, [base-UP*3, base+uplift*0.12, base+uplift*0.49, tip-uplift*0.24, tip, tip+axis*0.6],
			[6.0,3.1,1.92,1.12,0.24,0.0],
			[Color("34335e"),Color("312349"),Color("482f5d"),Color("654575"),Color("965980"),Color("de8191")], 14, 0.12, 0.0, 0.27)
	var mm := _batch(st.commit(), 28, false)
	for i in mm.instance_count:
		var yaw := (i+0.2*dice.randf())*TAU / mm.instance_count
		var v := Vector2.from_angle(yaw)*dice.randf_range(94.0,124.0)
		var size := dice.randf_range(0.61,1.26)
		var b := Basis(UP,yaw).scaled(Vector3(size,size*dice.randf_range(0.4,1.15),size))
		mm.set_instance_transform(i,Transform3D(b, Vector3(v.x,SEA,v.y)))
		mm.set_instance_color(i, Color.WHITE)
