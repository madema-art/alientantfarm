extends RefCounted
## A common structural grammar for all four growth phases. Each vertex carries
## its shell finish, emissive response and the phase's construction height range.

const UP := Vector3.UP
const DARK := 0
const ENAMEL := 1
const PEARL := 2
const GILT := 3
const WINDOW := 4
const FIBRE := 5
const GROVE := 6
const MINT := 7
const FINISHES := [
	Color("282046"), Color("9995bd"), Color("f9e6dc"), Color("efa95e"),
	Color("ffce76"), Color("f5faff"), Color("29737e"), Color("b1ffd4")
]
const REACTION := [
	Vector2(0.32,0.04), Vector2(0.97,0.07), Vector2(0.15,0.04), Vector2(0.05,0.09),
	Vector2(0.0,0.98), Vector2(0.96,0.50), Vector2(0.15,0.1), Vector2(0.19,0.39)
]
const LIMITS := [
	Vector2(-0.5,0.85), Vector2(0.26,2.36), Vector2(1.23,2.76), Vector2(2.07,4.08)
]

var _mesh := SurfaceTool.new()
var _cursor := 0
var _stage := 0

func build(stage: int) -> ArrayMesh:
	_stage = stage
	_cursor = 0
	_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	match stage:
		0: _footings()
		1: _court()
		2: _galleries()
		3: _spire()
	return _mesh.commit()

func _vertex(v: Vector3, n: Vector3, finish: int, shade := 1.0) -> void:
	_mesh.set_color(FINISHES[finish]*shade)
	_mesh.set_uv(REACTION[finish])
	_mesh.set_uv2(LIMITS[_stage])
	_mesh.set_normal(n.normalized())
	_mesh.add_vertex(v)
	_cursor += 1

func _join(q: int, size: int, wrap: bool) -> void:
	var r := q+1 if not wrap else q+1-size
	_mesh.add_index(q-size)
	_mesh.add_index(q)
	_mesh.add_index(r)
	_mesh.add_index(r)
	_mesh.add_index(r-size)
	_mesh.add_index(q-size)

func _out(a: float) -> Vector3:
	return Vector3(cos(a),0,sin(a))

func _tube(points: Array, widths: Array, finishes: Array, sides := 8, pleat := 0.0) -> void:
	var x := Vector3.RIGHT
	for j in points.size():
		var low := maxi(0,j-1)
		var high := mini(points.size()-1,j+1)
		var dir: Vector3 = points[high]-points[low]
		var axis := dir.normalized()
		if absf(x.dot(axis)) > 0.98:
			x = Vector3.FORWARD
		x = x.slide(axis).normalized()
		var slope: float = (widths[low]-widths[high])/maxf(0.001,dir.length())
		for i in sides:
			var n := x.rotated(axis, TAU*i/sides)
			var rib := 1.0 - pleat*(i%2)
			_vertex(points[j]+n*widths[j]*rib, n+axis*slope, finishes[j], rib)
			if j > 0:
				_join(_cursor-1, sides, i==sides-1)

func _arc(a: Vector3,b: Vector3,c: Vector3,d: Vector3, radius: float, finish: int, tip := 1.0) -> void:
	var points := []
	var widths := []
	var styles := []
	for j in 13:
		var t := j/12.0
		points.append(a.bezier_interpolate(b,c,d,t))
		widths.append(radius*lerpf(1.0,tip,t))
		styles.append(finish)
	_tube(points,widths,styles,6)

func _pearl(center: Vector3, radius: float, tall: float, finish: int) -> void:
	var path := []
	var widths := []
	var styles := []
	for i in 9:
		var a := i*PI/8.0
		path.append(center-UP*tall*cos(a))
		widths.append(radius*sin(a))
		styles.append(finish)
	_tube(path,widths,styles,12)

func _footings() -> void:
	# Three gaps keep the court accessible. Sink the feet below uneven shore mud.
	for i in 3:
		var yaw := i*TAU/3.0
		var d := _out(yaw)
		var p := d*1.24
		_tube([p-UP*0.70,p+UP*0.06,p+UP*0.26,p+UP*0.33,p+UP*0.46,p+UP*0.52,p+UP*0.57],
			[0.31,0.34,0.26,0.30,0.235,0.24,0.0],
			[DARK,ENAMEL,ENAMEL,GILT,FIBRE,PEARL,DARK],20,0.14)
		for side in [-1,1]:
			var end := _out(yaw+side*0.64)*1.3
			_arc(p+UP*0.38,(p+end)*0.50+UP*0.15,end+UP*0.08,end-UP*0.58,0.12,ENAMEL,0.55)
			_arc(p+UP*0.29,p+d*0.46+UP*0.88,end+UP*0.65,end-UP*0.21,0.062,GILT,0.33)
			_pearl((p+end)*0.48+d*0.15+UP*0.61,0.062,0.084,WINDOW)
		_pearl(p+UP*.55,0.135,0.16,WINDOW)

