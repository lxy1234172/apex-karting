extends "res://scripts/scenery/landscape.gd"

const TIMBER := Color("#6f4432")
const BARK := Color("#594335")
const STONE := Color("#797975")
const CREAM := Color("#ead5b0")
const GLASS := Color("#223e4b")
const STEEL := Color("#394952")
const ROPE := Color("#293036")
const CAR_RED := Color("#c82f21")
const STATION_A := Vector3(-46, 20, 6)
const STATION_B := Vector3(236, 31, -49)
const SEPARATION := 3.4
const SAG := 10.5
const LINE := STATION_B - STATION_A
var cabins: Array[Node3D] = []
var distance := 0.0
var across := Vector3(-LINE.z, 0, LINE.x).normalized()
var span := Vector2(LINE.x, LINE.z).length()

func configure() -> void:
	preview_station = 372.0
	sun_angles = Vector3(-31, 52, 0)
	sunlight = Color("#fff0d6")
	zenith = Color("#1c568c")
	horizon = Color("#a3c5da")
	fog_density = 0.00116
	cloud_cover = 0.26
	turf_low = Color("#3c5636")
	turf_high = Color("#769050")
	gravel = Color("#8e8778")
	pit_wall = Color("#b69471")
	pit_trim = Color("#563d34")

func ground_height(p: Vector2) -> float:
	var bank := smoothstep(23.0, 98.0, edge_distance(p))
	var rise := 26.0 + 9.0 * sin(p.x * 0.054 + p.y * 0.04) + 6.0 * cos(p.y * 0.072 - p.x * 0.04)
	return super.ground_height(p) + bank * rise

func dress_garage(parts: Batch) -> void:
	parts.at(Vector3(-0.75, 0, 0.40), PI * 0.5)
	parts.gable(14.0, 4.6, 3.99, 1.45, TIMBER, Color("#753427"), 0.7)
	parts.box(Vector3(5.3, 5.11, -0.60), Vector3(0.76, 2.16, 0.68), STONE)
	parts.box(Vector3(5.3, 6.26, -0.60), Vector3(0.95, 0.19, 0.88), STEEL)
	parts.world()
	for i in 9:
		var z := i * 3.18 - 12.89
		parts.box(Vector3(3.61, 0.96, z), Vector3(0.26, 2.1, 0.27), TIMBER)
		parts.beam(Vector3(3.61, 1.45, z), Vector3(4.63, 2.26, z), 0.15, TIMBER)
	parts.box(Vector3(4.08, 2.52, 0), Vector3(1.83, 0.17, 27.4), BARK, Basis(Vector3.BACK, -0.20))
	for i in 8:
		parts.box(Vector3(1.69, 3.11, -6.19 + 1.88 * i), Vector3(0.18, 1.76, 0.12), CREAM)

func populate() -> void:
	hills(468, 157, 2.25, Color("#263847"), Color("#485569"), true)
	hills(337, 55, 1.85, Color("#20362f"), Color("#38524d"))
	_forest()
	for p in [Vector2(-24, -34), Vector2(47, -117), Vector2(200, -5), Vector2(211, 24),
			Vector2(174, 100), Vector2(109, 158), Vector2(75, 197), Vector2(-24, 121), Vector2(125, 39)]:
		_outcrop(p)
	_lodge(Vector2(-34, 94), 1.34, 1.22)
	_lodge(Vector2(-40, 116), 1.95, 0.80)
	_lodge(Vector2(12, -112), 0.19, 1.22)
	_lodge(Vector2(78, -114), -0.33, 0.86)
	_lodge(Vector2(208, 64), -1.28, 1.10)
	_lodge(Vector2(136, 131), -2.51, 1.08)
	_lodge(Vector2(31, 196), 3.12, 0.94)
	_gondola_line()

# Alternating high and low branch tips give the firs a broken outline against
# the snow. All trees reuse this single crown, with varied size and rotation.
func _fir_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tier in 6:
		var y := 0.18 + tier * 0.122
		var r := 0.202 - 0.024 * tier
		var tips := PackedVector3Array()
		var count := 18 - tier * 2
		for i in count:
			var a := TAU * i / count + tier * 2.40
			var spread := r * (1.0 if i % 2 == 0 else 0.54) * (1.0 + 0.14 * cos(8.7 * i + tier))
			var lift := 0.012 * sin(i * 3.75 + tier) + (0.0 if i % 2 == 0 else 0.072)
			tips.append(Vector3(cos(a) * spread, y + lift, sin(a) * spread))
		for i in count:
			var next := (i + 1) % count
			var tip := Vector3.UP * minf(1.0, y + 0.34 - tier * 0.023)
			Batch._facet(surface, tips[i], tips[next], tip)
			Batch._facet(surface, tips[next], tips[i], Vector3.UP * (y + 0.028))
	surface.generate_normals()
	return surface.commit()

