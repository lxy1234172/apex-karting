extends RefCounted

# A sequence of oriented cross-sections in metres. U cross V points along
# the sweep. Paint, pads and piping use the same sections as the shell.
const Geo = preload("res://scripts/geometry.gd")
var centres := PackedVector3Array()
var axes_u := PackedVector3Array()
var axes_v := PackedVector3Array()
var powers := PackedFloat32Array()

func ring(centre: Vector3, u: Vector3, v: Vector3, exponent := 1.0) -> void:
	centres.append(centre)
	axes_u.append(u)
	axes_v.append(v)
	powers.append(exponent)

func _point(i: int, angle: float, offset: float) -> Vector3:
	var u := axes_u[i]
	var v := axes_v[i]
	var x := cos(angle)
	var y := sin(angle)
	if absf(offset) > 0.0:
		u += u.normalized() * offset
		v += v.normalized() * offset
	return centres[i] + u * signf(x) * pow(absf(x), powers[i]) + v * signf(y) * pow(absf(y), powers[i])

func point(at: float, angle: float, offset := 0.0) -> Vector3:
	var lo := clampi(floori(at), 0, centres.size() - 1)
	var a := _point(lo, angle, offset)
	if lo == centres.size() - 1 or at == lo:
		return a
	return a.lerp(_point(lo + 1, angle, offset), at - lo)

func solid(parent: Node3D, mat: Material, sides := 24, caps := true) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv(Vector2.ZERO)
	var previous := PackedVector3Array()
	for row in centres.size():
		var current := PackedVector3Array()
		for i in sides:
			current.append(_point(row, TAU * i / sides, 0.0))
		if row > 0:
			for i in sides:
				var j := (i + 1) % sides
				Geo.quad(st, previous[i], previous[j], current[j], current[i])
		if caps and (row == 0 or row == centres.size() - 1):
			st.set_smooth_group(1)
			for i in sides:
				var j := (i + 1) % sides
				st.add_vertex(centres[row])
				st.add_vertex(current[i if row == 0 else j])
				st.add_vertex(current[j if row == 0 else i])
			st.set_smooth_group(0)
		previous = current
	return _commit(parent, st, mat)

# Keys are (section index, lower angle, upper angle). Interpolate the cut
# across intermediate rings to keep inlays on the surface in tight bends.
func inlay(parent: Node3D, mat: Material, keys: Array[Vector3], offset := 0.001, steps := 12) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var previous := PackedVector3Array()
	var span := 0.0
	for key in keys:
		span = maxf(span,key.z-key.y)
	steps = mini(steps,maxi(3,ceili(span*6.5)))
	for k in range(1, keys.size()):
		var a := keys[k - 1]
		var b := keys[k]
		var row := a.x
		var max_angle := maxf(absf(a.y-b.y), absf(a.z-b.z))
		var stride := (b.x-a.x) / maxi(1, ceili(max_angle/.18))
		while true:
			var s := a.lerp(b, (row - a.x) / (b.x - a.x))
			var current := PackedVector3Array()
			for i in range(steps + 1):
				current.append(point(row, lerpf(s.y, s.z, float(i) / steps), offset))
			if not previous.is_empty():
				for i in steps:
					Geo.quad(st, previous[i], previous[i + 1], current[i + 1], current[i])
			previous = current
			if row >= b.x:
				break
			row = minf(b.x, minf(row + stride, floorf(row) + 1.0))
		previous = PackedVector3Array()
	var piece := _commit(parent, st, mat)
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return piece

static func _commit(parent: Node3D, surface: SurfaceTool, mat: Material) -> MeshInstance3D:
	surface.generate_normals()
	surface.index()
	return Geo.mesh(parent, surface.commit(), mat)

# Section frames transported along a centreline keep the cord untwisted.
static func cord(parent: Node3D, points: PackedVector3Array, radius: float, mat: Material, sides := 8) -> MeshInstance3D:
	var skin := new()
	var u := Vector3.ZERO
	var last := Vector3.ZERO
	for i in points.size():
		var tangent := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		if i == 0:
			u = tangent.cross(Vector3.UP if absf(tangent.y) < 0.92 else Vector3.RIGHT).normalized()
		else:
			u = Quaternion(last, tangent) * u
		skin.ring(points[i], u * radius, tangent.cross(u) * radius)
		last = tangent
	return skin.solid(parent, mat, sides)
