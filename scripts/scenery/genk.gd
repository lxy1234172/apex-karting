extends "res://scripts/scenery/landscape.gd"

const STEEL := Color("#29363d")
const GIRDER := Color("#73402e")
const BRICK := Color("#964935")
const SILL := Color("#c49f7c")
const CONCRETE := Color("#7a8582")
const GLASS := Color("#314a53")
const IVORY := Color("#e3e4d8")
const SAFETY := Color("#b94328")
const HEATHER := [Color("#875075"), Color("#653d5d"), Color("#694b6b"), Color("#655e38")]
var rotors: Array[Node3D] = []
var rotor_speed := 0.0

func configure() -> void:
	preview_station = 1024.0
	sun_angles = Vector3(-36, -57, 0)
	sunlight = Color("#e5eeff")
	zenith = Color("#385c7f")
	horizon = Color("#bdccd1")
	fog_density = 0.00168
	cloud_cover = 0.61
	turf_low = Color("#394f37")
	turf_high = Color("#7c8e4b")
	gravel = Color("#8e8572")
	pit_wall = Color("#9c5b45")
	pit_trim = GLASS

# Low heathland with spoil heaps beyond the old mine buildings.
func ground_height(p: Vector2) -> float:
	var heap := maxf(0, 1.0 - p.distance_to(Vector2(-198, -201)) / 78.0)
	heap = maxf(heap, 0.78 - p.distance_to(Vector2(216, 198)) / 94.0)
	var fringe := smoothstep(26.0, 102.0, edge_distance(p))
	var bank := 3.2 + 2.6 * sin(p.x * 0.047 + p.y * 0.02) + 1.8 * cos(p.y * 0.053)
	return super.ground_height(p) + fringe * (bank + minf(0.74, heap) * 38.0)

func dress_garage(parts: Batch) -> void:
	parts.box(Vector3(0, 4.18, 0.4), Vector3(6.4, 0.36, 15.5), STEEL)
	for z in [-12.4, 12.4]:
		parts.column(Vector3(0, 4.79, z), 0.12, 5.37, STEEL)
		parts.box(Vector3(0, 7.4, z), Vector3(0.38, 1.47, 2.84), STEEL)
		for i in 4:
			for j in 2:
				parts.box(Vector3(0.24, 7.10 + j * 0.63, z - 0.99 + 0.66 * i), Vector3(0.18, 0.51, 0.52), IVORY)
	for i in 9:
		var z := i * 3.18 - 12.89
		parts.box(Vector3(3.61, 1.43, z), Vector3(0.18, 3.03, 0.20), STEEL)
		if i < 8:
			parts.beam(Vector3(3.61, 2.38, z), Vector3(3.61, 2.97, z + 1.59), 0.12, STEEL)
			parts.beam(Vector3(3.61, 2.97, z + 1.59), Vector3(3.61, 2.38, z + 3.18), 0.12, STEEL)
	parts.box(Vector3(3.61, 3.02, -0.17), Vector3(0.20, 0.18, 25.67), STEEL)

func populate() -> void:
	hills(430, 29, 0.55, Color("#2b4247"), Color("#405a5e"))
	hills(344, 15, 1.74, Color("#1e342e"), Color("#304837"))
	_colliery(Vector2(190, -83), -1.43, 1.08)
	_colliery(Vector2(-102, -138), 0.35, 0.89)
	_works(Vector2(-207, 17), 1.67, 7)
	_stack(Vector2(-227, 39), 42.0)
	_works(Vector2(43, 139), 3.02, 9)
	_stack(Vector2(7, 150), 33.0)
	models.finish(_group("MineWorks"))
	for data: Vector3 in [Vector3(235, 59, -141), Vector3(285, 48, -42), Vector3(256, 61, 77),
			Vector3(130, 52, 198), Vector3(-67, 62, 198), Vector3(-193, 50, 127),
			Vector3(-272, 65, 14), Vector3(-222, 48, -91), Vector3(22, 58, -208)]:
		_windmill(Vector2(data.x, data.z), data.y)
	_plant()

