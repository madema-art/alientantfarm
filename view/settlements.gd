extends Node3D
## Grown structures use one instanced mesh per construction phase. Their common
## court stays open, with occupied galleries rising above the animals' heads.

const Terrain := preload("res://view/terrain.gd")
const Builders := preload("res://view/settlements_shapes.gd")
const Shell := preload("res://view/settlements_shell.gdshader")
const Silk := preload("res://view/settlements_thread.gdshader")

var _phases: Array[MultiMesh] = []
var _shell := ShaderMaterial.new()
var _threads := MeshInstance3D.new()
var _silk := ShaderMaterial.new()
var _connections := {}

func _ready() -> void:
	_shell.shader = Shell
	_silk.shader = Silk
	var architect := Builders.new()
	for phase in 4:
		var group := MultiMeshInstance3D.new()
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_custom_data = true
		batch.use_colors = true
		batch.mesh = architect.build(phase)
		batch.instance_count = 18
		batch.visible_instance_count = 0
		_phases.append(batch)
		group.multimesh = batch
		group.material_override = _shell
		group.extra_cull_margin = 1.4
		add_child(group)
	_threads.material_override = _silk
	_threads.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_threads)

func sync(sites: Array, clock: float, camera: Camera3D) -> void:
	_shell.set_shader_parameter("phase",clock)
	_shell.set_shader_parameter("eye", camera.global_position)
	_silk.set_shader_parameter("phase",clock)
	var counts := PackedInt32Array([0,0,0,0])
	var present := {}
	var topology := {}
	for site in sites:
		present[site.id] = site
	for site in sites:
		var p: Vector2 = site.pos
		var center := Vector3(p.x, Terrain.height(p), p.y)
		var gene := fposmod(site.id*0.618034 + site.hue*0.35,1.0)
		var base := Transform3D(Basis(Vector3.UP, TAU*gene),center)
		for k in 4:
			var growth := clampf(site.level + float(site.progress) - k + 1.0,0.0,1.0)
			if growth <= 0.0:
				break
			var batch := _phases[k]
			if counts[k] >= batch.instance_count:
				batch.instance_count *= 2
			batch.set_instance_transform(counts[k],base)
			batch.set_instance_color(counts[k], Color.WHITE)
			batch.set_instance_custom_data(counts[k],Color(growth,site.integrity,site.hue,gene))
			counts[k] += 1
		if present.has(site.parent):
			var parent: Dictionary = present[site.parent]
			topology[site.id] = [p, parent.pos, site.hue, parent.hue]
	for k in 4:
		_phases[k].visible_instance_count = counts[k]
	# Replay, extinction and parent loss can all replace the network at the same tick.
	if topology != _connections:
		_connections = topology
		_rethread()

func _rethread() -> void:
	if _connections.is_empty():
		_threads.mesh = null
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cursor := 0
	for path in _connections.values():
		var a: Vector2 = path[0]
		var b: Vector2 = path[1]
		var span := a.distance_to(b)
		if span <= 1.5:
			continue
		var steps := ceili(span*7.0)
		var side := (b-a).normalized().orthogonal()
		var start := Color.from_hsv(path[2],0.56,0.98)
		var end := Color.from_hsv(path[3],0.56,0.98)
		for i in steps+1:
			var t := i / float(steps)
			var s := lerpf(0.75, span-0.75, t)
			var bend := sin(t*TAU) * minf(0.66, span*0.055) + 0.052*sin(s*2.22)
			var center := a.lerp(b,s/span) + side*bend
			for sign_x in [-1.0,1.0]:
				var p: Vector2 = center + side*sign_x*0.17
				st.set_uv(Vector2(s,sign_x))
				st.set_color(start.lerp(end,t))
				st.add_vertex(Vector3(p.x, Terrain.height(p)+0.091, p.y))
			if i > 0:
				for n in [-2,-1,0,-1,1,0]:
					st.add_index(cursor+n)
			cursor += 2
	_threads.mesh = st.commit() if cursor > 0 else null
