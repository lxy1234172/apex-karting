extends "res://scripts/scenery/landscape.gd"

const WATER := -0.30
const CREAM := Color("#f7e8c4")
const MARINE := Color("#235468")
const RED := Color("#c34435")
const TIMBER := Color("#825841")
var water := ShaderMaterial.new()
var elapsed := 0.0

func configure() -> void:
	preview_station = 150.0
	sun_angles = Vector3(-28, -58, 0)
	sunlight = Color("#ffe4b5")
	zenith = Color("#3284b8")
	horizon = Color("#e6e6d5")
	fog_density = 0.00142
	cloud_cover = 0.32
	turf_low = Color("#416636")
	turf_high = Color("#8aa350")
	gravel = Color("#a49071")
	pit_wall = Color("#d3e1d5")
	pit_trim = MARINE

func dress_garage(parts: Batch) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.18
	ring.outer_radius = 0.32
	ring.rings = 18
	ring.ring_segments = 6
	parts.prototype("LifeRings", ring)
	for end: float in [-1, 1]:
		var z := 11.7 * end
		parts.column(Vector3(0, 4.62, z), 0.057, 5.12, CREAM)
		parts.tri(Vector3(0, 7, z), Vector3(0, 6.58, z + 1.42), Vector3(0, 6.14, z), RED)
		parts.tri(Vector3(0, 5.87, z), Vector3(0, 5.53, z + 1.05), Vector3(0, 5.17, z), MARINE)
		parts.put("LifeRings", Vector3(1.07, 1.43, end * 13.60), Vector3.ONE, RED, Basis(Vector3.RIGHT, PI / 2))
	parts.box(Vector3(-0.44, 4.09, 0.4), Vector3(5.5, 0.23, 15.2), CREAM)
	for i in 8:
		var z := -11.3 + 3.18 * i
		parts.box(Vector3(4.02, 2.38, z), Vector3(1.62, 0.105, 3.18), MARINE if i % 2 else CREAM, Basis(Vector3.BACK, -0.17))
		parts.rod(Vector3(4.71, -0.18, z - 1.59), Vector3(4.71, 2.28, z - 1.59), 0.072, CREAM)

# Signed metres into the water. The quay widens under the pit garages.
func _west(z: float) -> float:
	var apron := 12.0 * smoothstep(5.0, 17.0, z) * (1.0 - smoothstep(45.0, 60.0, z))
	return -20.5 - 1.4 * sin(z * 0.15) - apron

func _north(x: float) -> float:
	return -60.0 + 2.3 * sin(x * 0.071)

func _south(x: float) -> float:
	return 123.0 - 2.4 * sin(x * 0.083)

func _waterline(p: Vector2) -> float:
	return maxf(_west(p.y) - p.x, maxf(p.y - _south(p.x), _north(p.x) - p.y))

func ground_height(p: Vector2) -> float:
	var d := _waterline(p)
	var bank := lerpf(super.ground_height(p), WATER + 0.32, smoothstep(-8.0, -3.8, d))
	return bank - 1.95 * smoothstep(-1.7, 2.5, d)

