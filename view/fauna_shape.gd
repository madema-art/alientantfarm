## Body plans share a sweep skeleton. Each ring carries anatomical coordinates
## (arc progress, polar angle), a tissue ID and left/right symmetry to the GPU.
extends RefCounted

enum { SKIN, EYE, LID, FIN, WHISKER, LANTERN, FRILL, PADDLE, MOUTH, STREAMER, FIBRE }
var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _uv := PackedVector2Array()
var _tissue := PackedVector2Array()
var _tris := PackedInt32Array()
var _near: bool


func build(morph: int, close: bool) -> ArrayMesh:
	_near = close
	# Face, shoulder, waist and caudal taper. Forward is -Z.
	var depth: float = [1.13, 1.0, 0.84][morph]
	var length: float = [0.88, 1.0, 1.17][morph]
	var rings := []
	for k in [
		[-.602, -.018, .001, .001], [-.58, -.014, .128, .102],
		[-.48, .0, .251, .215], [-.32, .03, .299, .263],
		[-.13, .025, .281, .25], [.13, -.013, .226, .204],
		[.35, -.022, .134, .124], [.56, .012, .065, .061],
		[.72, .063, .026, .034], [.79, .086, .001, .001],
	]:
		rings.append([Vector3(0,k[1],k[0] * length if k[0]>0 else k[0]), k[2],k[3]*depth])
	_sweep(SKIN,0,rings,24,Vector3.RIGHT)
	for side in [-1,1]:
		_face(side,depth,morph)
		_fins(side,length,morph)
		_tail(side,length,morph)
	# A sheaf of flexible, tapered strands held across the ventral paddles.
	for j in [-1,0,1]:
		var fibre := []
		for k in [-2,-1,0,1,2]:
			var radius := 0.003 if absi(k)==2 else 0.035
			var knot := Vector3(k*(0.262-0.03*absi(j)), -0.258*depth+0.041*k*k, -0.215+j*0.074+0.034*k*j)
			fibre.append([knot,radius,radius])
		_sweep(FIBRE,j,fibre,8,Vector3.UP,false)
	if _near:
		_sweep(MOUTH,0,[
			[Vector3(-.062,-.056,-.589),.003,.003],
			[Vector3(0,-.069,-.594),.009,.009],
			[Vector3(.062,-.056,-.589),.003,.003],
		],6,Vector3.UP)
	var mesh := ArrayMesh.new()
	var buffers := []
	buffers.resize(Mesh.ARRAY_MAX)
	buffers[Mesh.ARRAY_VERTEX] = _points
	buffers[Mesh.ARRAY_NORMAL] = _normals
	buffers[Mesh.ARRAY_TEX_UV] = _uv
	buffers[Mesh.ARRAY_TEX_UV2] = _tissue
	buffers[Mesh.ARRAY_INDEX] = _tris
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, buffers)
	return mesh


func _face(s: float, depth: float, morph: int) -> void:
	var eye := Vector3(s*.193,.039,-.486)
	var dir := Vector3(s*.614,.103,-.782).normalized()
	if _near:
		_pearl(LID,s,eye,dir,.132,.059)
	_pearl(EYE,s,eye+dir*.023,dir,.109,.063)
	# Paired sensory barbels
	var tip := Vector3(s*(.22+morph*.075), (.52-morph*.043)*depth,-.33-morph*.097)
	_sweep(WHISKER,s,[
		[Vector3(s*.078,.193*depth,-.307),.027,.022],
		[Vector3(s*.103,.317*depth,-.319),.018,.016],
		[Vector3(s*.146,(.421-morph*.039)*depth,-.316-morph*.061),.012,.012],
		[tip,.009,.009],
	],8,Vector3.BACK)
	_pearl(LANTERN,s,tip,Vector3.UP,.031,.052)
	# Fan of branchial plumes
	for j in (3 if _near else 2):
		var a := .92-j*.67
		var root := Vector3(s*.196,.08-j*.066,-.239+j*.037)
		var offset := Vector3(s*cos(a),sin(a),.0)
		var end := root+offset*(.345-j*.041)+Vector3.BACK*(.18+j*.04)
		_sweep(FRILL,s,[
			[root, .035,.028],
			[root+offset*.17+Vector3.BACK*.031, .062,.039],
			[end-Vector3.BACK*.074,.035,.021],
			[end,.001,.001],
		],8,Vector3.UP if j!=0 else Vector3.RIGHT)