func _colliery(p: Vector2, yaw: float, size: float) -> void:
	var across := Vector2(cos(yaw), -sin(yaw))
	var back := Vector2(-across.y, across.x)
	_works(p + across * 39 - back * 13, yaw, 6)
	_works(p - across * 31 - back * 11, yaw, 5)
	_stack(p + across * 19 - back * 28, 49 * size)
	_stack(p + across * 27 - back * 28, 40 * size)
	models.at(land(p), yaw)
	models.frame.basis = models.frame.basis.scaled_local(Vector3.ONE * size)
	models.box(Vector3(0, 2.7, 0), Vector3(15.5, 10.4, 14), BRICK)
	models.box(Vector3(0, 8.0, 0), Vector3(16.5, 0.59, 14.65), CONCRETE)
	models.box(Vector3(0, 3.9, 7.04), Vector3(7.16, 7.9, 0.16), STEEL)
	# Four open steel lattice faces, raking rear legs and two spoked sheaves.
	for side: float in [-1, 1]:
		for face: float in [-1, 1]:
			models.beam(Vector3(side * 5.2, 7.8, face * 3.6), Vector3(side * 5.2, 37, face * 3.6), 0.79, STEEL)
		var leg := Vector3(side * 10.8, 0.12, -22)
		models.box(leg, Vector3(3.45, 3.5, 3.62), CONCRETE)
		models.beam(leg, Vector3(side * 5.23, 36.1, -3.6), 1.04, STEEL)
		for k in 4:
			var y := 8.0 + 6.94 * k
			var zz := 3.6 * side
			models.beam(Vector3(-5.2, y, zz), Vector3(5.2, y, zz), 0.55, GIRDER)
			for dir: float in [-1, 1]:
				models.beam(Vector3(-5.2 * dir, y, zz), Vector3(5.2 * dir, y + 6.94, zz), 0.28, STEEL)
				models.beam(Vector3(5.2 * side, y, 3.6 * dir), Vector3(5.2 * side, y + 6.94, -3.6 * dir), 0.28, STEEL)
		_sheave(Vector3(side * 5.2, 37.4, 0))
		models.beam(Vector3(side * 5.2, 41.65, 0), Vector3(32 + side * 4, 10, -14), 0.11, STEEL)
		models.beam(Vector3(side * 5.2, 36.3, 3.5), Vector3(side * 5.2, 37.4, 0), 0.91, STEEL)
	models.box(Vector3(0, 32.16, 0), Vector3(19.3, 0.75, 9.3), GIRDER)
	models.box(Vector3(0, 29.73, 0), Vector3(12.7, 3.81, 8.1), STEEL)
	models.box(Vector3(0, 30.3, 4.09), Vector3(11.73, 1.1, 0.19), SILL)
	models.world()

func _sheave(centre: Vector3) -> void:
	for i in 24:
		var a := i * PI / 12.0
		var b := (i + 1) * PI / 12.0
		var va := centre + Vector3(cos(a), sin(a), 0) * 4.4
		var vb := centre + Vector3(cos(b), sin(b), 0) * 4.4
		models.beam(va, vb, 0.46, STEEL, 0.95)
		if i % 2 == 0:
			models.beam(centre, va, 0.21, GIRDER)
	models.rod(centre - Vector3.BACK * 1.6, centre + Vector3.BACK * 1.6, 0.77, STEEL, 1, 12)

