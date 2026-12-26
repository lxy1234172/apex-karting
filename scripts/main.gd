extends Node3D

const Track = preload("res://scripts/track.gd")
const World = preload("res://scripts/world.gd")
const KartModel = preload("res://scripts/kart_model.gd")
const Inspection = preload("res://scripts/kart/inspection.gd")
const KartPhysics = preload("res://scripts/kart_physics.gd")
const KartSetup = preload("res://scripts/kart_setup.gd")
const Interface = preload("res://scripts/interface.gd")
const LapDelta = preload("res://scripts/lap_delta.gd")
const LapGhost = preload("res://scripts/lap_ghost.gd")

const MENU := 0
const RUNNING := 1
const PAUSED := 2
const WEATHER_NAMES := ["晴天", "阴天", "小雨", "大雨"]
const WETNESS := [0.0, 0.0, 0.52, 1.0]
const CLOUD := [0.0, 0.48, 0.72, 1.0]
const WIND_FROM := ["北", "东北", "东", "东南", "南", "西南", "西", "西北"]
const MIN_GRIP := 60
const MAX_GRIP := 120
const MAX_WIND := 15
const SAVE_FILE := "user://apex_times.cfg"
const DISPLAY_FILE := "user://apex_display.cfg"

var track: Track
var venue: World
var vehicle: KartPhysics
var kart: KartModel
var inspection := Inspection.new()
var camera := Camera3D.new()
var _menu_light := OmniLight3D.new()
var dashboard := Interface.new()
var engine := AudioStreamPlayer.new()
var scrub := AudioStreamPlayer.new()
var rumble := AudioStreamPlayer.new()
var records := ConfigFile.new()
var display_settings := ConfigFile.new()
var state := MENU
var timed_mode := true
var weather_index := 0
var grip_percent := 100
var wind_speed := 0
var wind_from := 0
var onboard := true
var ghost_enabled := true
var elapsed := 0.0
var lap_elapsed := 0.0
var lap_elapsed_at_sector := 0.0
var lap_number := 0
var lap_running := false
var lap_valid := true
var next_gate := 1
var current_sector := 0
var splits := PackedFloat32Array([-1.0, -1.0, -1.0])
var best := -1.0
var lap_delta := LapDelta.new()
var ghost := LapGhost.new()
var notice := ""
var notice_for := 0.0
var _scene_time := 0.0
var _camera_cut := true
var _camera_anchor := Vector3.ZERO
var _look_yaw := 0.0
var _previous_p := Vector2.ZERO
var _previous_heading := 0.0
var _previous_steer := 0.0
var _lap_origin := 0.0
var _last_fullscreen := false
var _display_path := DISPLAY_FILE
var _records_path := SAVE_FILE
var _pair_bests: Dictionary[String, float] = {}
var _records_dirty := false

