extends "res://scripts/scenery/landscape.gd"

const PLASTER := Color("#eed1a0")
const TILES := Color("#a7462b")
const STONE := Color("#aa906b")
const BRICK := Color("#b36140")
const IVORY := Color("#efdcb1")
const SHADOW := Color("#382c2a")
const IRON := Color("#363d38")
const SHUTTERS := [Color("#315646"), Color("#566050"), Color("#753528")]
const STUCCO := [Color("#daae77"), Color("#d18e60"), Color("#ead2a8"), Color("#cd9553"), Color("#d4b38c")]
var lots := PackedVector2Array()

func configure() -> void:
	preview_station = 644.0
	sun_angles = Vector3(-25, 55, 0)
	sunlight = Color("#ffdb9e")
	zenith = Color("#417bb2")
	horizon = Color("#f6dab4")
	cloud_cover = 0.21
	fog_density = 0.00152
	turf_low = Color("#756c36")
	turf_high = Color("#ad9952")
	gravel = Color("#b58e65")
	pit_wall = Color("#e4c79b")
	pit_trim = TILES

func ground_height(p: Vector2) -> float:
	var slope := smoothstep(24.0, 115.0, edge_distance(p))
	var hillslope := 21.0 + 7.4 * sin(p.y * 0.026 + p.x * 0.036) + 5.6 * sin(p.y * 0.058 - p.x * 0.023)
	return super.ground_height(p) + slope * hillslope

func dress_garage(parts: Batch) -> void:
	parts.at(Vector3(-0.75, 0, 0.40), PI / 2.0)
	parts.gable(14.0, 4.6, 3.98, 0.93, PLASTER, TILES, 0.44)
	parts.world()
	parts.box(Vector3(2.61, 2.31, 0.4), Vector3(2.20, 0.15, 14.4), IVORY)
	parts.box(Vector3(3.64, 3.08, 0.4), Vector3(0.10, 0.09, 14.4), IRON)
	for i in 33:
		parts.box(Vector3(3.64, 2.72, i * 0.45 - 6.8), Vector3(0.06, 0.75, 0.06), IRON)
	for i in 21:
		var z := (i - 10.0) * 0.68 + 0.4
		var canvas := Color("#276344") if i % 2 else IVORY
		parts.box(Vector3(2.65, 3.82, z), Vector3(2.33, 0.09, 0.68), canvas, Basis(Vector3.BACK, -0.17))
		parts.box(Vector3(3.79, 3.51, z), Vector3(0.06, 0.25, 0.68), canvas)

func populate() -> void:
	hills(492, 91, 1.24, Color("#394d5b"), Color("#596978"))
	hills(341, 43, 0.22, Color("#515738"), Color("#6d764a"))
	# The bell tower is offset to the driver's right, just clear of the gantry.
	_campanile(Vector2(-162, 29))
	_chapel(Vector2(-165, 44))
	_hamlet(Vector2(-180, 19), 1.57, 10)
	_hamlet(Vector2(53, 129), 3.05, 11)
	_hamlet(Vector2(-55, -131), -0.10, 8)
	_hamlet(Vector2(211, -18), -1.42, 7)
	_villa(Vector2(-113, 84), -2.84, 4, 3)
	_villa(Vector2(149, -52), -1.53, 5, 2)
	_villa(Vector2(155, -32), -1.37, 3, 3)
	_villa(Vector2(-84, -81), 0.29, 5, 2)
	models.finish(_group("Village"))
	_vineyard(Vector2(136, -8), Vector2(0.16, 1), 11, 66.0)
	_vineyard(Vector2(-102, 71), Vector2(1, 0.06), 8, 89.0, -1.0)
	_vineyard(Vector2(8, -74), Vector2(1, -0.10), 10, 103.0)
	_vineyard(Vector2(-140, -45), Vector2(0.02, 1), 6, 62.0, -1.0)
	_vineyard(Vector2(8, 87), Vector2(1, 0.025), 6, 92.0, -1.0)
	_lane(Vector2(-132, 13), Vector2(-128, 66), 8)
	_lane(Vector2(-65, 65), Vector2(-26, 65), 6)
	_lane(Vector2(134, -69), Vector2(135, -13), 8)
	_lane(Vector2(-26, -68), Vector2(59, -65), 11)
	_lane(Vector2(99, 72), Vector2(148, 52), 8)
	_lane(Vector2(91, -79), Vector2(186, -108), 12)
	_lane(Vector2(-90, -67), Vector2(-142, -20), 9)
	for i in 112:
		var angle := rng.randf() * TAU
		var p := Vector2(cos(angle) * rng.randf_range(150, 246), sin(angle) * rng.randf_range(123, 183))
		if edge_distance(p) > 38 and _free_lot(p):
			broadleaf(p, rng.randf_range(3.6, 7.5), Color("#515d38"), 0.36)