func _works(p: Vector2, yaw: float, bays: int) -> void:
	models.at(land(p), yaw)
	var width := 7.8 * bays
	models.box(Vector3(0, 3, 0), Vector3(width, 11.4, 15.3), BRICK)
	models.box(Vector3(0, 8.64, 0), Vector3(width + 0.3, 0.44, 15.7), SILL)
	models.box(Vector3(0, 1.12, 0), Vector3(width + 0.45, 0.5, 15.69), CONCRETE)
	for i in bays:
		var x := i * 7.8 - width * 0.5
		# Sawtooth northlights, steel mullions and recessed brick pilasters.
		for side: float in [-1.0, 1.0]:
			var z := side * 7.64
			models.tri(Vector3(x, 8.7, z), Vector3(x + 7.8, 8.7, z), Vector3(x + 1.6, 12.7, z), BRICK)
			models.box(Vector3(x + 0.3, 4.3, z), Vector3(0.66, 8.61, 0.71), BRICK.darkened(0.13))
			models.box(Vector3(x + 4, 4.98, z), Vector3(5.35, 4.9, 0.29), SILL)
			models.box(Vector3(x + 4, 4.98, z + side * 0.16), Vector3(4.84, 4.49, 0.25), GLASS)
			for post in 3:
				models.box(Vector3(x + 2.72 + 1.26 * post, 4.98, z + side * 0.31), Vector3(0.15, 4.69, 0.15), STEEL)
			models.box(Vector3(x + 4, 5.72, z + side * 0.31), Vector3(5.05, 0.17, 0.15), STEEL)
		models.quad(Vector3(x, 8.7, 7.7), Vector3(x + 1.6, 12.7, 7.7),
			Vector3(x + 1.6, 12.7, -7.7), Vector3(x, 8.7, -7.7), GLASS)
		models.quad(Vector3(x + 1.6, 12.7, 7.7), Vector3(x + 7.8, 8.7, 7.7),
			Vector3(x + 7.8, 8.7, -7.7), Vector3(x + 1.6, 12.7, -7.7), STEEL)
		models.box(Vector3(x + 1.6, 12.74, 0), Vector3(0.48, 0.29, 15.75), CONCRETE)
	models.world()

func _stack(p: Vector2, height: float) -> void:
	models.at(land(p))
	models.column(Vector3(0, height * 0.5 - 1, 0), 2.76, height + 2, BRICK, 0.61, 16)
	for i in 3:
		var y := height - 1.2 - i * 4.4
		models.column(Vector3(0, y, 0), 1.83 + 0.13 * i, 2.05, IVORY, 0.98, 16)
	models.column(Vector3(0, height + 0.36, 0), 1.96, 0.74, STEEL, 1.0, 16)
	models.world()

func _windmill(p: Vector2, height: float) -> void:
	# Blades rotate around the nacelle axis. Their varying chord and twist
	# keep the advancing and receding blades legible from the side.
	var base := land(p)
	var to_track := track.bounds.get_center() - p
	var yaw := atan2(to_track.x, to_track.y) + rng.randf_range(-0.41, 0.41)
	models.at(base, yaw)
	models.column(Vector3(0, height * 0.5 - 1.0, 0), 2.16, height + 2.0, IVORY, 0.48, 14)
	models.column(Vector3(0, 2.0, 0), 2.23, 4.8, CONCRETE, 0.98, 14)
	models.box(Vector3(0, height, -1), Vector3(3.42, 3.24, 7.4), IVORY)
	models.box(Vector3(0, height + 0.3, -4.4), Vector3(3.47, 1.17, 0.78), SAFETY)
	var hub := _group("Rotor%d" % rotors.size())
	hub.transform = models.frame.translated_local(Vector3(0, height, 3.74))
	models.world()
	var blades := Batch.new()
	for i in 3:
		blades.frame = Transform3D(Basis(Vector3.BACK, i * TAU / 3.0), Vector3.ZERO)
		var span := height * 0.54
		var outline := [Vector3(0, 0, 0.58), Vector3(-0.38, 0.16, 1.32), Vector3(-0.07, 0.42, 1.04),
			Vector3(0.65, 0.82, 0.57), Vector3(1.16, 1.0, 0.13)]
		var edge := PackedVector3Array()
		for k in outline.size():
			var pt: Vector3 = outline[k]
			var center := Vector3(pt.x, pt.y * span, pt.y * 0.71)
			var chord := Vector3(pt.z, 0, pt.z * (0.48 - pt.y * 0.36))
			var section := PackedVector3Array([center - chord, center + Vector3.BACK * 0.24,
				center + chord, center - Vector3.BACK * 0.24])
			if k > 0:
				var color := SAFETY if k == outline.size() - 1 else IVORY
				for j in 4:
					var next := (j + 1) % 4
					blades.quad(edge[j], edge[next], section[next], section[j], color)
			edge = section
	blades.world()
	blades.column(Vector3.ZERO, 1.79, 3.41, IVORY, 0.36, 12, Basis(Vector3.RIGHT, PI / 2.0))
	blades.finish(hub, false)
	hub.rotate_object_local(Vector3.BACK, rng.randf() * TAU)
	rotors.append(hub)