func _ready() -> void:
	var window := get_window()
	if not OS.has_feature("web"):
		window.min_size = Vector2i(800, 500)
	display_settings.load(_display_path)
	var layout := int(display_settings.get_value("setup", "track", Track.Layout.WILLOW_BEND))
	var model := int(display_settings.get_value("setup", "kart", KartPhysics.Model.CLUB_70))
	_build_track((layout if Track.LAYOUT_NAMES.has(layout) else Track.Layout.WILLOW_BEND) as Track.Layout)
	_build_kart(clampi(model, KartPhysics.Model.CLUB_125, KartPhysics.Model.CLUB_70) as KartPhysics.Model)
	add_child(ghost)
	camera.near = 0.035
	camera.far = 730.0
	camera.current = true
	add_child(camera)
	_menu_light.light_color = Color("#fffae9")
	_menu_light.omni_range = 5.0
	_menu_light.light_energy = 2.5
	_menu_light.light_specular = .36
	add_child(_menu_light)
	var canvas := CanvasLayer.new()
	add_child(canvas)
	canvas.add_child(dashboard)
	var result := records.load(ProjectSettings.globalize_path(_records_path))
	if result != OK and result != ERR_FILE_NOT_FOUND:
		push_warning("无法读取圈速和幽灵车存档：%s" % error_string(result))
	_index_pair_bests()
	onboard = bool(display_settings.get_value("camera", "first_person", true))
	ghost_enabled = bool(display_settings.get_value("display", "ghost", true))
	weather_index = clampi(int(display_settings.get_value("conditions", "weather", 0)), 0, WEATHER_NAMES.size() - 1)
	grip_percent = clampi(int(display_settings.get_value("conditions", "grip", 100)), MIN_GRIP, MAX_GRIP)
	wind_speed = clampi(int(display_settings.get_value("conditions", "wind_speed", 0)), 0, MAX_WIND)
	wind_from = posmod(int(display_settings.get_value("conditions", "wind_from", 0)), WIND_FROM.size())
	_apply_conditions()
	dashboard.configure(self, track)
	if DisplayServer.get_name() != "headless":
		_configure_display()
		_load_sound(engine, preload("res://assets/engine.wav"))
		_load_sound(scrub, preload("res://assets/scrub.wav"))
		_load_sound(rumble, preload("res://assets/rumble.wav"))
	else:
		for player in [engine, scrub, rumble]:
			add_child(player)
	show_menu()

func _load_sound(player: AudioStreamPlayer, source: AudioStreamWAV) -> void:
	var sample: AudioStreamWAV = source.duplicate()
	sample.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sample.loop_begin = 0
	sample.loop_end = sample.data.size() / 2
	player.stream = sample
	player.volume_db = -65.0
	add_child(player)

func _input(event: InputEvent) -> void:
	if inspection.active and event is InputEventKey and event.pressed:
		if event.physical_keycode in [KEY_MINUS, KEY_EQUAL, KEY_KP_ADD, KEY_KP_SUBTRACT]:
			inspection.zoom(1.0 if event.physical_keycode in [KEY_EQUAL, KEY_KP_ADD] else -1.0)
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F11 or (event.physical_keycode == KEY_F and event.ctrl_pressed and event.meta_pressed):
			toggle_fullscreen()
			get_viewport().set_input_as_handled()
			return
		if inspection.active:
			match event.physical_keycode:
				KEY_C, KEY_ESCAPE:
					inspect_kart(Inspection.View.CLOSED)
				KEY_1, KEY_2, KEY_3:
					inspect_kart(event.physical_keycode - KEY_1)
				KEY_R:
					inspect_kart(inspection.view)
				_:
					return
			get_viewport().set_input_as_handled()
			return
		if dashboard.tuning_open:
			if event.physical_keycode == KEY_ESCAPE:
				dashboard.close_tuning()
				get_viewport().set_input_as_handled()
			return
		match event.physical_keycode:
			KEY_C:
				if state == MENU:
					inspect_kart(Inspection.View.BODY)
					get_viewport().set_input_as_handled()
			KEY_T:
				if state != RUNNING:
					dashboard.open_tuning()
					get_viewport().set_input_as_handled()
			KEY_ESCAPE:
				toggle_pause()
				get_viewport().set_input_as_handled()
			KEY_ENTER, KEY_KP_ENTER:
				if state == MENU and not is_instance_valid(get_viewport().gui_get_focus_owner()):
					start_session()
					get_viewport().set_input_as_handled()
			KEY_R:
				if state == RUNNING:
					recover()
			KEY_V:
				if state == RUNNING:
					switch_view()
	elif event is InputEventJoypadButton and event.pressed:
		if inspection.active:
			match event.button_index:
				JOY_BUTTON_B:
					inspect_kart(Inspection.View.CLOSED)
				JOY_BUTTON_X, JOY_BUTTON_RIGHT_SHOULDER:
					inspect_kart((inspection.view + 1) % Inspection.TITLES.size())
				JOY_BUTTON_LEFT_SHOULDER:
					inspect_kart(posmod(inspection.view - 1, Inspection.TITLES.size()))
				JOY_BUTTON_Y:
					inspect_kart(inspection.view)
				_:
					return
			get_viewport().set_input_as_handled()
			return
		if dashboard.tuning_open:
			if event.button_index == JOY_BUTTON_B:
				dashboard.close_tuning()
				get_viewport().set_input_as_handled()
			return
		match event.button_index:
			JOY_BUTTON_START:
				if state == MENU:
					start_session()
				else:
					toggle_pause()
				get_viewport().set_input_as_handled()
			JOY_BUTTON_Y:
				if state == RUNNING:
					recover()
			JOY_BUTTON_X:
				if state == RUNNING:
					switch_view()
				elif state == MENU:
					inspect_kart(Inspection.View.BODY)
					get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if inspection.active and inspection.pointer(event, get_viewport().get_visible_rect().size.y):
		get_viewport().set_input_as_handled()