func populate() -> void:
	hills(452.0, 49, 1.61, Color("#3a5562"), Color("#526d76"))
	hills(322.0, 22, 0.32, Color("#334d42"), Color("#446452"))
	_harbour()
	_viaduct()
	_lighthouse(Vector2(14, -65))
	for z in [-29.0, 64.0, 86.0]:
		_jetty(Vector2(-13.0, z), 0.0, 21)
	_jetty(Vector2(16, -53), -PI * 0.5, 15)
	_jetty(Vector2(68, 115), PI * 0.5, 27)
	_boathouse(Vector2(-24.5, 86), 0.0, RED)
	_boathouse(Vector2(68, 130), PI * 0.5, MARINE)
	var sails := [RED, Color("#ffba43"), MARINE, Color("#26a49f")]
	for i in 20:
		var along := rng.randf_range(-20, 155)
		var p := Vector2(along, rng.randf_range(-111, -74)) if i < 7 else Vector2(along, rng.randf_range(145, 187))
		if i >= 13:
			p = Vector2(rng.randf_range(-66, -37), 20.0 * (i - 13) - 38.0)
		_sailboat(p, rng.randf_range(-1.9, 1.9), rng.randf_range(0.7, 1.25), sails[i % sails.size()])
	_sailboat(Vector2(-30, 69), -0.6, 0.93, Color("#f3a329"))
	_sailboat(Vector2(56, -67), 0.68, 1.15, MARINE)
	_sailboat(Vector2(95, 132), -0.22, 1.2, RED)
	for p in [Vector2(-13.3, -6), Vector2(-14, 8), Vector2(-12.9, 52), Vector2(-12, 75),
			Vector2(9, 107), Vector2(33, 112), Vector2(113, 105), Vector2(130, 62),
			Vector2(137, 21), Vector2(131, -21), Vector2(105, -43), Vector2(48, -43), Vector2(-11, -38)]:
		_willow(p, rng.randf_range(7.4, 11.5))
	for i in 105:
		var p := Vector2(rng.randf_range(134, 238), rng.randf_range(-45, 106))
		if clear_of_track(p, 16.0):
			broadleaf(p, rng.randf_range(5.0, 10.0), Color("#547b43").lightened(rng.randf_range(0.0, 0.11)))
	for i in 108:
		var p := Vector2(rng.randf_range(-12, 128), rng.randf_range(-50, 115))
		if clear_of_track(p, 10.5) and _waterline(p) < -4.5:
			trees.clump(land(p) + Vector3.UP * 0.44, Vector3(1.55, 0.94, 1.6), Color("#6c923f"), i)
	for i in 135:
		var z := rng.randf_range(-49, 116)
		var p := Vector2(_west(z), z)
		if i > 50:
			var x := rng.randf_range(-13, 142)
			p = Vector2(x, _south(x) if i % 2 == 0 else _north(x))
		for stem in 9:
			var q := p + Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6))
			var foot := Vector3(q.x, WATER - 0.15, q.y)
			var tip := foot + Vector3(rng.randf_range(-0.32, 0.32), rng.randf_range(0.86, 1.52), 0.08)
			trees.rod(foot, tip, 0.042, Color("#a4a558"), 0.28, 4)

func _harbour() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Use the same shoreline for the ground and the water mesh. End the
	# water underneath the raised bank, away from low spots on the road.
	# Ripples are shaded per pixel. A strip per bank is enough to cover
	# the entire bay and avoids tessellating tens of thousands of flat cells.
	for z in range(-320, 382, 2):
		Geo.quad(surface, Vector3(-310, WATER, z + 2), Vector3(_west(z + 2) + 2.1, WATER, z + 2),
			Vector3(_west(z) + 2.1, WATER, z), Vector3(-310, WATER, z))
	for x in range(-22, 374, 2):
		Geo.quad(surface, Vector3(x, WATER, _north(x) + 2.1), Vector3(x + 2, WATER, _north(x + 2) + 2.1),
			Vector3(x + 2, WATER, -320), Vector3(x, WATER, -320))
		Geo.quad(surface, Vector3(x, WATER, 382), Vector3(x + 2, WATER, 382),
			Vector3(x + 2, WATER, _south(x + 2) - 2.1), Vector3(x, WATER, _south(x) - 2.1))
	surface.generate_normals()
	surface.index()
	water.shader = preload("res://assets/harbour.gdshader")
	var lake := Geo.mesh(self, surface.commit(), water)
	lake.name = "Bay"
	lake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _viaduct() -> void:
	# The bridge carries the coast road past the harbour.
	var masonry := Color("#b5aa94")
	models.at(Vector3(-89, WATER, -307))
	for i in 23:
		var z := i * 30.0
		models.box(Vector3(0, 3.5, z), Vector3(6.8, 8.2, 2.9), masonry)
		models.box(Vector3(0, 1.0, z), Vector3(7.4, 2.6, 3.8), Color("#766f62"))
		for side in [-1.0, 1.0]:
			var x: float = side * 3.15
			for k in 12:
				var a := PI * k / 12.0
				var b := PI * (k + 1) / 12.0
				var pa := Vector3(x, 2.7 + 4.8 * sin(a), z + 15 - 14.1 * cos(a))
				var pb := Vector3(x, 2.7 + 4.8 * sin(b), z + 15 - 14.1 * cos(b))
				models.quad(pa, pb, Vector3(x, 8.2, pb.z), Vector3(x, 8.2, pa.z), masonry)
				if side > 0:
					var depth := Vector3.LEFT * 6.3
					models.quad(pa, pb, pb + depth, pa + depth, masonry.darkened(0.31))
				models.beam(pa, pb, 0.44, CREAM)
		models.box(Vector3(0, 8.45, z + 15), Vector3(7.4, 0.87, 30.02), masonry)
		models.box(Vector3(3.45, 9.33, z + 15), Vector3(0.25, 0.95, 30.02), CREAM)
		models.rod(Vector3(3.45, 8.8, z), Vector3(3.45, 13, z), 0.061, MARINE)
		models.beam(Vector3(3.45, 13, z), Vector3(1.9, 13, z), 0.16, MARINE)
	models.world()