func _court() -> void:
	# Fluted supports turn inward to an open, luminous vault.
	for i in 3:
		var yaw := TAU*i/3.0
		var d := _out(yaw)
		var p := d*1.24+UP*0.43
		var q := d*.72+UP*1.66
		_arc(p,p+d*0.12+UP*1.02,q+d*0.66,q,0.152,ENAMEL,0.78)
		for s in [-1,1]:
			var edge := _out(yaw+0.49*s)*0.82+UP*1.74
			_arc(p,p+_out(yaw+1.4*s)*0.58+UP*0.75,edge+d*0.51,edge,0.073,PEARL,0.52)
			_arc(p+d*.07,p+d*.52+UP*.65,q+d*0.32+UP*.13,q,0.034,GILT,0.8)
	# Radial lantern windows below a pleated roof. Keep the opening all the way through.
	var bands := [
		[1.60,0.55,DARK],[1.68,0.85,ENAMEL],[1.72,0.88,GILT],[1.77,0.80,DARK],
		[1.81,0.83,WINDOW],[1.91,0.86,WINDOW],[1.95,0.91,DARK],[1.98,1.03,GILT],
		[2.03,0.96,PEARL],[2.09,0.76,ENAMEL],[2.2,0.56,ENAMEL],[2.26,0.43,FIBRE],
		[2.29,0.39,GILT],[2.22,0.32,DARK],[1.74,0.4,ENAMEL],[1.60,0.55,DARK]
	]
	const N := 72
	for j in bands.size():
		var band: Array = bands[j]
		for i in N:
			var a := i*TAU/N
			var r := _out(a)
			var scallop := 0.5+0.5*cos(a*9.0)
			var radius: float = band[1]+0.056*scallop
			var ring_y: float = band[0]+0.065*sin(a*3.0)
			var n := (r if j<13 else -r)+UP*clampf((j-6)*0.66,-1,1)
			if j >= 4 and j <= 5:
				n = r
			var finish: int = band[2]
			if i%4==0 and j>=3 and j<=6:
				finish = DARK
			if i%8==0 and j>=8 and j<12:
				finish = PEARL
			_vertex(r*radius+UP*ring_y,n,finish)
			if j>0:
				_join(_cursor-1,N,i==N-1)

func _galleries() -> void:
	# Raised hanging gardens are cantilevered off the court ring.
	for i in 3:
		var yaw := i*TAU/3.0 + 0.84
		var r := _out(yaw)
		var center := r*1.38 + UP*1.92
		var root := r*0.7+UP*1.77
		var q := center-UP*0.31
		_arc(root,root-UP*0.44,q-r*0.27,q,0.083,PEARL)
		_tube([center-UP*.43,q,center-UP*.23,center-UP*.16,center+UP*.055,center+UP*.12,center+UP*.21,center+UP*.24],
			[0.0,0.12,0.27,0.31,0.37,0.44,0.39,0.0],
			[GILT,DARK,ENAMEL,WINDOW,WINDOW,GILT,GROVE,DARK],16,0.13)
		for j in 6:
			var d := _out(j*TAU/6.0)
			_arc(q,q+d*0.25,center+d*0.37,center+d*0.41+UP*.13,0.042,ENAMEL,0.55)
			var leaf := center+UP*0.19
			var end := leaf + d*.42 + UP*(.13+.15*sin(j*4.5))
			_tube([leaf,leaf+d*.11+UP*.14,leaf+d*.28+UP*.24,end],
				[.018,.074,.086,.001],[GROVE,GROVE,MINT,FIBRE],6)
			if j%2 == 0:
				var fruit := center+d*.45-UP*.25
				_arc(center+d*.37+UP*.16,center+d*.61+UP*.22,fruit+d*.05,fruit,0.019,GROVE)
				_pearl(fruit,0.059,0.101,WINDOW)
		_pearl(center+UP*.39,.126,.244,FIBRE)

func _spire() -> void:
	# The hexagonal seam at the crown opens into a twisted observatory.
	for i in 6:
		var yaw := i*TAU/6.0
		var d := _out(yaw)
		var root := d*.44+UP*2.16
		var top := _out(yaw+1.1)*.09+UP*3.74
		var shoulder := _out(yaw+.2)*.76+UP*2.40
		var elbow := _out(yaw+.78)*.49+UP*3.66
		_arc(root,shoulder,elbow,top,0.099,PEARL if i%2==0 else ENAMEL,0.28)
		_arc(root,shoulder+d*0.17,elbow+d*.16,top,.031,GILT,0.27)
		if i%2==0:
			var end := _out(yaw+.32)*.87+UP*3.08
			_arc(d*.88+UP*2.02,d*1.24+UP*2.48,end-d*.18-UP*.2,end,0.081,ENAMEL,0.15)
			_pearl(end,.073,.114,WINDOW)
	_pearl(UP*2.78,.31,.48,FIBRE)
	_pearl(UP*3.71,.102,.16,GILT)
	_pearl(UP*3.96,.067,.133,WINDOW)