func inspect_kart(view: int) -> void:
	if state != MENU or dashboard.tuning_open:
		return
	inspection.select(view)
	_menu_light.light_energy = 2.5 if not inspection.active else (1.04 if view == Inspection.View.COCKPIT else 1.55)
	camera.set_cull_mask_value(KartModel.UPPER_BODY_LAYER, inspection.view != Inspection.View.COCKPIT)
	_camera_cut = true
	get_viewport().gui_release_focus()
	dashboard.refresh()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and state == RUNNING:
		toggle_pause()

func is_fullscreen() -> bool:
	var mode := get_window().mode
	return mode == Window.MODE_FULLSCREEN or mode == Window.MODE_EXCLUSIVE_FULLSCREEN

func toggle_fullscreen() -> void:
	get_window().mode = Window.MODE_WINDOWED if is_fullscreen() else Window.MODE_FULLSCREEN
	_display_mode_changed()

func _configure_display() -> void:
	var window := get_window()
	if OS.has_feature("web"):
		# The browser owns the viewport. Fullscreen requires a user gesture.
		window.size_changed.connect(_display_mode_changed)
		return
	if window.mode == Window.MODE_WINDOWED:
		var screen := window.current_screen
		var work_area := DisplayServer.screen_get_usable_rect(screen)
		if work_area.has_area():
			var wanted := Vector2(window.size)
			var default_size := Vector2(
				ProjectSettings.get_setting("display/window/size/window_width_override"),
				ProjectSettings.get_setting("display/window/size/window_height_override"))
			if wanted == default_size:
				wanted *= maxf(1.0, DisplayServer.screen_get_scale(screen))
			var available := Vector2((work_area.size - Vector2i(64, 88)).max(window.min_size))
			var fit := minf(1.0, minf(available.x / wanted.x, available.y / wanted.y))
			var fitted := Vector2i(wanted * fit)
			if fitted != window.size:
				window.size = fitted
				window.position = work_area.get_center() - window.size / 2
	_last_fullscreen = is_fullscreen()
	window.size_changed.connect(_display_mode_changed)
	if not _last_fullscreen and bool(display_settings.get_value("display", "fullscreen", false)):
		window.mode = Window.MODE_FULLSCREEN
	dashboard.refresh()

func _display_mode_changed() -> void:
	var fullscreen := is_fullscreen()
	if fullscreen != _last_fullscreen:
		_last_fullscreen = fullscreen
		display_settings.set_value("display", "fullscreen", fullscreen)
		display_settings.save(_display_path)
	dashboard.refresh()

func _build_track(layout: Track.Layout) -> void:
	if venue != null:
		venue.free()
	track = Track.new(layout)
	venue = World.new()
	add_child(venue)
	venue.build(track)

func _build_kart(model: KartPhysics.Model) -> void:
	if kart != null:
		ghost.clear_visual()
		kart.free()
	vehicle = KartPhysics.new(track, model)
	_load_tuning()
	kart = KartModel.new()
	add_child(kart)
	kart.build(model)