func _lighthouse(p: Vector2) -> void:
	models.at(Vector3(p.x, WATER, p.y))
	models.column(Vector3(0, 0.6, 0), 4.35, 2.3, Color("#706d60"), 0.85, 14)
	for level in 5:
		var radius := 2.65 - 0.25 * level
		models.column(Vector3(0, 3.2 + level * 3.0, 0), radius, 3.02, CREAM if level % 2 == 0 else RED, (radius - 0.25) / radius, 20)
		models.box(Vector3(0, 3.2 + level * 3.0, radius - 0.12), Vector3(0.48, 0.98, 0.12), MARINE)
	models.column(Vector3(0, 16.8, 0), 2.15, 0.46, MARINE, 1, 20)
	models.column(Vector3(0, 18.16, 0), 1.13, 2.45, Color("#ffdd85"), 1.0, 12)
	for i in 12:
		var v := Vector3(cos(i * PI / 6), 0, sin(i * PI / 6))
		var w := Vector3(cos((i + 1) * PI / 6), 0, sin((i + 1) * PI / 6))
		models.rod(v * 1.17 + Vector3.UP * 17, v * 1.17 + Vector3.UP * 19.4, 0.061, MARINE)
		models.rod(v * 2 + Vector3.UP * 17, v * 2 + Vector3.UP * 17.95, 0.044, MARINE)
		models.beam(v * 2 + Vector3.UP * 17.95, w * 2 + Vector3.UP * 17.95, 0.075, MARINE)
	models.column(Vector3(0, 19.86, 0), 1.77, 1.24, RED, 0.10, 16)
	models.column(Vector3(0, 21.2, 0), 0.065, 2.3, MARINE)
	models.tri(Vector3(0, 22.2, 0), Vector3(2.1, 21.85, 0), Vector3(0, 21.4, 0), RED)
	models.world()

func _jetty(p: Vector2, yaw: float, length: int) -> void:
	models.at(Vector3(p.x, WATER, p.y), yaw)
	for i in length:
		models.box(Vector3(-i, 0.72, 0), Vector3(0.98, 0.25, 3.25), TIMBER.lightened(0.06 * (i % 3)))
		if i % 3 == 0:
			for side in [-1, 1]:
				models.column(Vector3(-i, 0.53, 1.5 * side), 0.135, 2.2, TIMBER)
				models.column(Vector3(-i, 1.60, 1.5 * side), 0.144, 0.23, CREAM)
	models.world()

