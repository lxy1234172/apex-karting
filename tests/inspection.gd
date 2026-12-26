extends SceneTree

const Race = preload("res://scripts/main.gd")
const Inspection = preload("res://scripts/kart/inspection.gd")
const Kart = preload("res://scripts/kart_physics.gd")
const Model = preload("res://scripts/kart_model.gd")
var game := Race.new()
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event, true)

func _joy(code: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = code
	event.pressed = true
	root.push_input(event, true)

func _click(button: Button) -> void:
	_pointer(button.get_global_rect().get_center())
	await process_frame

func _pointer(at: Vector2, move := Vector2.ZERO, button := MOUSE_BUTTON_LEFT) -> void:
	var mouse := InputEventMouseMotion.new()
	mouse.position = at
	root.push_input(mouse, true)
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = button
		click.position = at if down else at+move
		click.pressed = down
		root.push_input(click, true)
		if down and not move.is_zero_approx():
			var drag := InputEventMouseMotion.new()
			drag.position = at+move
			drag.relative = move
			drag.button_mask = MOUSE_BUTTON_MASK_LEFT
			root.push_input(drag, true)
	game._process(.5)

func _run() -> void:
	var path := OS.get_temp_dir().path_join("apex-inspection-%d" % OS.get_process_id())
	game._display_path = path + ".cfg"
	game._records_path = path + ".times"
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	await process_frame
	var ui := game.dashboard
	var camera := game.camera
	var viewer := game.inspection
	var initial := game.vehicle.p
	var centre := ui.size*.5
	game._process(.01)
	var first := game.display_settings.encode_to_text()
	await _click(ui.inspect_button)
	_check(viewer.view == Inspection.View.BODY and ui.inspection_nodes.visible, "View kart button")
	_check(not ui.menu_nodes.visible and not ui.condition_nodes.visible and not ui.view_nodes.visible, "Menu left active under inspection")
	var front := camera.transform
	_pointer(centre, Vector2(235, 150))
	_check(not camera.transform.is_equal_approx(front), "Dragging must orbit the kart")
	var field := camera.fov
	_pointer(centre, Vector2.ZERO, MOUSE_BUTTON_WHEEL_UP)
	_check(camera.fov < field, "Mouse wheel must zoom")
	_key(KEY_R)
	game._process(.1)
	_check(camera.transform.is_equal_approx(front) and is_equal_approx(camera.fov, field), "Restore the original framing")
	await _click(ui.inspection_buttons[1])
	_check(viewer.view == Inspection.View.COCKPIT and not camera.get_cull_mask_value(Model.UPPER_BODY_LAYER), "Hide the driver's head")
	_pointer(centre, Vector2(-385, 0))
	_check(is_equal_approx(viewer.steer, -Kart.MAX_STEER) and game.kart.steering.rotation.z > 1.0, "Drag to full steering lock")
	_check(game.vehicle.steer == 0.0 and game.vehicle.p == initial, "View controls changed simulation")
	_key(KEY_ENTER)
	_key(KEY_T)
	_joy(JOY_BUTTON_START)
	_check(not ui.tuning_open and game.state == Race.MENU and viewer.active, "Driving or tuning input leaked into inspection")
	_key(KEY_3)
	_check(viewer.view == Inspection.View.ENGINE and camera.get_cull_mask_value(Model.UPPER_BODY_LAYER), "Driver hidden after leaving cockpit")
	for view in 3:
		game.inspect_kart(view)
		for offset in [Vector2.ONE, -2.0*Vector2.ONE, Vector2(-1,3)]:
			viewer.drag(offset)
			viewer.zoom(offset.y * 100.0)
			game._process(.5)
			var from := game.kart.body.to_local(camera.global_position)
			_check(camera.transform.is_finite() and from.y > .17 and camera.fov > 12 and camera.fov < 100, "Invalid viewing range")
	await _click(ui.inspection_back)
	_check(ui.menu_nodes.visible and not viewer.active and not ui.inspection_nodes.visible, "Return to menu button")
	_key(KEY_C)
	_key(KEY_2)
	_key(KEY_ESCAPE)
	_check(not viewer.active and camera.get_cull_mask_value(Model.UPPER_BODY_LAYER), "Exit cockpit to menu")
	_joy(JOY_BUTTON_X)
	_joy(JOY_BUTTON_LEFT_SHOULDER)
	_check(viewer.view == Inspection.View.ENGINE, "Controller wraparound")
	_joy(JOY_BUTTON_B)
	_check(not viewer.active and game.display_settings.encode_to_text() == first, "Viewing must not change saved settings")
	_key(KEY_T)
	_key(KEY_C)
	_check(ui.tuning_open and not viewer.active, "Inspection opened over setup")
	_key(KEY_ESCAPE)
	_key(KEY_ENTER)
	_key(KEY_C)
	game._process(.016)
	_check(game.state == Race.RUNNING and not viewer.active and is_equal_approx(camera.fov, 75.0), "Restore first-person lap camera")
	game.show_menu()
	game.set_first_person(false)
	game.inspect_kart(Inspection.View.COCKPIT)
	game._process(.1)
	game.start_session()
	game._process(.1)
	_check(not viewer.active and camera.get_cull_mask_value(Model.UPPER_BODY_LAYER) and is_equal_approx(camera.fov, 67.0), "Restore chase camera")
	game.free()
	for file in [path+".cfg", path+".times"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	if failures == 0:
		print("Inspection camera, controls, layers and saved preferences passed.")
	quit(1 if failures else 0)
