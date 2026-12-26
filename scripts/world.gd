extends Node3D

const Track = preload("res://scripts/track.gd")
const Geo = preload("res://scripts/geometry.gd")
const ASPHALT = preload("res://assets/asphalt.gdshader")
const Batch = preload("res://scripts/scenery/mesh_batch.gd")
const Landscape = preload("res://scripts/scenery/landscape.gd")
const SKY = preload("res://assets/circuit_sky.gdshader")
const VENUES := {
	Track.Layout.WILLOW_BEND: preload("res://scripts/scenery/willow_bend.gd"),
	Track.Layout.PINE_RIDGE: preload("res://scripts/scenery/pine_ridge.gd"),
	Track.Layout.LONATO: preload("res://scripts/scenery/lonato.gd"),
	Track.Layout.GENK: preload("res://scripts/scenery/genk.gd"),
}
const INK := Color("#252d2d")
const ACID := Color("#e2f865")
const WHITE := Color("#d8d9c2")
const RED := Color("#a73b32")

var track: Track
var asphalt := ShaderMaterial.new()
var environment: Environment
var sunlight: DirectionalLight3D
var sky_material := ShaderMaterial.new()
var rain := CPUParticles3D.new()
var scenery: Landscape

func build(layout: Track) -> void:
	track = layout
	scenery = VENUES[track.layout].new()
	add_child(scenery)
	scenery.build(track)
	_lighting()
	_build_rain()
	_road()
	_barriers()
	_paddock()
	if not track.flag.is_empty():
		_grandstand()

func _lighting() -> void:
	sky_material.shader = SKY
	sky_material.set_shader_parameter("offset", track.layout * 13.2)
	var sky := Sky.new()
	sky.sky_material = sky_material
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_color = Color("#b4c1c7")
	environment.ambient_light_sky_contribution = 0.58
	environment.ambient_light_energy = 0.72
	environment.fog_enabled = true
	environment.fog_density = 0.00165
	environment.fog_light_color = Color("#b9c3af")
	environment.fog_light_energy = 0.78
	environment.fog_sky_affect = 0.11
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	sunlight = DirectionalLight3D.new()
	sunlight.rotation_degrees = scenery.sun_angles
	sunlight.light_color = scenery.sunlight
	sunlight.light_energy = 0.84
	sunlight.shadow_enabled = true
	sunlight.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sunlight.directional_shadow_split_1 = 0.21
	sunlight.directional_shadow_max_distance = 84.0
	add_child(sunlight)

func _build_rain() -> void:
	var drop := BoxMesh.new()
	drop.size = Vector3(0.014, 0.24, 0.014)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.77, 0.84, 0.88, 0.40)
	drop.material = material
	rain.emitting = false
	rain.mesh = drop
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(14, 2, 14)
	rain.lifetime = 0.85
	rain.fixed_fps = 30
	rain.local_coords = false
	rain.particle_flag_align_y = true
	rain.gravity = Vector3.ZERO
	rain.spread = 0.0
	add_child(rain)

func set_weather(wetness: float, cloud: float, wind: Vector2) -> void:
	asphalt.set_shader_parameter("wetness", wetness)
	scenery.set_weather(wetness, cloud, wind)
	sky_material.set_shader_parameter("zenith", scenery.zenith.lerp(Color("#526171"), cloud))
	sky_material.set_shader_parameter("horizon", scenery.horizon.lerp(Color("#abb9bf"), cloud))
	sky_material.set_shader_parameter("coverage", lerpf(scenery.cloud_cover, 1.0, cloud))
	sky_material.set_shader_parameter("weather", cloud)
	sunlight.light_energy = lerpf(0.84, 0.50, cloud)
	sunlight.light_color = scenery.sunlight.lerp(Color("#d0e1ee"), cloud)
	environment.fog_light_color = scenery.horizon.lerp(Color("#9eadae"), cloud)
	environment.fog_density = lerpf(scenery.fog_density, 0.0046, cloud)
	var fall := Vector3(wind.x, -13.0, wind.y)
	rain.direction = fall.normalized()
	rain.initial_velocity_min = fall.length()
	rain.initial_velocity_max = fall.length()
	var drops := roundi(800 * wetness)
	if drops > 0 and rain.amount != drops:
		rain.amount = drops
	rain.visible = drops > 0
	rain.emitting = drops > 0