func select_setup(layout: Track.Layout, model: KartPhysics.Model) -> void:
	if state != MENU:
		return
	if track.layout != layout:
		_build_track(layout)
		vehicle.track = track
		dashboard.set_track(track)
	if vehicle.model != model:
		_build_kart(model)
	else:
		_load_tuning()
	_apply_conditions()
	_reset_kart(venue.scenery.preview_station, 0.75)
	_load_ghost()
	display_settings.set_value("setup", "track", layout)
	display_settings.set_value("setup", "kart", model)
	if display_settings.save(_display_path) != OK:
		push_warning("无法保存赛道和车型选择")
	dashboard.refresh()

func _load_tuning() -> void:
	var pair := _pair_key(track.layout, vehicle.model)
	vehicle.apply_setup(KartSetup.new(display_settings.get_value("tuning", pair, {})))

func set_tuning(settings: KartSetup) -> void:
	if state == RUNNING or settings.values() == vehicle.setup.values():
		return
	vehicle.apply_setup(settings)
	# Keep the same reference for back-to-back runs in identical weather.
	# A complete timed lap must still use just one setup.
	if state == PAUSED and lap_running:
		_invalidate_lap()
		_announce("调校已更改 · 本圈无效", 3.5)
	display_settings.set_value("tuning", _pair_key(track.layout, vehicle.model), vehicle.setup.values())
	if display_settings.save(_display_path) != OK:
		push_warning("无法保存赛车调校")
	dashboard.refresh()

func set_mode(timed: bool) -> void:
	timed_mode = timed
	dashboard.refresh()

func set_conditions(weather: int, grip: int, speed: int, direction: int) -> void:
	var previous := _record_key()
	weather_index = clampi(weather, 0, WEATHER_NAMES.size() - 1)
	grip_percent = clampi(grip, MIN_GRIP, MAX_GRIP)
	wind_speed = clampi(speed, 0, MAX_WIND)
	wind_from = posmod(direction, WIND_FROM.size())
	_apply_conditions()
	if state != MENU and _record_key() != previous:
		_load_condition_times()
		if lap_running:
			_invalidate_lap()
			_announce("环境已调整 · 本圈无效", 3.5)
	display_settings.set_value("conditions", "weather", weather_index)
	display_settings.set_value("conditions", "grip", grip_percent)
	display_settings.set_value("conditions", "wind_speed", wind_speed)
	display_settings.set_value("conditions", "wind_from", wind_from)
	if display_settings.save(_display_path) != OK:
		push_warning("无法保存驾驶环境设置")
	dashboard.refresh()

func _apply_conditions() -> void:
	vehicle.wetness = WETNESS[weather_index]
	vehicle.track_grip = grip_percent / 100.0
	# Map north is -Z. A north wind travels south.
	vehicle.wind_velocity = Vector2.DOWN.rotated(wind_from * TAU / WIND_FROM.size()) * wind_speed
	venue.set_weather(vehicle.wetness, CLOUD[weather_index], vehicle.wind_velocity)

func _pair_key(layout: Track.Layout, model: KartPhysics.Model) -> String:
	# Keep records from the original full-power kart under their existing keys.
	var prefix := "club70" if model == KartPhysics.Model.CLUB_70 else "club125"
	return Track.SAVE_PREFIX[layout] + prefix

func _record_key() -> String:
	var pair := _pair_key(track.layout, vehicle.model)
	return "%s_%d_g%d_w%d_d%d" % [pair, weather_index, grip_percent, wind_speed, wind_from if wind_speed > 0 else 0]

func best_lap(layout: Track.Layout, model: KartPhysics.Model) -> float:
	return _pair_bests.get(_pair_key(layout, model), -1.0)

