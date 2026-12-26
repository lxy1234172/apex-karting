extends SceneTree

const Race = preload("res://scripts/main.gd")
var game := Race.new()
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1

func _finger(index: int, control: String, pressed := true) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = game.dashboard.touch.zones[control].get_center()
	event.pressed = pressed
	root.push_input(event, true)

func _run() -> void:
	var path := OS.get_temp_dir().path_join("kart-touch-%d" % OS.get_process_id())
	game._display_path = path + ".settings"
	game._records_path = path + ".times"
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.dashboard.touchscreen = true
	game.start_session()
	var pad := game.dashboard.touch
	await process_frame
	_check(pad.visible and pad.size == game.dashboard.size, "Touch control layout")
	_finger(1, "gas")
	_finger(2, "left")
	for tick in 20:
		game._physics_process(1.0 / 120)
	_check(game.vehicle.steer < 0 and game.vehicle.throttle > .1, "Steering under power")
	var drag := InputEventScreenDrag.new()
	drag.index = 2
	drag.position = pad.zones.right.get_center()
	root.push_input(drag, true)
	_check(pad.held("right") and not pad.held("left"), "Slide to opposite steering")
	_finger(2, "right", false)
	_check(pad.held("gas") and not pad.held("right"), "Independent steering and throttle release")
	_finger(1, "gas", false)
	_finger(4, "brake")
	game._physics_process(1.0/120)
	_check(game.vehicle.brake > 0.0, "Touch brake")
	_finger(5, "camera")
	_check(not game.onboard, "Toggle chase camera")
	_finger(6, "pause")
	_check(game.state == Race.PAUSED and not pad.visible and pad.fingers.is_empty(), "Release all controls on pause")
	game.toggle_pause()
	_check(pad.visible and not pad.held("brake"), "No stale brake input")
	game.free()
	for file in [path + ".settings", path + ".times"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	if failures == 0:
		print("Multi-touch steering, pedals, view and pause passed.")
	quit(1 if failures else 0)