func _fins(s: float, length: float, morph: int) -> void:
	# A short rudder, a wide scalloped sail, or a swept-back crescent.
	var wingtip: Vector3 = [Vector3(.57,.149,.541),Vector3(.92,.185,.192),Vector3(.68,.166,.859)][morph]
	wingtip.x *= s
	_sweep(FIN,s,[
		[Vector3(s*.133,.032,.081), .131,.049],
		[Vector3(s*.31,.058,.151), .202,.064],
		[Vector3(s*.45,.095,.175),.224 if morph==1 else .157,.052],
		[wingtip.lerp(Vector3(s*.45,.145,.285),.42),.171 if morph==1 else .084,.027],
		[wingtip,.002,.002],
	],14,Vector3.BACK if morph==1 else Vector3(s,0,-.42))
	# Each swimmer carries its little ventral sculls in tandem.
	for i in 2:
		var start := Vector3(.132*s,-.118,(-.184+.287*i)*length)
		_sweep(PADDLE,s,[
			[start,.056,.052],
			[start+Vector3(.11*s,-.087,.042),.069,.05],
			[start+Vector3(.152*s,-.139,.161),.054,.023],
			[start+Vector3(.188*s,-.159,.229),.003,.003],
		],8,Vector3(s,0,-1))


func _tail(s: float, length: float, morph: int) -> void:
	var w: float = [.171,.228,.137][morph]
	var center := Vector3(0,.059,.664*length)
	_sweep(STREAMER,s,[
		[center,.044,.032],
		[center+Vector3(s*w*.49,.033,.14),.084,.043],
		[center+Vector3(s*w,.063,.257),.068,.037],
		[center+Vector3(s*w*1.16,.124,.353),.002,.002],
	],10,Vector3.RIGHT)
	if morph == 0 and not _near:
		return
	_sweep(WHISKER,s,[
		[center,.022,.021],
		[center+Vector3(s*w*.4,.081,.18),.017,.015],
		[center+Vector3(s*w*.62,.109,.362),.011,.012],
		[center+Vector3(s*w*.72,.064,.456+morph*.094),.003,.003],
	],6,Vector3.RIGHT)


func _pearl(tissue: int, side: float, center: Vector3, dir: Vector3, radius: float, length: float) -> void:
	var rings := []
	var steps := (10 if _near else 5) if tissue != LANTERN else (6 if _near else 4)
	for j in steps+1:
		var angle := PI*j/steps
		var r := maxf(.0001, radius*sin(angle))
		rings.append([center+dir*length*cos(angle),r,r])
	_sweep(tissue,side,rings,20 if tissue!=LANTERN else 8,Vector3.RIGHT if tissue==LANTERN else Vector3.UP,false)


func _sweep(tissue: int, side: float, knots: Array, radial: int, axis: Vector3, smooth := true) -> void:
	var sides := radial if _near else maxi(radial/2,4)
	var sub := 4 if smooth and _near else 1
	if not _near and tissue in [SKIN, FIN, FRILL, STREAMER]:
		sub = 2
	var n := (knots.size()-1)*sub
	var base := _points.size()
	var spine := PackedVector3Array()
	var width := PackedVector2Array()
	for i in n+1:
		var k := mini(i/sub,knots.size()-2)
		var a: Array = knots[maxi(k-1,0)]
		var b: Array = knots[k]
		var c: Array = knots[k+1]
		var d: Array = knots[mini(k+2,knots.size()-1)]
		var u := float(i-k*sub)/sub
		spine.append(b[0].cubic_interpolate(c[0],a[0],d[0],u))
		width.append(Vector2(b[1],b[2]).cubic_interpolate(Vector2(c[1],c[2]),Vector2(a[1],a[2]),Vector2(d[1],d[2]),u))
	for i in n+1:
		var tangent := (spine[mini(i+1,n)]-spine[maxi(i-1,0)]).normalized()
		var y := tangent.cross(axis).normalized()
		var x := y.cross(tangent)
		for j in sides+1:
			var angle := TAU*j/sides
			_points.append(spine[i]+x*width[i].x*cos(angle)+y*width[i].y*sin(angle))
			_uv.append(Vector2(float(i)/n,float(j)/sides))
			_tissue.append(Vector2(tissue,side))
	for i in n+1:
		for j in sides+1:
			var v := base+i*(sides+1)+j
			var u := v-j
			var across := _points[u+(j+1)%sides]-_points[u+(j+sides-1)%sides]
			var along := _points[v+(sides+1 if i<n else 0)]-_points[v-(sides+1 if i>0 else 0)]
			_normals.append(across.cross(along).normalized())
			if i<n and j<sides:
				_tris.append_array(PackedInt32Array([v,v+sides+1,v+1,v+1,v+sides+1,v+sides+2]))
