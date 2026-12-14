## One instanced draw per morph and distance tier. Offscreen individuals live in
## the simulation and never need a corresponding scene tree node.
extends Node3D

const Terrain = preload("res://view/terrain.gd")
const Shape = preload("res://view/fauna_shape.gd")
const Pigment = preload("res://view/fauna.gdshader")
const Shade = preload("res://view/fauna_shadow.gdshader")
const SHADOW := 6
const PALETTE = [
	Color("#ff7247"), Color("#ffc444"), Color("#a5ec74"), Color("#42f4c3"),
	Color("#58bdff"), Color("#8177fe"), Color("#ee70db"), Color("#ff567d"),
]

var _skin := ShaderMaterial.new()
var _batches: Array[MultiMesh] = []
var _counts := PackedInt32Array([0,0,0,0,0,0,0])
var _poses := {}
var _last := -1.


func _ready() -> void:
	_skin.shader = Pigment
	for i in SHADOW:
		_batch(Shape.new().build(i%3,i<3),_skin)
	var shadow := ShaderMaterial.new()
	shadow.shader = Shade
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.53,2.04)
	_batch(plane,shadow)


func _batch(mesh: Mesh, material: ShaderMaterial) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = 32
	mm.visible_instance_count = 0
	_batches.append(mm)
	var group := MultiMeshInstance3D.new()
	group.multimesh = mm
	group.material_override = material
	if _batches.size() == SHADOW + 1:
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	group.extra_cull_margin = .6
	add_child(group)


func sync(creatures: Array, alpha: float, clock: float, camera: Camera3D) -> void:
	_skin.set_shader_parameter("clock", clock)
	_counts.fill(0)
	var next := {}
	var turn := 1.-exp(-10.*maxf(0.,clock-_last))
	if clock < _last:
		_poses.clear()
	var cam := camera.global_position
	for b in _batches:
		if creatures.size() > b.instance_count:
			b.instance_count = maxi(creatures.size(),b.instance_count*2)
	for c in creatures:
		var v: Vector2 = c.vel
		var p: Vector2 = c.pos-v*(.1*(1.-alpha))
		var g: Array = c.genes
		var size: float = (.805+.432*g[1])*(.57+.43*smoothstep(0.,24.,c.age))
		var center := Vector3(p.x,Terrain.height(p),p.y)
		var phase := fposmod(.618034*c.id,1.)
		var speed := v.length()
		var direction := atan2(-v.x,-v.y)
		# Preserve angular continuity at rest, bank gently on course changes
		# and ease into feeding rather than snapping to a new pose per tick.
		var working:bool = c.state in ["building","repairing"]
		var speaking:bool = clock*10-c.spoke<13
		var rest := .45 if c.state=="resting" else .638
		if working: rest = 0.52+0.12*sin(clock*12.0+phase)
		var feeding := 1. if c.state=="feeding" else (.45 if c.state=="grazing" else 0.)
		var pose: Vector4 = _poses.get(c.id,Vector4(direction if speed>.035 else phase*TAU,0.,rest,feeding))
		var yaw := pose.x
		if speed>.035:
			yaw = lerp_angle(yaw,direction,turn)
		var bank := clampf(angle_difference(yaw,direction)*.4,-.37,.37) if speed>.035 else 0.
		pose = Vector4(yaw,lerpf(pose.y,bank,turn),lerpf(pose.z,rest,turn),lerpf(pose.w,feeding,turn))
		next[c.id] = pose
		var rotation := Basis(Vector3.UP,yaw)
		var morph := 0 if g[4]<=.4 else (1 if g[4]<=.72 else 2)
		var index := morph + (3 if cam.distance_squared_to(center)>144.*size*size else 0)
		var m := _batches[index]
		var i := _counts[index]
		var hue: float = g[0]*PALETTE.size()
		var h := int(hue)
		var pigment: Color = PALETTE[h%8].lerp(PALETTE[(h+1)%8],hue-h)
		var action := pose.w*.5
		if speaking or working or c.state in ["sharing", "courting", "calling"]:
			action = 1.
		if c.state in ["carrying","settling"] and c.cargo>=0.25: action += 2.0
		var stride := minf(speed*.57,1.)
		var lift := pose.z*size
		var body := rotation*Basis(Vector3.BACK,pose.y)
		m.set_instance_transform(i,Transform3D(body.scaled(Vector3.ONE*size),center+Vector3.UP*lift))
		pigment *= .74+.4*c.energy
		pigment.a = g[5]
		m.set_instance_color(i,pigment)
		# Custom data is float RGBA. Pack the inherited and animated
		# components into separate integer and fractional parts.
		var reach := floorf(g[6]*16.0)
		var voice := floorf(g[7]*16.0)
		m.set_instance_custom_data(i,Color(g[0]+reach,stride,phase+voice,action))
		_counts[index] += 1
		# Tangent plane for the soft contact patch on undulating terrain.
		var dx := Terrain.height(p+Vector2(.08,0))-center.y
		var dz := Terrain.height(p+Vector2(0,.08))-center.y
		var n := Vector3(-dx,.08,-dz).normalized()
		var basis := Basis(Quaternion(Vector3.UP,n))*rotation
		_batches[SHADOW].set_instance_transform(_counts[SHADOW],Transform3D(basis.scaled(Vector3.ONE*size),center+Vector3.UP*.045))
		_counts[SHADOW] += 1
	for i in _batches.size():
		_batches[i].visible_instance_count = _counts[i]
	_poses = next
	_last = clock