func _index_pair_bests() -> void:
	_pair_bests.clear()
	if not records.has_section("time_trial"):
		return
	for key in records.get_section_keys("time_trial"):
		# The last four fields identify weather, grip, wind speed and wind direction.
		var fields := key.rsplit("_", true, 4)
		if fields.size() != 5:
			continue
		var time: Variant = records.get_value("time_trial", key)
		if (time is float or time is int) and is_finite(time) and time > 0.0:
			var pair := fields[0]
			_pair_bests[pair] = minf(_pair_bests.get(pair, INF), float(time))

func _load_ghost() -> void:
	var pair := _pair_key(track.layout, vehicle.model)
	ghost.load_replay(records.get_value("ghost", pair, null) if records.has_section_key("ghost", pair) else null)

func _load_condition_times() -> void:
	var key := _record_key()
	best = float(records.get_value("time_trial", key, -1.0)) if timed_mode else -1.0
	var empty := PackedFloat64Array()
	lap_delta.load_reference(records.get_value("delta_reference", key, empty) if timed_mode else empty)

func show_menu() -> void:
	inspection.select(Inspection.View.CLOSED)
	_menu_light.light_energy = 2.5
	state = MENU
	_menu_light.visible = true
	elapsed = 0.0
	ghost.hide()
	ghost.stop_recording()
	_load_ghost()
	camera.set_cull_mask_value(KartModel.UPPER_BODY_LAYER, true)
	_reset_kart(venue.scenery.preview_station, 0.75)
	dashboard.refresh()
	get_viewport().gui_release_focus()

func start_session() -> void:
	inspection.select(Inspection.View.CLOSED)
	state = RUNNING
	_menu_light.visible = false
	camera.set_cull_mask_value(KartModel.UPPER_BODY_LAYER, not onboard)
	elapsed = 0.0
	lap_number = 0
	lap_running = false
	lap_valid = true
	lap_elapsed = 0.0
	current_sector = 0
	splits.fill(-1.0)
	_load_condition_times()
	_load_ghost()
	ghost.hide()
	ghost.stop_recording()
	_reset_kart(-13.5)
	_announce("通过起跑线后开始计时" if timed_mode else "自由练习", 3.3)
	dashboard.refresh()
	get_viewport().gui_release_focus()

func toggle_pause() -> void:
	if state == MENU:
		return
	state = PAUSED if state == RUNNING else RUNNING
	dashboard.refresh()
	if state == PAUSED:
		dashboard.continue_button.grab_focus()
	else:
		get_viewport().gui_release_focus()

func switch_view() -> void:
	set_first_person(not onboard)

func toggle_ghost() -> void:
	ghost_enabled = not ghost_enabled
	if not ghost_enabled:
		ghost.hide()
	display_settings.set_value("display", "ghost", ghost_enabled)
	if display_settings.save(_display_path) != OK:
		push_warning("无法保存幽灵车设置")
	dashboard.refresh()

func set_first_person(enabled: bool) -> void:
	if onboard == enabled:
		return
	onboard = enabled
	if state != MENU:
		camera.set_cull_mask_value(KartModel.UPPER_BODY_LAYER, not onboard)
		_look_yaw = 0.0
		_camera_cut = true
		_update_camera(0.0, vehicle.velocity.length())
	display_settings.set_value("camera", "first_person", onboard)
	if display_settings.save(_display_path) != OK:
		push_warning("无法保存驾驶视角")
	dashboard.refresh()

func _reset_kart(distance: float, lateral := 0.0, keep_heat := false) -> void:
	vehicle.reset(distance, lateral, keep_heat)
	kart.motion.reset()
	_previous_p = vehicle.p
	_previous_heading = vehicle.heading
	_previous_steer = vehicle.steer
	_look_yaw = 0.0
	_camera_cut = true

func recover() -> void:
	_reset_kart(vehicle.progress.x, 0.0, true)
	if lap_running:
		_invalidate_lap()
	_announce("已回到赛道 · 本圈无效" if lap_running else "已回到赛道", 2.7)

