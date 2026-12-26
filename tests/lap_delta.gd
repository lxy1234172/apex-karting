extends SceneTree

const Race = preload("res://scripts/main.gd")

var game := Race.new()
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	game._display_path = OS.get_temp_dir().path_join("apex-delta-%d.cfg" % OS.get_process_id())
	game._records_path = game._display_path + ".times"
	root.add_child(game)
	game.set_mode(false)
	game.start_session()
	var empty_records := game.records.encode_to_text()
	_move(-1, 1, 0.1)
	_check(game.lap_number == 1 and is_nan(game.lap_delta.live_delta()), "First crossing starts reference recording")
	_drive(0.0, 1.0, 20.0)
	var reference_time := game.track.length / 20.0
	_check(absf(game.best - reference_time) < 0.001, "Interpolated start and finish times")
	_check(game.lap_delta.reference.size() == game.lap_delta.INTERVALS + 1, "Complete valid reference")
	_drive(0.0, 0.5, 25.0)
	_check(absf(game.lap_delta.live_delta() + reference_time * 0.1) < 0.002, "Faster at the same position gives a negative delta")
	_drive(0.5, 1.0, 25.0)
	_check(game.notice.contains("−") and game.best < reference_time, "Finish compares against the previous reference")
	var fastest := game.lap_delta.reference.duplicate()
	_drive(0.0, 0.5, 15.0)
	_check(game.lap_delta.live_delta() > 0.0, "Slower gives a positive delta")
	_drive(0.5, 1.0, 15.0)
	_check(game.lap_delta.reference == fastest, "Slower lap preserves the reference")
	_drive(0.0, 0.5, 30.0)
	game.recover()
	_drive(0.5, 1.0, 30.0)
	_check(game.notice == "上圈无效" and game.lap_delta.reference == fastest, "Recovered lap cannot replace the reference")
	_check(game.records.encode_to_text() == empty_records, "Practice never writes time-trial records")
	game.start_session()
	_check(game.lap_delta.reference.is_empty(), "Practice restart clears its reference")

	game.records = ConfigFile.new()
	game.set_mode(true)
	var key := game._record_key()
	game.records.set_value("time_trial", key, 31.0)
	game.start_session()
	_check(game.best == 31.0 and game.lap_delta.reference.is_empty(), "Legacy time-only record")
	game.records.set_value("delta_reference", key, fastest)
	var serialized := game.records.encode_to_text()
	game.records = ConfigFile.new()
	game.records.parse(serialized)
	game.start_session()
	_check(absf(game.lap_delta.reference[-1] - fastest[-1]) < 0.0001, "Reference survives ConfigFile serialization")
	game.weather_index = (game.weather_index + 1) % game.WEATHER_NAMES.size()
	game.start_session()
	_check(game.lap_delta.reference.is_empty(), "Different conditions use a separate reference")

	var timer := game.lap_delta
	timer.load_reference(fastest)
	timer.start_lap()
	timer.update(0.99, 1.0)
	_check(is_nan(timer.live_delta()), "Reversing over the line cannot look like a completed lap")
	timer.update(0.01, 3.0)
	var before := timer.live_delta()
	timer.update(0.01, 4.0)
	_check(is_equal_approx(timer.live_delta(), before + 1.0), "Delta grows while stationary")
	game.free()
	if failures == 0:
		print("Lap delta checks passed.")
	quit(0 if failures == 0 else 1)

# Start each lap one metre past the timing line so the crossing falls inside a tick.
func _drive(from: float, to: float, speed: float) -> void:
	var start := game.track.length * from + 1.0
	var end := game.track.length * to + 1.0
	var count := ceili((end - start) / 1.5)
	var previous := start
	for step in range(1, count + 1):
		var distance := lerpf(start, end, float(step) / count)
		_move(previous, distance, (distance - previous) / speed)
		previous = distance

func _move(previous: float, distance: float, seconds: float) -> void:
	game.vehicle.p = game.track.sample(distance)
	game.vehicle.progress = game.track.closest(game.vehicle.p)
	game._tick_timing(seconds, game.track.sample(previous))

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
