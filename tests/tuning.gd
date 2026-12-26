extends SceneTree

const Race = preload("res://scripts/main.gd")
const Track = preload("res://scripts/track.gd")
const Kart = preload("res://scripts/kart_physics.gd")
const Setup = preload("res://scripts/kart_setup.gd")
var game: Race
var failures := 0
var settings_path := OS.get_temp_dir().path_join("apex-setup-%d.cfg" % OS.get_process_id())
var times_path := OS.get_temp_dir().path_join("apex-tuning-times-%d.cfg" % OS.get_process_id())

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _open() -> void:
	game = Race.new()
	game._display_path = settings_path
	game._records_path = times_path
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)

func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	game._input(event)

# Route menu clicks through the viewport to catch obscured or mispositioned controls.
func _click(control: Control) -> void:
	var point := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion, true)
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = point
		click.pressed = down
		root.push_input(click, true)
	await process_frame

func _run() -> void:
	_open()
	await process_frame
	_check(game.track.layout == Track.Layout.WILLOW_BEND and game.vehicle.model == Kart.Model.CLUB_70, "Keep the original default setup")
	_check(game._pair_key(Track.Layout.PINE_RIDGE, Kart.Model.CLUB_125) == "club125" and
		game._pair_key(Track.Layout.WILLOW_BEND, Kart.Model.CLUB_70) == "willow_club70", "Preserve existing time and replay keys")
	var keys := {}
	for layout: Track.Layout in Track.Layout.values():
		for model: Kart.Model in Kart.Model.values():
			keys[game._pair_key(layout, model)] = true
	_check(keys.size() == 8, "All four circuits and two models have unique record keys")
	_check(Setup.new(Setup.PRESETS["高速"]).brake_assist, "Older setups should gain brake assistance by default")
	_check(Setup.new(42).label() == "标准", "Unknown setup data should use factory values")
	var invalid := Setup.new({"gearing": -1, "brake": 999, "caster": "invalid"})
	_check(invalid.gearing == 92 and invalid.brake == 110 and invalid.caster == 12, "Saved setup values must be validated")
	var ui := game.dashboard
	await _click(ui.track_buttons[2])
	await _click(ui.kart_buttons[1])
	_check(game.track.layout == Track.Layout.LONATO and game.vehicle.model == Kart.Model.CLUB_125, "New circuit and kart buttons must select the right vehicle")
	_check(ui.track == game.track and ui.track_buttons[2].button_pressed, "Map and selected circuit must follow the venue")
	_press(KEY_T)
	_check(ui.tuning_open and not ui.menu_nodes.visible and ui.tuning_nodes.visible, "T opens the tuning page")
	ui.preset_buttons[1].pressed.emit()
	_check(ui.draft.label() == "短道" and game.vehicle.setup.label() == "标准", "Preset edits stay in a draft")
	_press(KEY_ESCAPE)
	_check(not ui.tuning_open and game.state == Race.MENU and game.vehicle.setup.label() == "标准", "Escape cancels without changing the car")
	await _click(ui.menu_tuning)
	await _click(ui.brake_assist_button)
	_check(not ui.draft.brake_assist and game.vehicle.setup.brake_assist, "The assist switch edits only the draft")
	await _click(ui.preset_buttons[1])
	_check(not ui.draft.brake_assist, "Mechanical presets must respect the selected brake assistance")
	await _click(ui.tune_sliders["caster"])
	_check(ui.draft.caster == 12 and game.vehicle.setup.caster == 12, "The centre of the caster slider selects 12 degrees")
	ui.tune_sliders["brake"].value = 70
	_check(ui.draft.label() == "自定义", "A manual adjustment should deselect all presets")
	var custom := ui.draft.values()
	ui.close_tuning(true)
	_check(game.vehicle.setup.values() == custom, "Applying manual changes must update the car")
	var custom_ratio := game.vehicle.drive_ratio
	ui.track_buttons[3].pressed.emit()
	_check(game.vehicle.setup.label() == "标准", "Tuning is separated by track")
	ui.menu_tuning.pressed.emit()
	ui.preset_buttons[2].pressed.emit()
	ui.close_tuning(true)
	ui.kart_buttons[0].pressed.emit()
	_check(game.vehicle.setup.label() == "标准", "Tuning is separated by model")
	ui.kart_buttons[1].pressed.emit()
	_check(game.vehicle.setup.label() == "高速", "The chosen model should restore its tune")
	ui.track_buttons[2].pressed.emit()
	_check(game.vehicle.setup.values() == custom and game.vehicle.drive_ratio == custom_ratio, "Switching back restores the exact custom setup")
	game.free()
	_open()
	_check(game.track.layout == Track.Layout.LONATO and game.vehicle.model == Kart.Model.CLUB_125 and game.vehicle.setup.values() == custom, "App restart restores track, kart and setup")
	_check(game.vehicle.drive_ratio == custom_ratio, "Reloads must not stack tuning multipliers")
	_check(not game.vehicle.setup.brake_assist, "Brake assistance must survive restart")
	game.dashboard.open_tuning()
	await _click(game.dashboard.brake_assist_button)
	game.dashboard.close_tuning(true)
	_check(game.vehicle.setup.brake_assist, "A driver can switch the aid back on independently")
	game.start_session()
	_press(KEY_T)
	_check(not game.dashboard.tuning_open, "The setup page cannot open while driving")
	game.vehicle.p = game.track.sample(0.1)
	game.vehicle.progress = game.track.closest(game.vehicle.p)
	game._tick_timing(0.015, game.track.sample(-0.1))
	_check(game.lap_running and game.lap_valid and not game.ghost.recording.is_empty(), "A clean crossing starts timing and ghost capture")
	var key := game._record_key()
	game.toggle_pause()
	await _click(game.dashboard.pause_tuning)
	_check(game.dashboard.tuning_open, "The tuning button must be reachable while paused")
	game.dashboard.close_tuning(true)
	_check(game.lap_valid, "Reapplying the current setup must not invalidate a lap")
	_press(KEY_T)
	game.dashboard.preset_buttons[0].pressed.emit()
	_press(KEY_ESCAPE)
	_check(game.state == Race.PAUSED and game.lap_valid, "Cancelling tuning must keep the game paused and the lap valid")
	game.dashboard.open_tuning()
	game.dashboard.preset_buttons[0].pressed.emit()
	game.dashboard.close_tuning(true)
	_check(game.vehicle.setup.label() == "标准" and is_equal_approx(game.vehicle.drive_ratio, Kart.GEARS), "Standard preset must restore factory physics")
	_check(not game.lap_valid and game.ghost.recording.is_empty() and game._record_key() == key, "A mid-lap change cancels recording but keeps the comparison class")
	game.toggle_pause()
	game._tick_timing(0.015, game.track.sample(-0.1))
	_check(game.lap_number == 2 and game.lap_valid and game.best < 0.0 and not game.records.has_section("time_trial"), "Next crossing starts a clean lap without saving the invalid one")
	game.free()
	_open()
	_check(game.vehicle.setup.label() == "标准", "Restored defaults survive relaunch")
	game.free()
	for path in [settings_path, times_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	if failures == 0:
		print("Tuning menu, presets, independent saves, timing and invalidation checks passed.")
	quit(0 if failures == 0 else 1)
