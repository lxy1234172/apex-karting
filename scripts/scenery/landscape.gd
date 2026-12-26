extends Node3D

const Track = preload("res://scripts/track.gd")
const Geo = preload("res://scripts/geometry.gd")
const Batch = preload("res://scripts/scenery/mesh_batch.gd")
const TERRAIN = preload("res://assets/terrain.gdshader")

var track: Track
var rng := RandomNumberGenerator.new()
var models := Batch.new()
var trees := Batch.new()
var sun_angles := Vector3(-35, -35, 0)
var sunlight := Color("#fff1d1")
var zenith := Color("#4179b4")
var horizon := Color("#cedad8")
var fog_density := 0.00145
var cloud_cover := 0.32
var turf_low := Color("#56703b")
var turf_high := Color("#9da652")
var gravel := Color("#94866e")
var pit_wall := Color("#c5b38e")
var pit_trim := Color("#804638")
var preview_station := -11.0
var terrain := ShaderMaterial.new()
var wind := Vector2.ZERO

func build(layout: Track) -> void:
	track = layout
	name = track.english_name.to_pascal_case() + "Landscape"
	rng.seed = 71021 + 113 * layout.layout
	configure()
	_ground()
	populate()
	trees.finish(_group("Vegetation"))
	models.finish(_group("Landmarks"))

func configure() -> void:
	pass

func populate() -> void:
	pass

# The shared timing room has its windows on +X. Keep all local extensions
# behind the pit fence, leaving the flag line and driver sightlines open.
func dress_garage(_parts: Batch) -> void:
	pass

func set_weather(wetness: float, _cloud: float, wind_velocity: Vector2) -> void:
	wind = wind_velocity
	terrain.set_shader_parameter("wetness", wetness)

func advance(_delta: float) -> void:
	pass

func _group(title: String) -> Node3D:
	var section := Node3D.new()
	section.name = title
	add_child(section)
	return section

func ground_height(p: Vector2) -> float:
	return track.road_height(p) + Track.GRASS_DROP

func land(p: Vector2) -> Vector3:
	return Vector3(p.x, ground_height(p), p.y)

# Only deform distant terrain. The road, run-off and the space under the
# barriers keep the same elevations as the kart's contact model.
func edge_distance(p: Vector2) -> float:
	var edge := (p - track.bounds.get_center()).abs() - track.bounds.size * 0.5
	return maxf(edge.x, edge.y)

func clear_of_track(p: Vector2, clearance := 14.0) -> bool:
	var rel := p - track.points[0]
	var forward := track.tangents[0]
	if absf(rel.dot(forward)) < 49.0 and absf(rel.cross(forward)) < 24.0:
		return false
	if edge_distance(p) >= clearance:
		return true
	return absf(track.closest(p, clearance > 18.0).y) > clearance

# A shared vertex grid avoids rebuilding the same terrain sample four times.
func _ground() -> void:
	const STEP := 3.0
	var area := track.bounds.grow(165.0)
	var nx := ceili(area.size.x / STEP) + 1
	var nz := ceili(area.size.y / STEP) + 1
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	points.resize(nx * nz)
	normals.resize(nx * nz)
	for j in nz:
		for i in nx:
			points[j * nx + i] = land(area.position + Vector2(i, j) * STEP)
	for j in nz:
		for i in nx:
			var k := j * nx + i
			var dx := points[min(k + 1, j * nx + nx - 1)] - points[max(k - 1, j * nx)]
			var dz := points[mini(k + nx, points.size() - nx + i)] - points[maxi(k - nx, i)]
			normals[k] = dz.cross(dx).normalized()
			if i + 1 < nx and j + 1 < nz:
				indices.append_array(PackedInt32Array([k, k + 1, k + nx, k + 1, k + nx + 1, k + nx]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	terrain.shader = TERRAIN
	terrain.set_shader_parameter("grass_low", turf_low)
	terrain.set_shader_parameter("grass_high", turf_high)
	var ground := Geo.mesh(self, mesh, terrain)
	ground.name = "Terrain"
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# Successive rings recede into the haze. Changing radius with height creates
# real traversing ridges with parallax when the kart drives around a bend.
func hills(radius: float, height: float, seed_angle: float, foot: Color, crest: Color, snow := false) -> void:
	var ridges := Batch.new()
	var centre := track.bounds.get_center()
	var steps := 192 if snow else 112
	var tiers := 10 if snow else 5
	var previous := PackedVector3Array()
	for layer in range(tiers + 1):
		var ring := PackedVector3Array()
		var t := float(layer) / tiers
		for i in steps:
			var angle := TAU * i / steps
			var a := angle + seed_angle
			var ridge := sin(a * 5.0) * 0.25 + sin(a * 12.0 + 1.2) * 0.13 + cos(a * 19.0) * 0.08
			var fine := cos(39.0 * a + 3.0 * t) * 0.048 + sin(63.0 * a) * 0.038
			var high := height * (0.76 + ridge + fine * (1.0 if snow else 0.33))
			var fold := sin(18.0 * a + t * 2.5) * 0.052 + cos(37.0 * a - t * 1.6) * 0.032
			var range_r := radius * (0.62 + t * 0.38 + fold + ridge * 0.06)
			var top := lerpf(-15.0, high, t) + height * 0.035 * sin(32.0 * a - t * 4.0)
			var p := centre + Vector2.from_angle(angle) * range_r
			ring.append(Vector3(p.x, top, p.y))
		if layer > 0:
			for i in steps:
				var j := (i + 1) % steps
				var a := previous[i]
				var b := previous[j]
				var c := ring[j]
				var d := ring[i]
				var shade := foot.lerp(crest, t).darkened(rng.randf_range(0.0, 0.10))
				var limit := height * (0.54 + 0.055 * sin(i * 2.75) + 0.09 * sin(i * 0.84))
				var white := Color("#d0e0ec").lerp(Color("#819bb4"), rng.randf_range(0.0, 0.62))
				ridges.tri(a, b, d, white if snow and (a.y + b.y + d.y) / 3.0 > limit else shade)
				ridges.tri(d, b, c, white if snow and (d.y + b.y + c.y) / 3.0 > limit else shade.lightened(0.025))
		previous = ring
	ridges.finish(_group("Ridge%d" % roundi(radius)), false)

func broadleaf(p: Vector2, h: float, tint: Color, width := 0.33) -> void:
	var base := land(p)
	var bark := Color("#644f3e")
	trees.rod(base - Vector3.UP * 0.20, base + Vector3.UP * h * 0.74, h * 0.035, bark, 0.54)
	var angle := rng.randf_range(0, TAU)
	for i in 5:
		var a := angle + i * 2.4
		var y := h * (0.52 + i * 0.085)
		var tip := base + Vector3(cos(a) * width * 0.63, y / h, sin(a) * width * 0.63) * h
		if i < 3:
			trees.rod(base + Vector3.UP * h * 0.28, tip, h * 0.018, bark, 0.40)
		trees.clump(tip, Vector3(width * 0.76, 0.245, width * 0.77) * h, tint.lightened(0.027 * i), a)

func hedge(a: Vector2, b: Vector2, height: float, tint: Color) -> void:
	var count := ceili(a.distance_to(b) / height)
	for i in range(count + 1):
		var p := a.lerp(b, float(i) / count)
		var h := rng.randf_range(0.83, 1.17) * height
		trees.clump(land(p) + Vector3.UP * h * 0.37, Vector3(0.78, 0.68, 0.73) * h, tint.lightened(rng.randf_range(0, 0.085)), float(i))