func advance(delta: float) -> void:
	var target := 1.47 * smoothstep(2.0, 12.0, wind.length())
	rotor_speed = move_toward(rotor_speed, target, delta * 0.26)
	if rotor_speed <= 0.0:
		return
	for hub in rotors:
		hub.rotate_object_local(Vector3.BACK, rotor_speed * delta)

func _plant() -> void:
	var area := track.bounds.grow(124)
	for patch in 92:
		var centre := Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y))
		for i in rng.randi_range(4, 10):
			var p := centre + Vector2(rng.randfn(0, 8.0), rng.randfn(0, 9.0))
			if not clear_of_track(p, 14.0) or _industrial_lot(p):
				continue
			var h := rng.randf_range(6.3, 13.2)
			if edge_distance(p) > 41:
				# Only the distant canopy is visible beyond the heath.
				trees.clump(land(p) + Vector3.UP * h * 0.41, Vector3(0.56, 0.57, 0.52) * h, Color("#30463b").lightened(rng.randf_range(0, 0.08)), p.x)
			else:
				_birch(p, h)
	for p: Vector2 in [Vector2(121, -106), Vector2(139, -88), Vector2(165, -43), Vector2(192, 36),
			Vector2(142, 115), Vector2(86, 117), Vector2(7, 116), Vector2(-101, 109),
			Vector2(-149, 73), Vector2(-183, -5), Vector2(-156, -83), Vector2(-50, -110)]:
		for i in 42:
			var q := p + Vector2(rng.randfn(0, 8.1), rng.randfn(0, 4.1))
			if not clear_of_track(q, 13.5):
				continue
			var h := rng.randf_range(0.50, 1.05)
			var base := land(q)
			trees.clump(base + Vector3.UP * h * 0.24, Vector3(1.61, 0.62, 1.3) * h, Color("#4c5536"), q.x)
			for tuft in 3:
				var dir := Vector3(cos(tuft * 2.1 + q.x), 0, sin(tuft * 2.1 + q.x))
				var tip := base + dir * 0.71 * h + Vector3.UP * h * (0.49 + 0.12 * tuft)
				trees.clump(tip, Vector3(0.81, 0.35, 0.78) * h, HEATHER[rng.randi() % 4], q.x)

func _industrial_lot(p: Vector2) -> bool:
	return (p.x > 160.0 and p.y < -39.0) or (p.x < -49 and p.y < -102) or (p.x < -181 and absf(p.y - 17) < 42) or (p.y > 117 and absf(p.x - 43) < 47)

func _birch(p: Vector2, h: float) -> void:
	var b := land(p) - Vector3.UP * 0.15
	var tint := Color("#56703a").lerp(Color("#898542"), rng.randf())
	var top := b + Vector3(rng.randf_range(-1, 1), h * 0.76, rng.randf_range(-1, 1))
	trees.rod(b, top, h * 0.023, IVORY, 0.41)
	for i in 4:
		var mid := b.lerp(top, 0.11 + i * 0.19)
		trees.rod(mid, mid + Vector3.UP * 0.16, h * (0.023 - i * 0.0028), STEEL)
		var a := i * 2.4 + p.x
		var end := top + Vector3(cos(a) * 0.16, i * 0.089 - 0.19, sin(a) * 0.16) * h
		trees.rod(b.lerp(top, 0.41 + i * 0.14), end, 0.09, CONCRETE, 0.32)
		trees.clump(end, Vector3(0.21, 0.29, 0.23) * h, tint.lightened(i * 0.018), a)