func _forest() -> void:
	var distant := Batch.new()
	var fir := _fir_mesh()
	trees.prototype("Firs", fir)
	distant.prototype("Firs", fir)
	var area := track.bounds.grow(134.0)
	var palette := [Color("#233d34"), Color("#335342"), Color("#36513b"), Color("#445a38")]
	for patch in 152:
		var centre := Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y))
		for tree in rng.randi_range(5, 12):
			var p := centre + Vector2(rng.randfn(0, 9), rng.randfn(0, 8))
			if not clear_of_track(p, 15.0):
				continue
			if (p.x < -13 and p.x > -57 and p.y > 76 and p.y < 126) or (p.y < -94 and p.y > -124 and p.x > -2 and p.x < 90):
				continue
			if p.distance_to(Vector2(208, 64)) < 14 or p.distance_to(Vector2(136, 131)) < 12 or p.distance_to(Vector2(31, 196)) < 11:
				continue
			if p.distance_to(Vector2(STATION_A.x, STATION_A.z)) < 12 or p.distance_to(Vector2(STATION_B.x, STATION_B.z)) < 12:
				continue
			var far_away := edge_distance(p) > 42.0
			var batch := distant if far_away else trees
			var h := rng.randf_range(7.5, 16.0) * (1.23 if far_away else 0.93)
			var width := h * rng.randf_range(0.82, 1.22)
			var base := land(p)
			batch.box(base + Vector3.UP * h * 0.16, Vector3(0.034, 0.40, 0.034) * h, BARK)
			batch.put("Firs", base, Vector3(width, h, width), palette[rng.randi() % 4], Basis(Vector3.UP, rng.randf() * TAU))
	distant.finish(_group("Timberline"), false)

func _outcrop(centre: Vector2) -> void:
	for i in 18:
		var p := centre + Vector2(rng.randfn(0, 7.0), rng.randfn(0, 5.2))
		if not clear_of_track(p, 14.5):
			continue
		var h := rng.randf_range(1.35, 4.5) * (1.5 if edge_distance(p) > 14 else 0.73)
		var rock := STONE.lerp(Color("#414a4d"), rng.randf())
		if not clear_of_track(p, 11.8 + 1.88 * h):
			continue
		trees.clump(land(p) + Vector3.UP * h * 0.19, Vector3(1.25, 1.0, 0.75) * h, rock, p.x)
		if i % 3 == 0:
			trees.clump(land(p) + Vector3.UP * h, Vector3(0.91, 0.21, 0.68) * h, Color("#495d3d"), p.x)

func _lodge(p: Vector2, yaw: float, size: float) -> void:
	models.at(land(p), yaw)
	models.frame.basis = models.frame.basis.scaled_local(Vector3.ONE * size)
	models.box(Vector3(0, 0.45, 0), Vector3(13.4, 5.1, 8.3), STONE)
	models.box(Vector3(0, 4.48, 0), Vector3(13.6, 3.10, 8.5), TIMBER)
	models.gable(13.6, 8.5, 6.0, 2.67, CREAM, Color("#71362b"), 1.02)
	models.box(Vector3(-4.4, 7.86, -1.1), Vector3(0.92, 3.3, 0.83), STONE)
	models.box(Vector3(-4.4, 9.56, -1.1), Vector3(1.23, 0.17, 1.01), STEEL)
	for side: float in [-1, 1]:
		models.box(Vector3(0, 3.15, side * 4.86), Vector3(14.3, 0.26, 1.64), BARK)
		models.box(Vector3(0, 4.12, side * 5.6), Vector3(14.3, 0.13, 0.13), CREAM)
		for k in 27:
			models.box(Vector3(-7.0 + k * 0.54, 3.67, side * 5.6), Vector3(0.25, 0.90, 0.12), TIMBER)
		for k in 5:
			var x := k * 2.91 - 5.82
			models.box(Vector3(x, 1.46, side * 4.23), Vector3(0.25, 3.3, 0.30), BARK)
			models.beam(Vector3(x, 1.84, side * 4.22), Vector3(x, 3.1, side * 5.44), 0.20, BARK)
			for floor_i in 2:
				var c := Vector3(x, 1.59 + floor_i * 2.84, side * 4.29)
				models.box(c, Vector3(1.66, 1.80, 0.13), CREAM)
				models.box(c + Vector3.BACK * side * 0.09, Vector3(1.37, 1.56, 0.10), GLASS)
				models.box(c + Vector3.BACK * side * 0.15, Vector3(0.09, 1.64, 0.08), CREAM)
			models.box(Vector3(x, 3.79, side * 5.74), Vector3(1.8, 0.36, 0.39), BARK)
			models.box(Vector3(x, 4.04, side * 5.74), Vector3(1.6, 0.20, 0.36), CAR_RED)
	models.world()