func _boathouse(p: Vector2, yaw: float, wall: Color) -> void:
	models.at(Vector3(p.x, WATER + 0.8, p.y), yaw)
	models.box(Vector3(0, 1.4, 0), Vector3(9.2, 3.1, 4.2), wall)
	models.gable(9.2, 4.2, 2.9, 1.8, CREAM, Color("#3b565b"))
	for i in 6:
		for side in [-1.0, 1.0]:
			var x := 1.81 * i - 4.53
			models.box(Vector3(x, 0.94, side * 2.11), Vector3(0.14, 4.1, 0.15), CREAM)
			if i < 5:
				models.box(Vector3(x + 0.9, 1.62, side * 2.12), Vector3(1.31, 1.16, 0.10), CREAM)
				models.box(Vector3(x + 0.9, 1.62, side * 2.16), Vector3(1.06, 0.92, 0.10), Color("#416372"))
	models.world()

func _sailboat(p: Vector2, yaw: float, size: float, accent: Color) -> void:
	models.at(Vector3(p.x, WATER, p.y), yaw)
	models.frame.basis = models.frame.basis.scaled_local(Vector3.ONE * size)
	for side: float in [-1, 1]:
		models.quad(Vector3(-2.9, -0.2, 0.55 * side), Vector3(2.65, -0.2, 0.55 * side),
			Vector3(3.8, 0.88, 0.97 * side), Vector3(-3.4, 0.88, 0.97 * side), CREAM)
		models.box(Vector3(0.20, 0.88, 0.93 * side), Vector3(7.25, 0.18, 0.12), accent)
	models.box(Vector3(0.2, 0.63, 0), Vector3(6.14, 0.41, 1.68), MARINE)
	models.rod(Vector3(0, 0.6, 0), Vector3(0, 10.3, 0), 0.055, MARINE, 0.6)
	models.tri(Vector3(-3.0, 1.68, 0), Vector3(-0.12, 1.70, 0), Vector3(-0.12, 10, 0), CREAM)
	models.tri(Vector3(0.18, 1.39, 0), Vector3(3.95, 1.12, 0), Vector3(0.18, 9.4, 0), accent)
	models.tri(Vector3(0, 10.25, 0), Vector3(-1.6, 10.12, 0), Vector3(0, 9.87, 0), accent)
	models.world()

func _willow(p: Vector2, h: float) -> void:
	var base := land(p)
	var wood := Color("#715139")
	trees.rod(base - Vector3.UP * 0.3, base + Vector3.UP * h * 0.51, h * 0.057, wood, 0.62)
	for limb in 7:
		var angle := limb * 2.40
		var dir := Vector3(cos(angle), 0, sin(angle))
		var tip := base + (dir * 0.25 + Vector3.UP * (0.65 + 0.12 * sin(angle * 3))) * h
		trees.rod(base + Vector3.UP * h * 0.34, tip, 0.18, wood, 0.48)
		trees.clump(tip, Vector3(0.24, 0.21, 0.24) * h, Color("#5e893f").lightened(0.035 * (limb % 3)), angle)
		for j in 6:
			var drop := h * rng.randf_range(0.26, 0.51)
			var a := angle + rng.randf_range(-0.96, 0.96)
			var root := tip + Vector3(cos(a), 0, sin(a)) * h * 0.165
			var leaves := Color("#81a94e").darkened(rng.randf_range(0, 0.25))
			trees.rod(root + Vector3.UP * 0.43, root - Vector3.UP * drop + dir * 0.21, h * 0.04, leaves, 0.06, 5)

func set_weather(wetness: float, cloud: float, wind_velocity: Vector2) -> void:
	super.set_weather(wetness, cloud, wind_velocity)
	water.set_shader_parameter("overcast", cloud)
	water.set_shader_parameter("breeze", wind_velocity)

func advance(delta: float) -> void:
	elapsed += delta
	water.set_shader_parameter("elapsed", elapsed)
