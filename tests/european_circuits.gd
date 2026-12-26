extends SceneTree

const Race = preload("res://scripts/main.gd")
const Track = preload("res://scripts/track.gd")
const Kart = preload("res://scripts/kart_physics.gd")
const Setup = preload("res://scripts/kart_setup.gd")
const Driver = preload("res://tests/club_70.gd")
const DT := 1.0 / 120.0
const LENGTHS := {Track.Layout.LONATO: 1200.0, Track.Layout.GENK: 1360.0}

var game := Race.new()
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _run() -> void:
	var path := OS.get_temp_dir().path_join("apex-tracks-%d.cfg" % OS.get_process_id())
	game._display_path = path
	game._records_path = path + ".times"
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	for layout: Track.Layout in LENGTHS:
		_verify_geometry(Track.new(layout))
		for model: Kart.Model in Kart.Model.values():
			game.show_menu()
			game.select_setup(layout, model)
			_trial(false)
			game.show_menu()
			_trial(true)
	game.free()
	var records := ConfigFile.new()
	_check(records.load(path + ".times") == OK, "Time-trial records should be saved")
	if records.has_section("time_trial"):
		_check(records.get_section_keys("time_trial").size() == 8, "Each new venue, car and weather needs a separate time")
		_check(records.get_section_keys("ghost").size() == 4, "There should be a fastest ghost for each new layout and model")
	else:
		_check(false, "Missing lap times")
	for file in [path, path + ".times"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	if failures == 0:
		print("European circuit geometry, dry and wet laps, sectors, timing and replays passed.")
	quit(0 if failures == 0 else 1)

func _verify_geometry(track: Track) -> void:
	_check(absf(track.length - LENGTHS[track.layout]) < 0.01, "Incorrect lap length: " + track.title)
	_check(track.sample(-13.5).distance_to(track.sample(0.0)) > 13.4, "Grid must start on a long straight")
	var sum_turn := 0.0
	for i in track.points.size():
		var j := (i + 1) % track.points.size()
		var span := track.points[j].distance_to(track.points[i])
		_check(span > 0.5 and span < 1.2, "Unexpected seam or sampling gap")
		sum_turn += track.tangents[i].angle_to(track.tangents[j])
		_check(absf(track.bends[i]) * track.barrier_width(i, 1.0) < 1.0, "An inside rail should not fold through the apex")
		for side in [-1.0, 1.0]:
			var s := track.distances[i]
			var limit := track.barrier_width(i, side)
			var at := track.closest(track.sample(s, side * (limit + 0.30)))
			var error := wrapf(at.x - s, -track.length * 0.5, track.length * 0.5)
			_check(absf(error) < 0.7 and at.y * side > limit, "Nearby return lanes must not steal the rail collision")
	_check(absf(sum_turn - TAU) < 0.005, "The route must close clockwise")
	for gate in Track.GATE_COUNT:
		var s := track.distances[track.gates[gate]]
		var from := track.sample(s - 0.5)
		var to := track.sample(s + 0.5)
		_check(track.crossed_gate(gate, from, to) >= 0 and track.crossed_gate(gate, to, from) < 0, "Every timing gate must face the racing direction")

func _trial(wet: bool) -> void:
	var kart := game.vehicle
	var track := game.track
	game.set_conditions(3 if wet else 0, 100, 0, 0)
	game.set_tuning(Setup.new(Setup.PRESETS["雨地" if wet else "标准"]))
	game.start_session()
	var largest := 0.0
	var last_gate := 1
	var sectors := 0
	var label := "%s / %s / %s" % [track.title, kart.title, "wet" if wet else "dry"]
	for tick in 24000:
		var previous := kart.p
		game._previous_heading = kart.heading
		game._previous_steer = kart.steer
		if wet:
			Driver.drive(kart, 19.0, 3.45, 2.65, 75)
		else:
			Driver.drive(kart, 26.0, 8.3, 3.8, 85)
		game._tick_timing(DT, previous)
		largest = maxf(largest, absf(kart.progress.y))
		if not game.lap_valid or not kart.p.is_finite() or kart.hit > 0.0:
			_check(false, "%s invalid at %.1f m, offset %.2f m" % [label, kart.progress.x, kart.progress.y])
			return
		if game.lap_number == 2:
			break
		last_gate = game.next_gate
		sectors = game.current_sector
	_check(game.lap_number == 2 and last_gate == Track.GATE_COUNT and sectors == 2, "Missed a gate or split in " + label)
	_check(game.best > 50.0 and game.best < 195.0 and largest < track.half_width, "Unexpected lap or track excursion in " + label)
	_check(game.ghost.replay_time > 0 and game.lap_delta.reference.size() == game.lap_delta.INTERVALS + 1, "Missing reference or ghost in " + label)
	print("TIMING %s: %.2f s, max offset %.2f m" % [label, game.best, largest])