func _invalidate_lap() -> void:
	lap_valid = false
	ghost.stop_recording()

func _announce(message: String, duration: float) -> void:
	notice = message
	notice_for = duration

func _physics_process(delta: float) -> void:
	if state != RUNNING:
		return
	var turn := float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
	var gas := float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
	var brake := float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_SPACE))
	var touch := dashboard.touch
	if touch.visible:
		turn = clampf(turn + float(touch.held("right")) - float(touch.held("left")), -1, 1)
		gas = maxf(gas, float(touch.held("gas")))
		brake = maxf(brake, float(touch.held("brake")))
	var keyboard_throttle := gas > 0.0
	if Input.is_physical_key_pressed(KEY_SHIFT):
		gas *= 0.45
		brake *= 0.50
	var reverse := Input.is_physical_key_pressed(KEY_X) or (touch.visible and touch.held("back"))
	var digital := true
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		var id := pads[0]
		var stick := Input.get_joy_axis(id, JOY_AXIS_LEFT_X)
		if absf(stick) > 0.085 and is_zero_approx(turn):
			turn = signf(stick) * pow((absf(stick) - 0.085) / 0.915, 1.63)
			digital = false
		var trigger := Input.get_joy_axis(id, JOY_AXIS_TRIGGER_RIGHT)
		if trigger > 0.0 and trigger >= gas:
			gas = trigger
			keyboard_throttle = false
		brake = maxf(brake, Input.get_joy_axis(id, JOY_AXIS_TRIGGER_LEFT))
		reverse = reverse or Input.is_joy_button_pressed(id, JOY_BUTTON_B)
	_previous_p = vehicle.p
	_previous_heading = vehicle.heading
	_previous_steer = vehicle.steer
	vehicle.step(delta, turn, gas, brake, reverse, digital, keyboard_throttle)
	kart.motion.step(vehicle, delta)
	notice_for = maxf(0.0, notice_for - delta)
	_tick_timing(delta, _previous_p)

func _tick_timing(delta: float, previous: Vector2) -> void:
	var tick_start := elapsed
	elapsed += delta
	if lap_running and lap_valid:
		var on_track := 0
		for surface in vehicle.wheel_surfaces:
			if surface <= 1:
				on_track += 1
		if on_track == 0 or vehicle.hit > 0.54:
			_invalidate_lap()
			_announce("超出赛道边界 · 本圈无效", 3.3)
	if lap_running and next_gate < Track.GATE_COUNT:
		var gate_fraction := track.crossed_gate(next_gate, previous, vehicle.p)
		if gate_fraction >= 0.0:
			if next_gate % 3 == 0:
				var at := tick_start + gate_fraction * delta
				splits[current_sector] = at - lap_elapsed_at_sector
				lap_elapsed_at_sector = at
				current_sector += 1
			next_gate += 1
	var line := track.crossed_gate(0, previous, vehicle.p)
	if line >= 0.0:
		var p := previous.lerp(vehicle.p, line)
		var chassis := vehicle.previous_chassis.lerp(vehicle.chassis, line)
		var heading := lerp_angle(_previous_heading, vehicle.heading, line)
		_cross_finish(tick_start + line * delta, Vector3(p.x, chassis.x, p.y),
			Vector3(heading, atan(chassis.y), atan(chassis.z)), lerpf(_previous_steer, vehicle.steer, line))
	if lap_running:
		lap_elapsed = elapsed - _lap_origin
		if lap_valid:
			lap_delta.update(vehicle.progress.x / track.length, lap_elapsed)
			if timed_mode:
				var chassis := vehicle.chassis
				ghost.sample(lap_elapsed, Vector3(vehicle.p.x, chassis.x, vehicle.p.y),
					Vector3(vehicle.heading, atan(chassis.y), atan(chassis.z)), vehicle.steer)