func _road() -> void:
	asphalt.shader = ASPHALT
	var pavement := _surface()
	var gravel := _surface()
	var verge := _surface()
	var white_lines := _surface()
	var red_curbs := _surface()
	var pale_curbs := _surface()
	for i in track.points.size():
		var j := (i + 1) % track.points.size()
		var start: float = track.distances[i]
		var end: float = track.length if j == 0 else track.distances[j]
		_strip(pavement, start, end, -track.half_width, track.half_width, 0.0)
		for side in [-1.0, 1.0]:
			var edge: float = track.half_width * side
			_runoff(gravel, start, end, side, 0.0, Track.GRAVEL_LIP)
			_runoff(gravel, start, end, side, Track.GRAVEL_LIP, Track.GRAVEL_WIDTH)
			_runoff(verge, start, end, side, Track.GRAVEL_WIDTH, Track.GRAVEL_WIDTH + Track.VERGE_WIDTH)
			_strip(white_lines, start, end, edge - side * 0.105, edge - side * 0.035, 0.005)
			if track.curb_side(i) == side:
				var cursor := start
				while cursor < end - 0.00001:
					var half_block := floori(cursor * 2.0 / Track.CURB_BLOCK + 0.000001)
					var stripe_end := minf(end, (half_block + 1) * Track.CURB_BLOCK * 0.5)
					var stripe := red_curbs if half_block % 4 < 2 else pale_curbs
					_curb_face(stripe, cursor, stripe_end, side, 0.0, 0.54)
					_curb_face(stripe, cursor, stripe_end, side, 0.54, Track.CURB_WIDTH)
					cursor = stripe_end
	for row in 2:
		for col in 16:
			if (row + col) % 2 == 0:
				var left := -track.half_width + col * track.half_width / 8.0
				_strip(white_lines, row * 0.38 - 0.38, row * 0.38, left, left + track.half_width / 8.0, 0.009)
	for i in 10:
		var s := -4.0 - i * 4.0
		var x := -2.3 if i % 2 == 0 else 0.7
		_strip(white_lines, s, s + 0.09, x, x + 1.6, 0.008)
		_strip(white_lines, s, s + 0.54, x, x + 0.08, 0.008)
		_strip(white_lines, s, s + 0.54, x + 1.52, x + 1.6, 0.008)
	for s in [track.distances[track.gates[3]], track.distances[track.gates[6]]]:
		for side in [-1.0, 1.0]:
			_strip(white_lines, s, s + 0.18, side * (track.half_width - 0.45), side * (track.half_width - 0.09), 0.008)
	_finish(verge, scenery.terrain, false)
	_finish(gravel, Geo.material(scenery.gravel), false)
	_finish(pavement, asphalt, false)
	_finish(red_curbs, Geo.material(RED), false)
	var pale := Color("#efc346") if track.layout == Track.Layout.GENK else WHITE
	_finish(pale_curbs, Geo.material(pale), false)
	_finish(white_lines, Geo.material(Color("#e3dfc7")), false)

func _surface() -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return surface

func _finish(surface: SurfaceTool, material: Material, shadows := true) -> void:
	surface.generate_normals()
	var result := Geo.mesh(self, surface.commit(), material)
	if not shadows:
		result.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _curb_face(surface: SurfaceTool, start: float, end: float, side: float, inner: float, outer: float) -> void:
	var a := inner if side > 0 else outer
	var b := outer if side > 0 else inner
	var left := side * (track.half_width + a)
	var right := side * (track.half_width + b)
	Geo.quad(surface, _road_point(start, left, track.curb_lift(start, a)),
		_road_point(start, right, track.curb_lift(start, b)), _road_point(end, right, track.curb_lift(end, b)),
		_road_point(end, left, track.curb_lift(end, a)))

func _road_point(s: float, offset: float, lift: float) -> Vector3:
	var p := track.sample(s, offset)
	return Geo.point(p, track.road_height(p) + lift)

func _runoff(surface: SurfaceTool, start: float, end: float, side: float, inner: float, outer: float) -> void:
	var a := inner if side > 0 else outer
	var b := outer if side > 0 else inner
	var left := side * (track.half_width + a)
	var right := side * (track.half_width + b)
	var low := track.runoff_drop(a)
	var high := track.runoff_drop(b)
	Geo.quad(surface, _road_point(start, left, low), _road_point(start, right, high),
		_road_point(end, right, high), _road_point(end, left, low))

func _strip(surface: SurfaceTool, start: float, end: float, a: float, b: float, lift: float) -> void:
	var left := minf(a, b)
	var right := maxf(a, b)
	Geo.quad(surface, _road_point(start, left, lift), _road_point(start, right, lift),
		_road_point(end, right, lift), _road_point(end, left, lift), Vector2(0.0, start), Vector2(1.0, end))