func _free_lot(p: Vector2) -> bool:
	for lot in lots:
		if lot.distance_squared_to(p) < 100.0:
			return false
	return true

# The piazza side of the bell tower has a clock. All four sides have open
# arches above it, with a freestanding bell inside.
func _campanile(p: Vector2) -> void:
	lots.append(p)
	models.at(land(p), 1.43)
	models.box(Vector3(0, 9.4, 0), Vector3(6.9, 23.8, 6.9), BRICK)
	for level in [0.7, 5.9, 11.3, 16.25, 21.34, 26.65]:
		models.box(Vector3(0, level, 0), Vector3(7.38, 0.38, 7.38), IVORY)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			models.box(Vector3(x * 3.26, 10.4, z * 3.26), Vector3(0.53, 21.5, 0.53), PLASTER)
			models.box(Vector3(x * 2.97, 24, z * 2.97), Vector3(1.0, 5.2, 1.0), BRICK)
			models.box(Vector3(x * 2.97, 24.61, z * 2.97), Vector3(1.15, 0.30, 1.15), IVORY)
	var frame := models.frame
	for i in 4:
		models.frame = frame.rotated_local(Vector3.UP, i * PI / 2)
		for h in [3.7, 8.9, 14.2]:
			models.box(Vector3(0, h, 3.46), Vector3(0.56, 1.64, 0.07), SHADOW)
			models.box(Vector3(0, h - 0.86, 3.51), Vector3(0.91, 0.16, 0.26), IVORY)
		var centre := Vector3(0, 18.79, 3.49)
		var axis := Basis(Vector3.RIGHT, PI * 0.5)
		models.column(centre, 2.13, 0.20, IRON, 1, 24, axis)
		models.column(centre + Vector3.BACK * 0.13, 1.94, 0.12, IVORY, 1, 24, axis)
		for j in 12:
			var a := j * PI / 6.0
			var at := centre + Vector3(cos(a) * 1.65, sin(a) * 1.65, 0.22)
			models.box(at, Vector3(0.29, 0.11, 0.08), IRON, Basis(Vector3.BACK, a))
		var hand := centre + Vector3.BACK * 0.26
		models.beam(hand, hand + Vector3(-0.88, 0.55, 0), 0.17, IRON)
		models.beam(hand, hand + Vector3(0.58, 1.27, 0), 0.12, IRON)
		for k in 12:
			var a := PI * k / 12
			var b := PI * (k + 1) / 12
			var v := Vector3(cos(a) * 2.55, 24.10 + sin(a) * 1.84, 3.26)
			var w := Vector3(cos(b) * 2.55, 24.10 + sin(b) * 1.84, 3.26)
			models.quad(v, Vector3(v.x, 26.55, v.z), Vector3(w.x, 26.55, w.z), w, BRICK)
			models.beam(v, w, 0.27, IVORY)
	models.frame = frame
	models.column(Vector3(0, 24.26, 0), 1.29, 2.22, Color("#705534"), 0.51, 12)
	models.column(Vector3(0, 25.89, 0), 0.15, 1.28, IRON)
	models.box(Vector3(0, 27.05, 0), Vector3(7.77, 0.52, 7.77), BRICK)
	models.column(Vector3(0, 30.65, 0), 5.60, 6.8, TILES, 0.02, 4, Basis(Vector3.UP, PI / 4.0))
	models.column(Vector3(0, 35, 0), 0.085, 2.7, IRON)
	models.beam(Vector3(-0.76, 35.69, 0), Vector3(0.76, 35.69, 0), 0.16, IRON)
	models.world()

func _chapel(p: Vector2) -> void:
	lots.append(p)
	models.at(land(p), 0.0)
	models.box(Vector3(0, 4.2, 0), Vector3(23, 16.0, 14), PLASTER)
	models.gable(23.0, 14.0, 12.2, 4.92, PLASTER, TILES, 0.60)
	models.box(Vector3(11.56, 3.3, 0), Vector3(0.28, 6.6, 4.92), IVORY)
	models.box(Vector3(11.71, 2.97, 0), Vector3(0.22, 5.9, 4.11), SHADOW)
	for z in [-6.45, -3.68, 3.68, 6.45]:
		models.box(Vector3(11.5, 6.0, z), Vector3(0.62, 12.0, 0.88), IVORY)
	models.box(Vector3(11.55, 12.17, 0), Vector3(0.71, 0.56, 14.43), IVORY)
	models.column(Vector3(11.59, 9.5, 0), 1.81, 0.33, BRICK, 1, 16, Basis(Vector3.BACK, -PI / 2))
	models.column(Vector3(11.8, 9.5, 0), 1.47, 0.11, SHADOW, 1, 16, Basis(Vector3.BACK, -PI / 2))
	for i in 4:
		var a := PI * i / 4
		var v := Vector3(0, cos(a), sin(a)) * 1.52
		models.beam(Vector3(11.92, 9.5, 0) - v, Vector3(11.92, 9.5, 0) + v, 0.12, IVORY)
	models.world()