func _cross_finish(at: float, position_at: Vector3, angles: Vector3, steer: float) -> void:
	if lap_running:
		var time := at - _lap_origin
		if next_gate == Track.GATE_COUNT and lap_valid:
			var gap := ""
			if not lap_delta.reference.is_empty():
				gap = "   Δ " + dashboard.format_delta(time - lap_delta.reference[-1])
			var new_reference := lap_delta.finish_valid_lap(time)
			var new_best := best < 0.0 or time < best
			if new_best:
				best = time
			var message := ("个人最佳  " if new_best else "上圈  ") + dashboard.format_time(time) + gap
			if timed_mode:
				var pair := _pair_key(track.layout, vehicle.model)
				if time < _pair_bests.get(pair, INF):
					_pair_bests[pair] = time
					message = "组合最快  " + dashboard.format_time(time) + gap
				var new_replay := ghost.finish_lap(time, position_at, angles, steer)
				if new_replay:
					records.set_value("ghost", pair, {"time": ghost.replay_time, "frames": ghost.replay})
				if new_best or new_reference:
					var key := _record_key()
					records.set_value("time_trial", key, best)
					records.set_value("delta_reference", key, lap_delta.reference)
				if _records_dirty or new_best or new_reference or new_replay:
					_records_dirty = _save_times() != OK
					if _records_dirty:
						message += " · 保存失败"
			_announce(message, 4.0)
		else:
			_announce("上圈无效", 3.0)
	else:
		_announce("计时开始", 2.1)
	lap_number += 1
	_lap_origin = at
	lap_delta.start_lap()
	if timed_mode:
		ghost.start_lap(position_at, angles, steer)
	lap_elapsed_at_sector = at
	lap_running = true
	lap_valid = true
	next_gate = 1
	current_sector = 0
	splits.fill(-1.0)

func _save_times() -> Error:
	var path := ProjectSettings.globalize_path(_records_path)
	var temporary := "%s.%d.tmp" % [path, OS.get_process_id()]
	var result := records.save(temporary)
	if result == OK:
		result = DirAccess.rename_absolute(temporary, path)
	if result != OK and FileAccess.file_exists(temporary):
		DirAccess.remove_absolute(temporary)
	return result

func _process(delta: float) -> void:
	_scene_time += delta
	var speed := vehicle.velocity.length()
	if state != PAUSED:
		var frac := Engine.get_physics_interpolation_fraction()
		if state == RUNNING:
			var p := _previous_p.lerp(vehicle.p, frac)
			var rack := lerpf(_previous_steer, vehicle.steer, frac)
			kart.pose(vehicle, p, lerp_angle(_previous_heading, vehicle.heading, frac), frac, rack)
		elif inspection.active:
			inspection.advance(delta)
			kart.pose(vehicle, vehicle.p, vehicle.heading, 1.0, inspection.steer)
		else:
			kart.pose(vehicle, vehicle.p, vehicle.heading, 1.0)
		_update_camera(delta, speed)
		if state == RUNNING and timed_mode and lap_running and ghost_enabled and ghost.replay_time > 0.0:
			ghost.prepare_visual(kart)
			var time := lap_elapsed - (1.0 - frac) * get_physics_process_delta_time()
			ghost.play_at(time, camera.global_position)
		venue.scenery.advance(delta)
		venue.rain.global_position = camera.global_position + Vector3.UP * 5.0
	_update_audio(delta, speed)
	dashboard.queue_redraw()