func _box_mesh(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh

func _batch(shape: Mesh, transforms: Array[Transform3D], palette: Array[Color], shadows := true, reflective := false) -> void:
	var material := Geo.material(Color.WHITE)
	material.vertex_color_use_as_albedo = true
	if reflective:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	Batch.instances(self, "", shape, transforms, palette, material, shadows, shadows)

func _barriers() -> void:
	var rail: Array[Transform3D] = []
	var top_rail: Array[Transform3D] = []
	var colors: Array[Color] = []
	var posts: Array[Transform3D] = []
	var post_colors: Array[Color] = []
	var tire_stacks: Array[Transform3D] = []
	var tire_colors: Array[Color] = []
	var tire := TorusMesh.new()
	tire.inner_radius = 0.18
	tire.outer_radius = 0.31
	tire.rings = 16
	tire.ring_segments = 8
	var run_count := track.barrier_run_count()
	for side in [-1.0, 1.0]:
		for i in run_count:
			var s := float(i) * track.length / run_count
			var next := float(i + 1) * track.length / run_count
			var index := track.index_at(s)
			var a := _road_point(s, side * track.barrier_width_at(s, side), 0.37)
			var b := _road_point(next, side * track.barrier_width_at(next, side), 0.37)
			var direction := b - a
			var rotation := Basis(Vector3.UP, atan2(-direction.z, direction.x))
			rail.append(Transform3D(rotation.scaled_local(Vector3(direction.length() + 0.06, 1.0, 1.0)), (a + b) * 0.5))
			top_rail.append(Transform3D(rail.back().basis, rail.back().origin + Vector3.UP * 0.28))
			colors.append(Color("#79847a") if i % 8 < 6 else Color("#a3a593"))
			posts.append(Transform3D(Basis.IDENTITY, a - Vector3.UP * 0.08))
			post_colors.append(Color("#545a51"))
			if i % 4 == 0 and absf(track.bends[index]) > 0.021 and track.curb_side(index) != side:
				for across in 4:
					var line_s := s + across * 0.54
					var base := _road_point(line_s, side * (track.barrier_width_at(line_s, side) - 0.20), 0.03)
					for level in 3:
						tire_stacks.append(Transform3D(Basis.IDENTITY, base + Vector3.UP * (0.13 + 0.133 * level)))
						tire_colors.append(Color("#303332") if i % 12 < 8 else WHITE.darkened(0.23))
	_batch(_box_mesh(Vector3(1.0, 0.18, 0.085)), rail, colors, false)
	_batch(_box_mesh(Vector3(1.0, 0.10, 0.070)), top_rail, colors, false)
	_batch(_box_mesh(Vector3(0.09, 1.02, 0.11)), posts, post_colors, false)
	_batch(tire, tire_stacks, tire_colors)
	for gate in [3, 6]:
		_sign(track.distances[track.gates[gate]], -track.half_width - 1.7, "S%d" % (gate / 3 + 1), ACID)
	if track.flag.is_empty():
		for remaining in [80, 65, 55, 45]:
			_sign(track.braking_zones[0] - remaining, track.half_width + 1.8, str(remaining), WHITE, true)
	else:
		_corner_markers()
	for fraction in [0.15, 0.35, 0.52, 0.70]:
		var caption := "APEX  /  CIRCUIT" if track.flag.is_empty() else track.english_name
		_sign(track.length * fraction, -track.half_width - 2.9, caption, ACID)

func _corner_markers() -> void:
	var boxes: Array[Transform3D] = []
	var colors: Array[Color] = []
	for turn in track.braking_zones:
		var direction := signf(track.bends[track.index_at(turn + 6.0)])
		for remaining in [50, 25]:
			var approach: float = turn - remaining
			var edge := track.barrier_width_at(approach, -direction)
			_sign(approach, -direction * (edge + 0.12), str(remaining), WHITE, true)
		for i in 3:
			var s: float = turn + 5.0 + 4.0 * i
			var forward := track.tangents[track.index_at(s)]
			var point := _road_point(s, -direction * (track.barrier_width_at(s, -direction) + 0.25), 1.05)
			var yaw := atan2(-forward.x, -forward.y) + direction * 0.68
			var board := Transform3D(Basis(Vector3.UP, yaw), point)
			boxes.append(board.scaled_local(Vector3(1.14, 0.75, 0.065)))
			colors.append(INK)
			boxes.append(board.translated_local(Vector3(0, -0.46, 0)).scaled_local(Vector3(0.075, 1.10, 0.075)))
			colors.append(INK)
			for side in [-1.0, 1.0]:
				var stroke := board.translated_local(Vector3(0, side * 0.13, 0.049))
				stroke = stroke.rotated_local(Vector3.BACK, -direction * side * 0.55)
				boxes.append(stroke.scaled_local(Vector3(0.60, 0.14, 0.036)))
				colors.append(ACID)
	_batch(_box_mesh(Vector3.ONE), boxes, colors, false, true)

func _orient(s: float, lateral: float, lift: float) -> Node3D:
	var point := Node3D.new()
	add_child(point)
	var forward: Vector2 = track.tangents[track.index_at(s)]
	point.position = _road_point(s, lateral, lift)
	point.rotation.y = atan2(-forward.x, -forward.y)
	return point

func _sign(s: float, x: float, content: String, accent: Color, distance_board := false) -> void:
	var sign_root := _orient(s, x, 0.0)
	var width := 0.88 if distance_board else 2.55
	Geo.box(sign_root, Vector3(0.07, 1.32, 0.09), Geo.material(INK), Vector3(0, 0.57, -0.082))
	var light_board := distance_board and not track.flag.is_empty()
	Geo.box(sign_root, Vector3(width, 0.57, 0.075), Geo.material(WHITE if light_board else INK), Vector3(0, 1.12, 0))
	Geo.label(sign_root, content, Vector3(0, 1.13, 0.041), 0.35 if light_board else 0.26, INK if light_board else accent)

func _paddock() -> void:
	var dark := Geo.material(INK)
	var steel := Geo.material(Color("#71827d"), 0.58, 0.24)
	var lime := Geo.material(ACID)
	var ivory := Geo.material(WHITE)
	var gantry := _orient(0.0, 0.0, 0.0)
	var support := maxf(5.25, track.half_width + 0.95)
	var span := 2.0 * support + 0.28
	for side in [-1.0, 1.0]:
		Geo.box(gantry, Vector3(0.28, 4.66, 0.38), dark, Vector3(side * support, 2.30, 0))
		Geo.box(gantry, Vector3(0.48, 0.49, 0.61), steel, Vector3(side * support, 0.26, 0))
	Geo.box(gantry, Vector3(span, 0.84, 0.36), dark, Vector3(0, 4.39, 0))
	Geo.box(gantry, Vector3(span, 0.086, 0.39), lime, Vector3(0, 4.80, 0))
	Geo.label(gantry, "APEX    /    " + track.english_name, Vector3(0, 4.40, 0.188), 0.36, ACID)
	var red_light := Geo.material(Color("#c44a35"))
	for i in 5:
		Geo.sphere(gantry, Vector3(0.17, 0.17, 0.044), red_light, Vector3(-0.54 + 0.27 * i, 3.88, 0.19))
	var building := _orient(18.5, -16.9, -0.08)
	var concrete := Geo.material(scenery.pit_wall)
	var trim := Geo.material(scenery.pit_trim)
	var windows := Geo.material(Color("#344847"), 0.23, 0.32)
	Geo.box(building, Vector3(6.9, 2.37, 27.0), concrete, Vector3(0, 1.0, 0))
	Geo.box(building, Vector3(7.2, 0.23, 27.5), trim, Vector3(0, 2.07, 0))
	Geo.box(building, Vector3(4.6, 1.86, 14.0), trim, Vector3(-0.75, 3.06, 0.4))
	Geo.box(building, Vector3(0.1, 1.18, 13.4), windows, Vector3(1.58, 3.15, 0.4))
	for i in 8:
		var z := -11.3 + 3.18 * i
		Geo.box(building, Vector3(0.10, 1.59, 2.55), steel, Vector3(3.46, 0.96, z))
		Geo.box(building, Vector3(0.12, 0.14, 2.4), windows, Vector3(3.52, 1.48, z))
	Geo.box(building, Vector3(0.1, 0.32, 26.6), lime, Vector3(3.57, 2.15, 0))
	var details := Batch.new()
	scenery.dress_garage(details)
	details.finish(building)
	var tower := _orient(-14, 11.9, 0.0)
	Geo.box(tower, Vector3(2.8, 2.8, 3.8), dark, Vector3(1.4, 1.34, 0))
	Geo.box(tower, Vector3(2.5, 0.65, 0.075), lime, Vector3(1.4, 2.15, 1.905))
	Geo.label(tower, track.english_name, Vector3(1.4, 2.17, 1.947), 0.25, INK)
	for i in 4:
		var flag := _orient(-27.0 + i * 8.1, 12.2, 0.0)
		Geo.tube(flag, Vector3.ZERO, Vector3(0, 5.0, 0), 0.027, ivory, 8)
		var banner := Geo.box(flag, Vector3(0.70, 1.88, 0.033), lime if i % 2 == 0 else dark, Vector3(0.35, 3.94, 0))
		banner.rotation.y = -0.19
		Geo.label(flag, "A", Vector3(0.36, 4.45, 0.091), 0.46, INK if i % 2 == 0 else ACID)
	if not track.flag.is_empty():
		for stripe in 3:
			var paint := Geo.material(track.flag[stripe])
			Geo.box(building, Vector3(0.14, 0.35, 8.85), paint, Vector3(3.59, 2.15, (1 - stripe) * 8.85))
			for side in [-1.0, 1.0]:
				Geo.box(gantry, Vector3(0.41, 0.69, 0.03), paint, Vector3(side * (support - 0.94) + 0.41 * (stripe - 1), 4.40, 0.197))

# Covered grandstand on the pit straight. Local +X faces the racing surface.
func _grandstand() -> void:
	var stand := _orient(-25.0, -16.7, -0.12)
	var stand_parts := Batch.new()
	var steel := Color("#485453")
	var ivory := Color("#c3c7bb")
	var italian := track.layout == Track.Layout.LONATO
	var seat := Color("#aa4533") if italian else Color("#34617c")
	stand_parts.box(Vector3(0, 0.17, 0), Vector3(7.1, 0.59, 32.0), INK)
	for row in 7:
		var x := 2.8 - row * 0.82
		var y := 0.55 + row * 0.40
		stand_parts.box(Vector3(x, y * 0.5, 0), Vector3(0.90, y, 31.7), ivory)
		for block in 4:
			var z := -12.0 + block * 8.0
			var cover := seat if (row + block) % 4 != 0 else INK
			stand_parts.box(Vector3(x, y + 0.10, z), Vector3(0.47, 0.18, 7.25), cover)
			stand_parts.box(Vector3(x - 0.23, y + 0.29, z), Vector3(0.08, 0.49, 7.25), cover)
	for col in 5:
		var z := -16.0 + col * 8.0
		stand_parts.box(Vector3(-3.5, 3.0, z), Vector3(0.23, 6.35, 0.23), steel)
		stand_parts.beam(Vector3(-3.5, 4.0, z), Vector3(2.9, 5.75, z), 0.15, steel)
		stand_parts.beam(Vector3(-3.5, 6.12, z), Vector3(4.1, 5.72, z), 0.18, steel)
	if italian:
		# Four ivory fabric peaks over the terracotta seating blocks.
		for panel in 4:
			var z := -16.0 + panel * 8.0
			var peak := Vector3(-0.62, 8.12, z + 4.0)
			var rim := PackedVector3Array([Vector3(4.1, 5.8, z), Vector3(-4.1, 6.22, z),
				Vector3(-4.1, 6.22, z + 8.0), Vector3(4.1, 5.8, z + 8.0)])
			for j in 4:
				stand_parts.tri(rim[j], rim[(j + 1) % 4], peak, Color("#e5d9bd"))
				stand_parts.beam(rim[j], peak, 0.075, ivory)
			stand_parts.box(peak, Vector3(0.18, 0.56, 0.18), steel)
	else:
		stand_parts.box(Vector3(0, 6, 0), Vector3(8.3, 0.17, 33), Color("#384852"), Basis(Vector3.BACK, -0.055))
		for i in 16:
			var z := -16.0 + 2.0 * i
			var rise := 0.42 if i % 2 == 0 else -0.42
			stand_parts.beam(Vector3(-3.53, 4.89 + rise, z), Vector3(-3.53, 4.89 - rise, z + 2), 0.15, steel)
	for stripe in 3:
		stand_parts.box(Vector3(4.1, 5.66, (1 - stripe) * 10.8), Vector3(0.15, 0.41, 10.8), track.flag[stripe])
	stand_parts.finish(stand)
	var signboard := _orient(-25.0, -10.9, 0.0)
	Geo.box(signboard, Vector3(0.15, 1.55, 32), Geo.material(INK), Vector3(0, 0.79, 0))
	var nameplate := "LONATO    /    ITALIA" if italian else "GENK    /    BELGIUM"
	for pos_z in [-10.0, 0.0, 10.0]:
		var title := Geo.label(signboard, nameplate, Vector3(0.09, 1.12, pos_z), 0.51, WHITE)
		title.rotation.y = PI * 0.5
