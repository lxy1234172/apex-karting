extends SceneTree

const Race = preload("res://scripts/main.gd")
const Track = preload("res://scripts/track.gd")
const Kart = preload("res://scripts/kart_physics.gd")

var game: Race
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var path := OS.get_temp_dir().path_join("apex-ghost-test-%d.cfg" % OS.get_process_id())
	_open_game(path)
	game.records = ConfigFile.new()
	game.weather_index = 0
	game.grip_percent = 100
	game.wind_speed = 0
	var first_track := game.track.layout
	var first_model := game.vehicle.model
	var other_track := Track.Layout.PINE_RIDGE if first_track == Track.Layout.WILLOW_BEND else Track.Layout.WILLOW_BEND
	var other_model := Kart.Model.CLUB_125 if first_model == Kart.Model.CLUB_70 else Kart.Model.CLUB_70
	var first_pair := game._pair_key(first_track, first_model)
	var key := game._record_key()
	game.records.set_value("time_trial", key, 19.5)
	game.records.set_value("time_trial", first_pair + "_1_g100_w0_d0", 18.25)
	game.records.set_value("time_trial", game._pair_key(first_track, other_model) + "_2_g90_w1_d4", 65.25)
	game.records.set_value("time_trial", game._pair_key(other_track, other_model) + "_3_g99_w5_d1", 70.5)
	_check(game._save_times() == OK, "Seed condition records written to disk")
	game.free()
	_open_game(path)
	_check(_selected_best() == 18.25 and game.ghost.replay.is_empty(), "Opening the menu includes the quickest legacy time across conditions")
	_check(game.best_lap(first_track, other_model) == 65.25, "Same track with the other model has a separate leaderboard entry")
	_check(game.best_lap(other_track, other_model) == 70.5, "Other track has its own leaderboard entry")
	_check(game.best_lap(other_track, first_model) < 0.0, "Unplayed pair has no leaderboard time")
	game.weather_index = 0
	game.grip_percent = 100
	game.wind_speed = 0
	game.start_session()
	_check(not game.ghost.visible and game.ghost.recording.is_empty(), "Out lap does not show or record a ghost")
	_move(-1.0, 1.0, 0.1)
	_drive(0.0, 1.0, 20.0)
	_check(_selected_best() == 18.25 and game.best == 19.5, "The first recorded ghost preserves quicker legacy times")
	var first_replay := game.ghost.replay
	var first_time := game.ghost.replay_time
	_check(first_time > 18.25 and is_equal_approx(first_time, game.track.length / 20.0), "Replay uses interpolated lap time")
	var line := game.track.sample(0.0, 0.55)
	game.ghost.prepare_visual(game.kart)
	game.ghost.play_at(0.0, Vector3(0, 8, 0))
	_check(game.ghost.visible and Vector2(game.ghost.position.x, game.ghost.position.z).distance_to(line) < 0.02, "Ghost starts from the recorded crossing and lateral offset")
	game.ghost.play_at(first_time * 0.5, Vector3(0, 8, 0))
	var midpoint := Vector2(game.ghost.position.x, game.ghost.position.z)
	_check(midpoint.distance_to(game.track.sample(game.track.length * 0.5, 0.55)) < 0.4, "Ghost follows the timed racing line")
	game.ghost.play_at(first_time, Vector3(0, 8, 0))
	_check(game.ghost.visible and Vector2(game.ghost.position.x, game.ghost.position.z).distance_to(line) < 0.02, "Ghost ends exactly at the finish crossing")
	game.ghost.play_at(first_time + 0.01, Vector3(0, 8, 0))
	_check(not game.ghost.visible, "Ghost disappears after its lap ends")
	_drive(0.0, 1.0, 15.0)
	_check(game.ghost.replay == first_replay, "Slower replay cannot replace the fastest one")
	_drive(0.0, 0.5, 60.0)
	game.recover()
	_check(game.ghost.recording.is_empty(), "Recover discards the invalid recording")
	_drive(0.5, 1.0, 60.0)
	_check(game.ghost.replay == first_replay and _selected_best() == 18.25, "Invalid lap cannot replace either record")
	game.ghost_enabled = false
	game._records_path = path.path_join("unwritable.cfg")
	_drive(0.0, 1.0, 60.0)
	var fastest := game.ghost.replay_time
	_check(fastest < 18.25 and _selected_best() == fastest and game.best == fastest, "Faster valid lap updates time and replay with the ghost hidden")
	_check(game.notice.contains("保存失败"), "Failed save is reported")
	game._records_path = path
	_drive(0.0, 1.0, 15.0)
	_check(not game.notice.contains("保存失败"), "Next valid lap retries the pending save")
	game.free()
	_open_game(path)
	_check(is_equal_approx(_selected_best(), fastest) and is_equal_approx(game.ghost.replay_time, fastest), "Fresh instance restores the pair time and replay on the main menu")
	game.weather_index = 2
	game.start_session()
	_check(game.best < 0.0 and is_equal_approx(game.ghost.replay_time, fastest), "Replay stays available across weather conditions")
	game.ghost_enabled = true
	_move(-1.0, 1.0, 0.1)
	game._process(1.0 / 60.0)
	_check(game.ghost.visible, "Crossing the start after reopening plays the restored ghost")
	game._build_kart(other_model)
	game.start_session()
	_check(_selected_best() == 65.25 and game.ghost.replay.is_empty(), "Different kart keeps its own time and replay")
	game._build_kart(first_model)
	game._build_track(other_track)
	game.vehicle.track = game.track
	game.start_session()
	_check(_selected_best() < 0.0 and game.ghost.replay.is_empty(), "Different track keeps its own time and replay")
	game._build_track(first_track)
	game.vehicle.track = game.track
	game.set_mode(false)
	game.start_session()
	var saved := game.records.encode_to_text()
	_move(-1.0, 1.0, 0.1)
	_drive(0.0, 1.0, 100.0)
	_check(game.records.encode_to_text() == saved and game.ghost.recording.is_empty() and not game.ghost.visible, "Practice leaves saved times and replay alone")
	game.free()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	if failures == 0:
		print("Lap record and ghost checks passed.")
	quit(0 if failures == 0 else 1)

func _open_game(path: String) -> void:
	game = Race.new()
	game._records_path = path
	game._display_path = path + ".settings"
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)

func _selected_best() -> float:
	return game.best_lap(game.track.layout, game.vehicle.model)

func _drive(from: float, to: float, speed: float) -> void:
	var start := game.track.length * from + 1.0
	var finish := game.track.length * to + 1.0
	var ticks := ceili((finish - start) / 1.5)
	var previous := start
	for i in range(1, ticks + 1):
		var next := lerpf(start, finish, float(i) / ticks)
		_move(previous, next, (next - previous) / speed)
		previous = next

func _move(previous: float, next: float, delta: float) -> void:
	game.vehicle.p = game.track.sample(next, 0.55)
	game.vehicle.progress = game.track.closest(game.vehicle.p)
	var forward := game.track.tangents[game.track.index_at(next)]
	game.vehicle.heading = atan2(forward.x, -forward.y)
	game._tick_timing(delta, game.track.sample(previous, 0.55))

func _check(passed: bool, message: String) -> void:
	if not passed:
		failures += 1
		push_error(message)
