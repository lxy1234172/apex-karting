extends RefCounted

const Geo = preload("res://scripts/geometry.gd")
const FABRIC = preload("res://assets/race_fabric.gdshader")

class Group:
	var tool := SurfaceTool.new()
	var colors := PackedColorArray()
	var properties := PackedVector2Array()

	func _init() -> void:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)

	func add_finish(count: int, tint: Color, finish: Vector2) -> void:
		var color_data := PackedColorArray()
		color_data.resize(count)
		color_data.fill(tint)
		colors.append_array(color_data)
		var surface_data := PackedVector2Array()
		surface_data.resize(count)
		surface_data.fill(finish)
		properties.append_array(surface_data)

	func build() -> ArrayMesh:
		if colors.is_empty():
			return tool.commit()
		var data := tool.commit_to_arrays()
		assert(colors.size() == data[Mesh.ARRAY_VERTEX].size())
		data[Mesh.ARRAY_COLOR] = colors
		data[Mesh.ARRAY_TEX_UV] = properties
		var result := ArrayMesh.new()
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		return result

var finish := ShaderMaterial.new()
var cloth := ShaderMaterial.new()

func _init() -> void:
	finish.shader = preload("res://assets/kart_finish.gdshader")
	cloth.shader = FABRIC
	cloth.set_shader_parameter("use_vertex_colour",true)

# Bake only direct mesh children. Articulation nodes, labels, the display
# and independently switched LEDs retain their own transforms/materials.
func combine(parent: Node3D) -> void:
	var grouped: Dictionary[Array, Group] = {}
	for child in parent.get_children():
		if not child is MeshInstance3D:
			continue
		var part := child as MeshInstance3D
		# A straight tube needs no extra loop between the ends. Preserve
		# the radial profile, both caps and the smoothed side normals.
		if part.mesh is CylinderMesh:
			part.mesh.rings = 0
		var material := part.material_override
		var tint := Color.WHITE
		var values := Vector2.ZERO
		if material is StandardMaterial3D and material.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL:
			tint = material.albedo_color
			values = Vector2(material.roughness,material.metallic)
			material = finish
		elif material is ShaderMaterial and material.shader == FABRIC:
			tint = material.get_shader_parameter("dye")
			material = cloth
		var key := [material, part.cast_shadow]
		if not grouped.has(key):
			grouped[key] = Group.new()
		var group := grouped[key]
		for surface in part.mesh.get_surface_count():
			group.tool.append_from(part.mesh,surface,part.transform)
			if material == finish or material == cloth:
				var vertices: PackedVector3Array = part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
				group.add_finish(vertices.size(),tint,values)
		part.free()
	for key in grouped:
		var mesh := grouped[key].build()
		Geo.mesh(parent,mesh,key[0]).cast_shadow = key[1]
