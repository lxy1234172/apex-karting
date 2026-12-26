extends SceneTree
## Exercise scene changes using a temporary player profile. Tests are also
## runnable headlessly, where the dummy renderer cannot read MultiMesh poses.

const Race = preload("res://scripts/main.gd")
const Track = preload("res://scripts/track.gd")
const Kart = preload("res://scripts/kart_physics.gd")
const Landscape = preload("res://scripts/scenery/landscape.gd")
const FEATURES := {
	Track.Layout.WILLOW_BEND: ["Bay", "Landmarks", "Vegetation"],
	Track.Layout.PINE_RIDGE: ["Gondolas", "Timberline", "Vegetation"],
	Track.Layout.LONATO: ["Village", "Vegetation", "Landmarks"],
	Track.Layout.GENK: ["Rotor0", "MineWorks", "Vegetation"],
}
var failures := 0
var game := Race.new()

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _run() -> void:
	var profile := OS.get_temp_dir().path_join("apex-scenery-%d.cfg" % OS.get_process_id())
	game._display_path = profile
	game._records_path = profile + ".times"
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	var climates := {}
	for layout: Track.Layout in FEATURES:
		game.show_menu()
		game.select_setup(layout, Kart.Model.CLUB_70)
		game.set_conditions(0, 100, 0, 0)
		game._process(0.016)
		var land := game.venue.scenery
		for path: String in FEATURES[layout]:
			_check(land.has_node(path), "%s missing %s" % [land.name, path])
		_check(game.vehicle.p.distance_to(game.track.sample(land.preview_station, 0.75)) < 0.001, "The menu should park at this circuit's viewpoint")
		_check(game.camera.global_transform.is_finite(), "Finite menu camera transform")
		climates[land.zenith] = true
		_check_ground(land)
		_check_weather(land)
		game.start_session()
		_check(game.vehicle.p.distance_to(game.track.sample(-13.5)) < 0.001, "Preview must not move the starting grid")
		_check_movement(land)
		game.toggle_pause()
		game._process(0.016)
		var frozen: Variant = _sample_motion(land)
		game._process(0.94)
		_check(_sample_motion(land) == frozen, "%s must stop its animation when paused" % land.name)
		game.toggle_pause()
	_check(climates.size() == FEATURES.size(), "Every venue should have its own clear sky")
	game.show_menu()
	game._process(0.016)
	game.free()
	for file in [profile, profile + ".times"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	if not failures:
		print("Scenery, road clearance, weather, menu viewpoints and pause checks passed.")
	quit(1 if failures else 0)

func _check_ground(land: Landscape) -> void:
	var track := land.track
	var grid: MeshInstance3D = land.get_node("Terrain")
	var arrays := grid.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var step := vertices[1].x - vertices[0].x
	var stride := 1
	while vertices[stride].z == vertices[0].z:
		stride += 1
	var origin := Vector2(vertices[0].x, vertices[0].z)
	var worst := 0.0
	for i in track.points.size():
		var s: float = track.distances[i]
		for offset in [-track.barrier_width_at(s, -1), -track.half_width, 0.0, track.half_width, track.barrier_width_at(s, 1)]:
			var p := track.sample(s, offset)
			var expected := track.road_height(p) + Track.GRASS_DROP
			_check(absf(land.ground_height(p) - expected) < 0.0001, "Visual landscaping cannot alter the driveable area")
			# Interpolate on the same two triangles as the rendered grid.
			var cell := (p - origin) / step
			var sub := cell - cell.floor()
			var k := floori(cell.y) * stride + floori(cell.x)
			var h: float
			if sub.x + sub.y < 1.0:
				h = vertices[k].y * (1 - sub.x - sub.y) + vertices[k + 1].y * sub.x + vertices[k + stride].y * sub.y
			else:
				h = vertices[k + stride + 1].y * (sub.x + sub.y - 1) + vertices[k + 1].y * (1 - sub.y) + vertices[k + stride].y * (1 - sub.x)
			worst = maxf(worst, absf(h - expected))
	_check(worst < 0.015, "%s terrain-to-contact height error %.4f m" % [track.title, worst])

func _check_weather(land: Landscape) -> void:
	var venue := game.venue
	var sun := venue.sunlight.light_energy
	var clear := venue.sky_material.get_shader_parameter("zenith") as Color
	game.set_conditions(3, 80, 9, 3)
	_check(venue.rain.emitting and venue.sunlight.light_energy < sun, "Rain and overcast lighting")
	_check(land.terrain.get_shader_parameter("wetness") == 1.0, "Rain must reach the terrain shader")
	_check(land.wind == game.vehicle.wind_velocity and is_equal_approx(land.wind.length(), 9.0), "Wind should agree with kart physics")
	game.set_conditions(0, 100, 9, 3)
	_check(not venue.rain.emitting and venue.sky_material.get_shader_parameter("zenith") == clear, "Clear weather restores this circuit's palette")

func _sample_motion(land: Landscape) -> Variant:
	match land.track.layout:
		Track.Layout.PINE_RIDGE:
			return land.get_node("Gondolas/Cabin0").position
		Track.Layout.WILLOW_BEND:
			return land.get_node("Bay").material_override.get_shader_parameter("elapsed")
		Track.Layout.GENK:
			return land.get_node("Rotor0").basis
		_:
			return land.get_node("Village").transform

func _check_movement(land: Landscape) -> void:
	var previous: Variant = _sample_motion(land)
	game._process(0.25)
	var changed: bool = _sample_motion(land) != previous
	_check(changed == (land.track.layout != Track.Layout.LONATO), "The venue should move as designed")