# Both the visible cables and the moving hangers sample this span. Each end
# has a half-circle return under the station canopy, with no teleport.
func _cable(t: float, lane: float) -> Vector3:
	return STATION_A.lerp(STATION_B, t) + across * lane - Vector3.UP * (4.0 * SAG * t * (1.0 - t))

func _gondola_line() -> void:
	var yaw := atan2(-LINE.z, LINE.x)
	for anchor: Vector3 in [STATION_A, STATION_B]:
		var level := ground_height(Vector2(anchor.x, anchor.z))
		var h := anchor.y - level
		models.at(anchor, yaw)
		models.box(Vector3(0, -h, 0), Vector3(7.3, 3.5, 5.2), STONE)
		for side: float in [-1, 1]:
			for dir: float in [-1, 1]:
				models.beam(Vector3(side * 3, -h, dir * 1.8), Vector3(side * 1.67, -0.6, dir * 0.8), 0.46, STEEL)
			for i in 4:
				var a := i / 4.0
				var b := (i + 1) / 4.0
				var x := -1.0 if i % 2 else 1.0
				models.beam(Vector3(x * (3 - a * 1.33), -h * (1.0 - a), side * (1.8 - a)),
					Vector3(-x * (3 - b * 1.33), -h * (1.0 - b), side * (1.8 - b)), 0.20, STEEL)
		models.box(Vector3(0, 0.42, 0), Vector3(10.45, 1.4, 11.0), CREAM)
		models.box(Vector3(0, 1.19, 0), Vector3(11.10, 0.42, 11.65), CAR_RED)
		models.world()
	for lane: float in [-SEPARATION, SEPARATION]:
		for i in 48:
			models.beam(_cable(i / 48.0, lane), _cable((i + 1) / 48.0, lane), 0.079, ROPE)
	var gondolas := _group("Gondolas")
	var prototype := Node3D.new()
	var car := Batch.new()
	car.box(Vector3(0, -0.18, 0), Vector3(1.24, 0.32, 0.30), ROPE)
	car.beam(Vector3(0, 0, 0), Vector3(0.45, -1.38, 0), 0.15, STEEL)
	car.box(Vector3(0, -1.46, 0), Vector3(3.94, 0.28, 2.70), CAR_RED)
	car.box(Vector3(0, -2.4, 0), Vector3(3.55, 1.70, 2.37), GLASS)
	car.box(Vector3(0, -3.68, 0), Vector3(3.76, 1.12, 2.55), CAR_RED)
	car.box(Vector3(0, -4.28, 0), Vector3(3.41, 0.20, 2.32), STEEL)
	car.box(Vector3(0, -3.27, 0), Vector3(3.82, 0.18, 2.61), CREAM)
	for x in [-1.78, 0.0, 1.78]:
		for z in [-1.19, 1.19]:
			car.box(Vector3(x, -2.38, z), Vector3(0.12, 1.73, 0.12), CAR_RED)
	car.finish(prototype)
	for i in 8:
		var cabin: Node3D = prototype if i == 0 else prototype.duplicate()
		cabin.name = "Cabin%d" % i
		cabin.rotation.y = yaw
		gondolas.add_child(cabin)
		cabins.append(cabin)
	distance = 48.0
	advance(0.0)

func advance(delta: float) -> void:
	var turn := PI * SEPARATION
	var loop := 2.0 * (span + turn)
	distance = fposmod(distance + 4.8 * delta, loop)
	for i in cabins.size():
		var s := fposmod(distance + i * loop / cabins.size(), loop)
		var outbound := s < span + turn
		if not outbound:
			s -= span + turn
		var sign_dir := 1.0 if outbound else -1.0
		if s < span:
			cabins[i].position = _cable(s / span if outbound else 1.0 - s / span, SEPARATION * sign_dir)
		else:
			var angle := (s - span) / SEPARATION
			var centre := STATION_B if outbound else STATION_A
			cabins[i].position = centre + across.rotated(Vector3.UP, angle) * (SEPARATION * sign_dir)
