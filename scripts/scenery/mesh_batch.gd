extends RefCounted

# Small, repeated parts (window frames, pillars, leaves) share one draw per
# prototype. A local frame lets each building be laid out in its own axes.
class Group:
	var mesh: Mesh
	var poses: Array[Transform3D] = []
	var colors: Array[Color] = []

var frame := Transform3D.IDENTITY
var _groups: Dictionary[String, Group] = {}
var _faces: SurfaceTool

func at(position: Vector3, yaw := 0.0) -> void:
	frame = Transform3D(Basis(Vector3.UP, yaw), position)

func world() -> void:
	frame = Transform3D.IDENTITY

func prototype(key: String, mesh: Mesh) -> void:
	var group := Group.new()
	group.mesh = mesh
	_groups[key] = group

func put(key: String, position: Vector3, size: Vector3, color: Color, axes := Basis.IDENTITY) -> void:
	var group := _groups[key]
	group.poses.append(frame * Transform3D(axes.scaled_local(size), position))
	group.colors.append(color)

func box(p: Vector3, size: Vector3, tint: Color, axes := Basis.IDENTITY) -> void:
	if not _groups.has("TimberAndMasonry"):
		prototype("TimberAndMasonry", BoxMesh.new())
	put("TimberAndMasonry", p, size, tint, axes)

func beam(a: Vector3, b: Vector3, thickness: float, tint: Color, depth := 0.0) -> void:
	var axis := b - a
	var axes := Basis(Quaternion(Vector3.UP, axis.normalized()))
	box((a + b) * 0.5, Vector3(thickness, axis.length(), depth if depth > 0 else thickness), tint, axes)

func column(p: Vector3, radius: float, height: float, tint: Color, taper := 1.0, sides := 10, axes := Basis.IDENTITY) -> void:
	var key := "Column_%d_%d" % [sides, roundi(taper * 100.0)]
	if not _groups.has(key):
		var shape := CylinderMesh.new()
		shape.bottom_radius = 1.0
		shape.top_radius = taper
		shape.height = 1.0
		shape.radial_segments = sides
		shape.rings = 0
		prototype(key, shape)
	put(key, p, Vector3(radius, height, radius), tint, axes)

func rod(a: Vector3, b: Vector3, radius: float, tint: Color, taper := 1.0, sides := 7) -> void:
	var axis := b - a
	column((a + b) * 0.5, radius, axis.length(), tint, taper, sides, Basis(Quaternion(Vector3.UP, axis.normalized())))

# A broken silhouette for boulders and broadleaf tree crowns. Unlike ellipsoids
# these have asymmetric shoulders and deliberately flat, individually shaded facets.
func clump(p: Vector3, radii: Vector3, color: Color, yaw := 0.0) -> void:
	if not _groups.has("Clumps"):
		var mesh := SurfaceTool.new()
		mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		var lower := PackedVector3Array([Vector3(0.075, -0.94, 0.1)])
		for tier in 4:
			var upper := PackedVector3Array()
			var h: float = [-0.61, -0.04, 0.61, 1.0][tier]
			var r: float = [0.72, 1.0, 0.76, 0.0][tier]
			for i in 8:
				var a := i * PI / 4.0 + 0.31 * tier
				var rr := r * (0.97 + 0.13 * sin(i * 13.81 + tier * 5.3))
				var point := Vector3(cos(a) * rr, h + rr * 0.12 * cos(a * 3.1 + tier), sin(a) * rr)
				upper.append(point if tier < 3 else Vector3(-0.12, 1.0, 0.07))
			for i in 8:
				var j := (i + 1) % 8
				var a := lower[i % lower.size()]
				var b := lower[j % lower.size()]
				if tier > 0:
					_facet(mesh, a, b, upper[i])
				if tier < 3:
					_facet(mesh, upper[i], b, upper[j])
			lower = upper
		mesh.generate_normals()
		prototype("Clumps", mesh.commit())
	put("Clumps", p, radii, color, Basis(Vector3.UP, yaw))

static func _facet(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)

# Custom walls, pitched roofs, sails and rock strata. Supply points in
# counterclockwise order seen from the outward side.
func tri(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	if _faces == null:
		_faces = SurfaceTool.new()
		_faces.begin(Mesh.PRIMITIVE_TRIANGLES)
	_faces.set_color(color)
	_facet(_faces, frame * a, frame * c, frame * b)

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	tri(a, b, c, color)
	tri(a, c, d, color)

# Roof ridge runs along local X. The two eaves shade the long facades.
func gable(width: float, depth: float, eaves: float, rise: float, wall: Color, tiles: Color, overhang := 0.35) -> void:
	var x := width * 0.5
	var z := depth * 0.5
	var top := eaves + rise
	var angle := atan2(rise, z)
	var span := (z + overhang) / cos(angle)
	for side: float in [-1.0, 1.0]:
		var edge := Vector3(side * x, eaves, 0)
		tri(edge + Vector3.BACK * side * z, edge + Vector3.FORWARD * side * z, Vector3(side * x, top, 0), wall)
		var c := Vector3(0, top - 0.5 * span * sin(angle), side * (z + overhang) * 0.5)
		box(c, Vector3(width + overhang * 2.0, 0.16, span + 0.06), tiles, Basis(Vector3.RIGHT, side * angle))
	box(Vector3(0, top + 0.08, 0), Vector3(width + overhang * 2.2, 0.14, 0.24), tiles.lightened(0.09))

# Godot culls an entire MultiMesh at once, including in the sun's shadow
# passes. Partition large groups so a visible sign or tree cannot cause the
# whole circuit to be submitted. Keep small groups in a single draw.
static func instances(parent: Node3D, title: String, shape: Mesh, poses: Array[Transform3D],
		colors: Array[Color], material: Material, shadows: bool, spatial := true) -> void:
	var split := spatial and poses.size() > 180
	var cells: Dictionary[Vector2i, Array] = {}
	for i in poses.size():
		var p := poses[i].origin
		var cell := Vector2i(floori(p.x / 96.0), floori(p.z / 96.0)) if split else Vector2i.ZERO
		if not cells.has(cell):
			cells[cell] = []
		cells[cell].append(i)
	for cell in cells:
		var indices := cells[cell]
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = true
		multi.mesh = shape
		multi.instance_count = indices.size()
		for j in indices.size():
			multi.set_instance_transform(j, poses[indices[j]])
			multi.set_instance_color(j, colors[indices[j]])
		var node := MultiMeshInstance3D.new()
		if not title.is_empty():
			node.name = "%s_%d_%d" % [title, cell.x, cell.y] if split else title
		node.multimesh = multi
		node.material_override = material
		if not shadows:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)

func finish(parent: Node3D, shadows := true) -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.86
	for key in _groups:
		var group := _groups[key]
		instances(parent, key, group.mesh, group.poses, group.colors, mat, shadows)
	if _faces != null:
		_faces.generate_normals()
		var faces := MeshInstance3D.new()
		faces.name = "Facets"
		faces.mesh = _faces.commit()
		var double_sided: StandardMaterial3D = mat.duplicate()
		double_sided.cull_mode = BaseMaterial3D.CULL_DISABLED
		faces.material_override = double_sided
		if not shadows:
			faces.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(faces)
	_groups.clear()
	_faces = null
	world()