func _update_camera(delta: float, speed: float) -> void:
	if inspection.active:
		inspection.position_camera(camera, _menu_light, kart.body)
		return
	if onboard and state != MENU:
		camera.global_transform = kart.eye.global_transform
		var look := Input.get_axis("look_right", "look_left")
		_look_yaw = lerpf(_look_yaw, look * deg_to_rad(65.0), 1.0 - exp(-delta * 12.0))
		camera.rotate_y(_look_yaw)
		camera.position.y += vehicle.hit * .025 * sin(_scene_time * 39.0) * minf(speed / 8.0, 1.0)
		camera.fov = 75.0
		_camera_cut = false
		return
	var forward := -kart.basis.z
	var right := kart.basis.x
	var p := kart.position
	var camera_at: Vector3
	var aim: Vector3
	var field: float
	if state == MENU:
		var drift := sin(_scene_time * 0.18)
		camera_at = p + forward * (3.84 + drift * 0.15) + right * (3.28 - drift * 0.14) + Vector3.UP * 0.98
		var across := Vector3.UP.cross(camera_at - p).normalized()
		aim = p - across * 0.30 + Vector3.UP * 0.20
		# Fit the vehicle between the settings and timing panels on narrow windows.
		var aspect := get_viewport().get_visible_rect().size.aspect()
		field = rad_to_deg(2.0 * atan(tan(deg_to_rad(23.9)) * maxf(1.0, 1.6 / aspect)))
		_menu_light.position = p + (camera_at - p).normalized() * 1.6 + Vector3.UP * 1.4
	else:
		camera_at = p - forward * 3.65 + Vector3.UP * 1.55
		aim = p + forward * 3.6 + Vector3.UP * 0.43
		field = 67.0
	camera_at.y += vehicle.hit * 0.025 * sin(_scene_time * 39.0) * minf(speed / 8.0, 1.0)
	var target := Transform3D(Basis.IDENTITY, camera_at).looking_at(aim)
	if _camera_cut:
		camera.global_transform = target
		camera.fov = field
		_camera_cut = false
	else:
		# Follow the rendered kart's translation exactly while easing around turns.
		if state == RUNNING:
			camera.global_position += p - _camera_anchor
		var response := 17.0 if state == RUNNING else 4.0
		camera.global_transform = camera.global_transform.interpolate_with(target, 1.0 - exp(-delta * response))
		camera.fov = lerpf(camera.fov, field, 1.0 - exp(-delta * 6.0))
	_camera_anchor = p

func _update_audio(delta: float, speed: float) -> void:
	if engine.stream == null:
		return
	if state != RUNNING:
		for player in [engine, scrub, rumble]:
			if player.playing:
				player.stop()
				player.volume_db = -65.0
		return
	if not engine.playing:
		for player in [engine, scrub, rumble]:
			player.play()
	var load := vehicle.throttle * vehicle.drive_limit
	var engine_level := -28.6 + 5.0 * load + 12.0 * smoothstep(vehicle.idle_rpm, vehicle.redline, vehicle.rpm)
	var slip := vehicle.tyre_scrub * smoothstep(1.0, 9.0, speed)
	var lockup := vehicle.brake_lock()
	var rough := vehicle.curb * 0.25 + kart.motion.kerb_sound * .84
	for surface in vehicle.wheel_surfaces:
		if surface >= 2:
			rough += 0.17
	var response := 1.0 - exp(-delta * 15.0)
	engine.volume_db = lerpf(engine.volume_db, engine_level, response)
	scrub.volume_db = lerpf(scrub.volume_db, lerpf(-65.0, -21.0, slip), response)
	var rolling_gain := lerpf(db_to_linear(-65.0), db_to_linear(-28.0), smoothstep(0.0, 32.0, speed))
	var rough_level := lerpf(-65.0, -18.0, clampf(rough * speed / 14.0, 0.0, 1.0))
	rumble.volume_db = lerpf(rumble.volume_db, maxf(linear_to_db(rolling_gain), rough_level), response)
	engine.pitch_scale = clampf(vehicle.rpm / 6000.0, 0.35, 2.4)
	scrub.pitch_scale = lerpf(.93, 1.15, smoothstep(2.0, 24.0, speed)) - .23 * lockup
	rumble.pitch_scale = lerpf(0.7, 1.9, smoothstep(0.0, 28.0, speed))
