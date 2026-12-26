extends RefCounted

static func material(color: Color, roughness := 0.78, metal := 0.0) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = roughness
	result.metallic = metal
	return result

static func mesh(parent: Node3D, shape: Mesh, mat: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = shape
	part.material_override = mat
	part.position = at
	parent.add_child(part)
	return part

static func box(parent: Node3D, size: Vector3, mat: Material, at: Vector3) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return mesh(parent, shape, mat, at)

static func sphere(parent: Node3D, size: Vector3, mat: Material, at: Vector3) -> MeshInstance3D:
	var shape := SphereMesh.new()
	shape.radial_segments = 24
	shape.rings = 12
	var part := mesh(parent, shape, mat, at)
	part.scale = size
	return part

static func tube(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material, sides := 12) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = a.distance_to(b)
	shape.radial_segments = sides
	shape.rings = 1
	var part := mesh(parent, shape, mat, (a + b) * 0.5)
	var axis := (b - a).normalized()
	part.quaternion = Quaternion(Vector3.UP, axis)
	return part

static func label(parent: Node3D, content: String, at: Vector3, size: float, color: Color) -> Label3D:
	var label_node := Label3D.new()
	label_node.text = content
	label_node.font_size = 100
	label_node.pixel_size = size / 100.0
	label_node.outline_size = 0
	label_node.modulate = color
	label_node.position = at
	parent.add_child(label_node)
	return label_node

static func point(p: Vector2, height: float) -> Vector3:
	return Vector3(p.x, height, p.y)

static func quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv0 := Vector2.ZERO, uv1 := Vector2.ONE) -> void:
	surface.set_uv(uv0)
	surface.add_vertex(a)
	surface.set_uv(uv1)
	surface.add_vertex(c)
	surface.set_uv(Vector2(uv1.x, uv0.y))
	surface.add_vertex(b)
	surface.set_uv(uv0)
	surface.add_vertex(a)
	surface.set_uv(Vector2(uv0.x, uv1.y))
	surface.add_vertex(d)
	surface.set_uv(uv1)
	surface.add_vertex(c)