func _hamlet(p: Vector2, yaw: float, count: int) -> void:
	var along := Vector2(cos(yaw), -sin(yaw))
	var rear := Vector2(-sin(yaw), -cos(yaw))
	for row in 2:
		for i in count:
			var offset := (i - (count - 1) / 2.0) * 14.5 + row * 4.5
			var place := p + along * offset + rear * (row * 15.0 + rng.randf_range(-2.0, 2.0))
			_villa(place, yaw + rng.randf_range(-0.25, 0.25), rng.randi_range(3, 5), rng.randi_range(2, 3) + row)

func _villa(p: Vector2, yaw: float, bays: int, floors: int) -> void:
	lots.append(p)
	models.at(land(p), yaw)
	var plaster: Color = STUCCO[rng.randi() % STUCCO.size()]
	var shutters: Color = SHUTTERS[rng.randi() % SHUTTERS.size()]
	var w := bays * 2.58 + 0.52
	var d := rng.randf_range(6.5, 9.2)
	var h := 3.06 * floors + rng.randf_range(0.13, 0.86)
	var rise := rng.randf_range(1.76, 2.94)
	models.box(Vector3(0, h * 0.5 - 2.45, 0), Vector3(w, h + 4.9, d), plaster)
	models.gable(w, d, h, rise, plaster, TILES.darkened(rng.randf_range(0.0, 0.22)))
	models.box(Vector3(0, h - 0.22, 0), Vector3(w + 0.25, 0.21, d + 0.21), IVORY)
	var chimney := Vector3(-w * 0.28, h + rise - 0.18, 0.9)
	models.box(chimney, Vector3(0.86, 2.61, 0.78), BRICK)
	models.box(chimney + Vector3.UP * 1.30, Vector3(1.1, 0.23, 1.02), TILES)
	for floor_i in floors:
		for i in bays:
			var x := (i - (bays - 1) * 0.5) * 2.58
			var mid := Vector3(x, 1.82 + floor_i * 3.06, d * 0.5 + 0.04)
			if floor_i == 0 and i == bays / 2:
				models.box(mid - Vector3.UP * 0.51, Vector3(1.62, 2.91, 0.16), SHADOW)
				models.box(mid + Vector3(0, 1.01, 0.44), Vector3(2.20, 0.12, 1.23), shutters, Basis(Vector3.RIGHT, 0.18))
				continue
			models.box(mid, Vector3(0.89, 1.60, 0.10), SHADOW)
			models.box(mid - Vector3.UP * 0.84, Vector3(1.31, 0.15, 0.24), IVORY)
			for side in [-1, 1]:
				models.box(mid + Vector3(0.71 * side, 0, 0), Vector3(0.41, 1.6, 0.13), shutters)
		for side in [-1, 1]:
			models.box(Vector3(side * w * 0.5, 1.92 + floor_i * 3.06, 0), Vector3(0.12, 1.47, 1.11), SHADOW)
	models.world()

func _lane(a: Vector2, b: Vector2, count: int) -> void:
	for i in count:
		var p := a.lerp(b, i / float(count - 1))
		var h := rng.randf_range(8.6, 13.6)
		var base := land(p)
		var tint := Color("#263c28").lightened(rng.randf_range(0.0, 0.07))
		trees.rod(base - Vector3.UP * 0.25, base + Vector3.UP * h * 0.61, h * 0.023, STONE, 0.64)
		trees.clump(base + Vector3.UP * h * 0.49, Vector3(0.13, 0.37, 0.125) * h, tint, float(i))
		trees.clump(base + Vector3.UP * h * 0.74, Vector3(0.085, 0.31, 0.085) * h, tint, float(i) + 1.2)

func _vineyard(p: Vector2, direction: Vector2, rows: int, length: float, side := 1.0) -> void:
	var along := direction.normalized()
	var normal := Vector2(along.y, -along.x) * side
	var segments := ceili(length / 2.9)
	var yaw := -along.angle()
	for row in rows:
		var start := p + normal * (row * 4.45)
		var tint := Color("#4b5a26").lightened(rng.randf_range(0.0, 0.09))
		var last := land(start)
		for k in range(segments + 1):
			var base := land(start + along * (length * k / segments))
			if k % 2 == 0 or k == segments:
				models.box(base + Vector3.UP * 0.95, Vector3(0.15, 2.51, 0.15), STONE)
			if k > 0:
				var mid := (last + base) * 0.50
				models.beam(last + Vector3.UP * 0.83, base + Vector3.UP * 0.83, 0.12, IRON)
				trees.clump(mid + Vector3.UP * 1.25, Vector3(2.31, 0.89, 0.74), tint.lightened(rng.randf_range(0, 0.04)), yaw)
			last = base
