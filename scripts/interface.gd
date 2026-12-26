extends Control

const Track = preload("res://scripts/track.gd")
const KartPhysics = preload("res://scripts/kart_physics.gd")
const KartSetup = preload("res://scripts/kart_setup.gd")
const Inspection = preload("res://scripts/kart/inspection.gd")
const LapGhost = preload("res://scripts/lap_ghost.gd")
const Typeface = preload("res://scripts/typeface.gd")
const INK := Color("#171d1e")
const PAPER := Color("#f4f2e5")
const ACCENT := Color("#ebfb70")
const MUTED := Color("#b9c1bb")
const HAIR := Color(0.85, 0.90, 0.84, 0.22)
const DESIGN_SIZE := Vector2(1440, 900)
const FULLSCREEN_POSITION := Vector2(1230, 36)
const MENU_LAYOUTS := [Track.Layout.WILLOW_BEND, Track.Layout.PINE_RIDGE, Track.Layout.LONATO, Track.Layout.GENK]
const MENU_MODELS := [KartPhysics.Model.CLUB_70, KartPhysics.Model.CLUB_125]

var game
var touch := preload("res://scripts/touch_drive.gd").new()
var touchscreen := false
var track: Track
var map := PackedVector2Array()
var map_start := Vector2.ZERO
var map_extent := Vector2.ONE
var bold := Typeface.face(["Avenir Next", "PingFang SC", "Arial"], 700)
var regular := Typeface.face(["Avenir Next", "PingFang SC", "Arial"])
var display := Typeface.face(["Avenir Next Condensed", "Arial Narrow", "Arial"], 900, true, true)
var mono := Typeface.face(["Menlo", "DejaVu Sans Mono", "Monospace"], 500)
var menu_nodes := Control.new()
var setup_nodes := Control.new()
var pause_nodes := Control.new()
var condition_nodes := Control.new()
var view_nodes := Control.new()
var cockpit_button: Button
var chase_button: Button
var ghost_button: Button
var mode_buttons: Array[Button] = []
var track_buttons: Array[Button] = []
var kart_buttons: Array[Button] = []
var weather_buttons: Array[Button] = []
var grip_slider: HSlider
var wind_slider: HSlider
var direction_slider: HSlider
var start_button: Button
var continue_button: Button
var fullscreen_button: Button
var layout_growth := Vector2.ZERO
var tuning_open := false
var tuning_nodes := Control.new()
var menu_tuning: Button
var pause_tuning: Button
var inspect_button: Button
var inspection_nodes := Control.new()
var inspection_buttons: Array[Button] = []
var inspection_back: Button
var brake_assist_button: Button
var preset_buttons: Array[Button] = []
var tune_sliders: Dictionary[String, HSlider] = {}
var draft := KartSetup.new()

func configure(controller, layout: Track) -> void:
	game = controller
	set_track(layout)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(menu_nodes)
	menu_nodes.add_child(setup_nodes)
	add_child(pause_nodes)
	add_child(condition_nodes)
	add_child(view_nodes)
	add_child(tuning_nodes)
	add_child(inspection_nodes)
	var views := ButtonGroup.new()
	cockpit_button = _button(view_nodes, "第一人称", Rect2(0, 0, 111, 36), game.set_first_person.bind(true), true)
	chase_button = _button(view_nodes, "追尾视角", Rect2(118, 0, 111, 36), game.set_first_person.bind(false), true)
	cockpit_button.button_group = views
	chase_button.button_group = views
	ghost_button = _button(view_nodes, "", Rect2(236, 0, 111, 36), game.toggle_ghost, true)
	mode_buttons.append(_button(menu_nodes, "计时赛", Rect2(66, 521, 111, 36), func(): game.set_mode(true), true))
	mode_buttons.append(_button(menu_nodes, "自由练习", Rect2(184, 521, 111, 36), func(): game.set_mode(false), true))
	for id: Track.Layout in MENU_LAYOUTS:
		var i := track_buttons.size()
		track_buttons.append(_button(setup_nodes, Track.LAYOUT_NAMES[id],
			Rect2(18 + (i % 2) * 166, 40 + (i / 2) * 42, 158, 35),
			func(): game.select_setup(id, game.vehicle.model), true))
	for id: KartPhysics.Model in MENU_MODELS:
		kart_buttons.append(_button(setup_nodes, KartPhysics.MODEL_NAMES[id],
			Rect2(18 + kart_buttons.size() * 166, 158, 158, 35),
			func(): game.select_setup(game.track.layout, id), true))
	for i in game.WEATHER_NAMES.size():
		weather_buttons.append(_button(condition_nodes, game.WEATHER_NAMES[i], Rect2(i * 68, 23, 62, 34),
			func(): game.set_conditions(i, game.grip_percent, game.wind_speed, game.wind_from), true))
	grip_slider = _slider(Vector2(306, 23), game.MIN_GRIP, game.MAX_GRIP,
		func(v): game.set_conditions(game.weather_index, roundi(v), game.wind_speed, game.wind_from))
	wind_slider = _slider(Vector2(0, 94), 0, game.MAX_WIND,
		func(v): game.set_conditions(game.weather_index, game.grip_percent, roundi(v), game.wind_from))
	direction_slider = _slider(Vector2(306, 94), 0, game.WIND_FROM.size() - 1,
		func(v): game.set_conditions(game.weather_index, game.grip_percent, game.wind_speed, roundi(v)))
	direction_slider.tick_count = game.WIND_FROM.size()
	start_button = _button(menu_nodes, "进入赛道     ↗", Rect2(66, 729, 235, 52), game.start_session)
	menu_tuning = _button(menu_nodes, "", Rect2(386, 729, 234, 52), open_tuning, true)
	menu_tuning.toggle_mode = false
	inspect_button = _button(menu_nodes, "C     查看赛车", Rect2(0, 586, 167, 40), game.inspect_kart.bind(Inspection.View.BODY), true)
	inspect_button.toggle_mode = false
	for i in Inspection.TITLES.size():
		inspection_buttons.append(_button(inspection_nodes, "%d     %s" % [i+1, Inspection.TITLES[i]],
			Rect2(66 + i * 161, 0, 151, 45), game.inspect_kart.bind(i), true))
	inspection_back = _button(inspection_nodes, "返回    Esc", Rect2(0, 35, 148, 40), game.inspect_kart.bind(Inspection.View.CLOSED), true)
	inspection_back.toggle_mode = false
	fullscreen_button = _button(menu_nodes, "", Rect2(FULLSCREEN_POSITION, Vector2(144, 34)), game.toggle_fullscreen, true)
	fullscreen_button.toggle_mode = false
	pause_tuning = _button(pause_nodes, "", Rect2(442, 425, 554, 44), open_tuning, true)
	continue_button = _button(pause_nodes, "继续驾驶", Rect2(553, 517, 334, 50), game.toggle_pause)
	_button(pause_nodes, "重新开始", Rect2(553, 579, 162, 44), game.start_session, true)
	_button(pause_nodes, "返回主菜单", Rect2(725, 579, 162, 44), game.show_menu, true)
	add_child(touch)
	touch.configure(game)
	touchscreen = DisplayServer.is_touchscreen_available()
	_setup_tuning()
	resized.connect(_layout)
	_layout()
	refresh()

func set_track(layout: Track) -> void:
	track = layout
	map.clear()
	map_start = track.bounds.position
	map_extent = track.bounds.size
	for i in track.points.size():
		if i % 2 == 0:
			map.append((track.points[i] - map_start) / map_extent)
	map.append(map[0])

func _layout() -> void:
	layout_growth = (size - DESIGN_SIZE).max(Vector2.ZERO)
	menu_nodes.position = Vector2(0, layout_growth.y * 0.5)
	setup_nodes.position = Vector2(1014, 119) + Vector2(layout_growth.x, 0)
	pause_nodes.position = layout_growth * 0.5
	tuning_nodes.position = (size - Vector2(680, 644)) * 0.5
	inspect_button.position.x = 696 + layout_growth.x * .5
	inspection_back.position.x = size.x - 214
	for button in inspection_buttons:
		button.position.y = size.y - 89
	_position_settings()
	fullscreen_button.position = FULLSCREEN_POSITION + Vector2(layout_growth.x, -menu_nodes.position.y)
	queue_redraw()

func refresh() -> void:
	touch.visible = touchscreen and game.state == game.RUNNING
	if not touch.visible:
		touch.clear()
	if game.state == game.RUNNING:
		tuning_open = false
	tuning_nodes.visible = tuning_open
	inspection_nodes.visible = game.inspection.active
	for i in inspection_buttons.size():
		inspection_buttons[i].set_pressed_no_signal(game.inspection.view == i)
	menu_nodes.visible = game.state == game.MENU and not tuning_open and not inspection_nodes.visible
	pause_nodes.visible = game.state == game.PAUSED and not tuning_open
	menu_tuning.text = "T    赛车调校    /    " + game.vehicle.setup.label()
	pause_tuning.text = "T    赛车调校    /    " + game.vehicle.setup.label()
	condition_nodes.visible = menu_nodes.visible or pause_nodes.visible
	view_nodes.visible = condition_nodes.visible
	_position_settings()
	cockpit_button.set_pressed_no_signal(game.onboard)
	chase_button.set_pressed_no_signal(not game.onboard)
	ghost_button.visible = game.timed_mode
	ghost_button.text = "幽灵车 开" if game.ghost_enabled else "幽灵车 关"
	ghost_button.set_pressed_no_signal(game.ghost_enabled)
	fullscreen_button.text = "F11   窗口模式" if game.is_fullscreen() else "F11   全屏"
	for i in mode_buttons.size():
		mode_buttons[i].set_pressed_no_signal(game.timed_mode == (i == 0))
	for i in MENU_LAYOUTS.size():
		track_buttons[i].set_pressed_no_signal(track.layout == MENU_LAYOUTS[i])
	for i in MENU_MODELS.size():
		kart_buttons[i].set_pressed_no_signal(game.vehicle.model == MENU_MODELS[i])
	for i in weather_buttons.size():
		weather_buttons[i].set_pressed_no_signal(game.weather_index == i)
	grip_slider.set_value_no_signal(game.grip_percent)
	wind_slider.set_value_no_signal(game.wind_speed)
	direction_slider.set_value_no_signal(game.wind_from)
	queue_redraw()

func _setup_tuning() -> void:
	brake_assist_button = _button(tuning_nodes, "", Rect2(461, 57, 180, 43), _toggle_brake_assist, true)
	for preset: String in KartSetup.PRESETS:
		var rect := Rect2(39 + preset_buttons.size() * 153, 145, 142, 42)
		preset_buttons.append(_button(tuning_nodes, preset, rect, _preset.bind(preset), true))
	for field: String in KartSetup.LIMITS:
		var bounds: Vector2i = KartSetup.LIMITS[field]
		var slider := _slider(Vector2(39, 242 + tune_sliders.size() * 100), bounds.x, bounds.y,
			_edit_tune.bind(field), tuning_nodes)
		slider.size.x = 265
		slider.step = KartSetup.STEPS[field]
		slider.tick_count = 1 + roundi((bounds.y - bounds.x) / slider.step)
		tune_sliders[field] = slider
	var back := _button(tuning_nodes, "取消   Esc", Rect2(39, 554, 183, 53), close_tuning, true)
	back.toggle_mode = false
	_button(tuning_nodes, "应用调校", Rect2(401, 554, 240, 53), close_tuning.bind(true))

func open_tuning() -> void:
	if game.state == game.RUNNING or game.inspection.active:
		return
	draft = KartSetup.new(game.vehicle.setup.values())
	tuning_open = true
	refresh()
	_refresh_draft()
	tune_sliders["gearing"].grab_focus()

func _preset(preset: String) -> void:
	var assist := draft.brake_assist
	draft = KartSetup.new(KartSetup.PRESETS[preset])
	draft.brake_assist = assist
	_refresh_draft()

func _toggle_brake_assist() -> void:
	draft.brake_assist = not draft.brake_assist
	_refresh_draft()

func _edit_tune(value: float, field: String) -> void:
	draft.set(field, roundi(value))
	_refresh_draft()

func _refresh_draft() -> void:
	brake_assist_button.text = "制动辅助    开" if draft.brake_assist else "制动辅助    关"
	brake_assist_button.set_pressed_no_signal(draft.brake_assist)
	var current := draft.label()
	for button in preset_buttons:
		button.set_pressed_no_signal(button.text == current)
	for field in tune_sliders:
		tune_sliders[field].set_value_no_signal(draft.get(field))
	queue_redraw()

func close_tuning(apply_changes := false) -> void:
	if apply_changes:
		game.set_tuning(draft)
	tuning_open = false
	refresh()
	if game.state == game.PAUSED:
		continue_button.grab_focus()
	else:
		get_viewport().gui_release_focus()

func _position_settings() -> void:
	condition_nodes.position = menu_nodes.position + Vector2(66, 573) if menu_nodes.visible else pause_nodes.position + Vector2(442, 274)
	view_nodes.position = menu_nodes.position + Vector2(372, 521) if menu_nodes.visible else pause_nodes.position + Vector2(767, 200)
	ghost_button.position.x = 236 if menu_nodes.visible else -125

func _slider(at: Vector2, low: int, high: int, action: Callable, parent := condition_nodes) -> HSlider:
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 1
	slider.position = at
	slider.size = Vector2(248, 34)
	var rail := _style(Color("#45504f"), Color("#45504f"))
	rail.set_content_margin(SIDE_TOP, 3)
	rail.set_content_margin(SIDE_BOTTOM, 3)
	slider.add_theme_stylebox_override("slider", rail)
	slider.add_theme_stylebox_override("grabber_area", _style(ACCENT, ACCENT))
	slider.add_theme_stylebox_override("grabber_area_highlight", _style(ACCENT, ACCENT))
	slider.value_changed.connect(action)
	parent.add_child(slider)
	return slider

func _button(parent: Control, caption: String, bounds: Rect2, action: Callable, choice := false) -> Button:
	var button := Button.new()
	button.position = bounds.position
	button.size = bounds.size
	button.text = caption
	button.toggle_mode = choice and parent != pause_nodes
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", bold)
	button.add_theme_font_size_override("font_size", 15 if choice else 19)
	var flat := Color(0.035, 0.053, 0.053, 0.69)
	button.add_theme_stylebox_override("normal", _style(flat if choice else ACCENT, HAIR))
	button.add_theme_stylebox_override("pressed", _style(ACCENT, ACCENT))
	button.add_theme_stylebox_override("hover", _style(Color("#363e36") if choice else Color("#f6ffab"), ACCENT))
	button.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, ACCENT, 2))
	button.add_theme_color_override("font_color", PAPER if choice else INK)
	button.add_theme_color_override("font_pressed_color", INK)
	button.add_theme_color_override("font_hover_color", ACCENT if choice else INK)
	button.add_theme_color_override("font_hover_pressed_color", INK)
	button.add_theme_color_override("font_focus_color", PAPER if choice else INK)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _style(fill: Color, border: Color, thickness := 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(thickness)
	style.set_corner_radius_all(3)
	return style

func _draw() -> void:
	if not is_instance_valid(game):
		return
	if inspection_nodes.visible:
		_inspection()
		return
	if tuning_open:
		_tuning()
		return
	if game.state == 0:
		_menu()
	else:
		_hud()
		if game.state == 2:
			_pause()
	if condition_nodes.visible:
		draw_set_transform(view_nodes.position)
		_txt("驾驶视角", Vector2(1, -14), 13, MUTED, bold)
		draw_set_transform(condition_nodes.position)
		if menu_nodes.visible:
			_panel(Rect2(-14, -9, 583, 147), 0.87)
		_txt("天气", Vector2(0, 14), 15, PAPER, bold)
		_txt("赛道抓地力", Vector2(306, 14), 15, PAPER, bold)
		_right("%d%%" % game.grip_percent, Vector2(554, 14), 16, ACCENT, mono)
		_txt("风速", Vector2(0, 85), 15, PAPER, bold)
		_right("%d m/s" % game.wind_speed, Vector2(248, 85), 16, ACCENT, mono)
		_txt("来风方向", Vector2(306, 85), 15, PAPER, bold)
		_right(game.WIND_FROM[game.wind_from] + "风", Vector2(554, 85), 15, ACCENT, bold)
		draw_set_transform(Vector2.ZERO)

func _txt(value: String, at: Vector2, font_size: int, tint := PAPER, typeface: Font = null) -> void:
	draw_string(regular if typeface == null else typeface, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint)

func _right(value: String, at: Vector2, font_size: int, tint := PAPER, typeface: Font = null) -> void:
	var face := regular if typeface == null else typeface
	var width := face.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	_txt(value, at - Vector2(width, 0), font_size, tint, face)

func _driving_hint(value: String, x: float, right_aligned := false) -> void:
	var at := Vector2(x, 869)
	if right_aligned:
		at.x -= bold.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	draw_string_outline(bold, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3, Color(.035,.043,.05,.84))
	_txt(value, at, 13, PAPER, bold)

func _panel(bounds: Rect2, opacity := 0.87) -> void:
	draw_style_box(_style(Color(0.047, 0.062, 0.063, opacity), HAIR), bounds)

func _fade(from: Vector2, area: Vector2, a: Color, b: Color, vertical := false) -> void:
	var rect := PackedVector2Array([from, from + Vector2(area.x, 0), from + area, from + Vector2(0, area.y)])
	var palette := PackedColorArray([a, a, b, b] if vertical else [a, b, b, a])
	draw_polygon(rect, palette)

func _brand(at: Vector2, font_size: int) -> void:
	draw_rect(Rect2(at, Vector2(34, 34)), ACCENT)
	draw_colored_polygon(PackedVector2Array([at + Vector2(7, 25), at + Vector2(19, 8), at + Vector2(26, 8),
		at + Vector2(27, 25), at + Vector2(22, 25), at + Vector2(22, 14), at + Vector2(14, 25)]), INK)
	_txt("APEX MOTORSPORT", at + Vector2(46, 23), font_size, PAPER, bold)

func _inspection() -> void:
	var shadow := Color(.026, .039, .044, .89)
	var clear := Color(.026, .039, .044, 0)
	_fade(Vector2.ZERO, Vector2(size.x, 163), shadow, clear, true)
	_fade(Vector2(0, size.y - 162), Vector2(size.x, 162), clear, shadow, true)
	_brand(Vector2(66, 38), 17)
	draw_line(Vector2(303, 39), Vector2(303, 71), HAIR)
	_txt("#" + game.kart.number_plate, Vector2(334, 63), 23, ACCENT, mono)
	_txt(game.vehicle.title.to_upper(), Vector2(404, 63), 24, PAPER, display)
	var hint := "拖动旋转" if game.inspection.view != Inspection.View.COCKPIT else "横拖转向    竖拖调整视线"
	_right(hint + "      /      滚轮缩放      /      A  D  转向      /      R  复位", Vector2(size.x - 66, size.y - 61), 16, PAPER, bold)

func _menu() -> void:
	_fade(Vector2.ZERO, Vector2(990, size.y), Color(0.032, 0.048, 0.049, 0.97), Color(0.034, 0.049, 0.047, 0.0))
	_fade(Vector2.ZERO, Vector2(size.x, 158), Color(0.032, 0.048, 0.049, 0.66), Color(0.032, 0.048, 0.049, 0.0), true)
	_fade(Vector2(0, size.y - 245), Vector2(size.x, 245), Color(0.032, 0.048, 0.049, 0.0), Color(0.032, 0.048, 0.049, 0.95), true)
	_brand(Vector2(66, 36), 17)
	_right(("浏览器版" if OS.has_feature("web") else "离线模拟器") + "   /   " + game.vehicle.title.to_upper(), Vector2(size.x - 232, 57), 14, PAPER, bold)
	draw_line(Vector2(66, 92), Vector2(size.x - 66, 92), HAIR)

	draw_set_transform(menu_nodes.position)
	_txt(track.english_name + " CIRCUIT", Vector2(69, 165), 17, ACCENT, bold)
	if OS.has_feature("web"):
		# Transform each whole line so the advance widths follow the condensed glyphs.
		for line in ["APEX", "KARTING"]:
			var anchor := Vector2(58, 282 if line == "APEX" else 394)
			draw_set_transform_matrix(Transform2D(Vector2(.77,0), Vector2(-.16,1), menu_nodes.position + anchor))
			_txt(line, Vector2.ZERO, 139, PAPER, display)
		draw_set_transform(menu_nodes.position)
	else:
		_txt("APEX", Vector2(58, 282), 146, PAPER, display)
		_txt("KARTING", Vector2(58, 394), 146, PAPER, display)
	_txt("%s   /   %s" % [track.title, "Club 70  四冲程基础卡丁车" if game.vehicle.model == KartPhysics.Model.CLUB_70 else "Club 125  二冲程运动卡丁车"], Vector2(67, 449), 19, PAPER)
	_txt("驾驶模式", Vector2(67, 507), 13, MUTED, bold)
	_txt("ENTER", Vector2(322, 762), 13, MUTED, mono)

	draw_set_transform(menu_nodes.position + setup_nodes.position)
	_panel(Rect2(0, 0, 360, 210), 0.92)
	_txt("选择赛道", Vector2(18, 27), 15, PAPER, bold)
	_right("%02d  /  %02d" % [MENU_LAYOUTS.find(track.layout) + 1, MENU_LAYOUTS.size()], Vector2(342, 26), 13, MUTED, mono)
	_txt("选择车型", Vector2(18, 145), 15, PAPER, bold)
	var speed_estimate: float = game.vehicle.stock_speed_kph * 100.0 / game.vehicle.setup.gearing
	_right("平路极速约 %.1f km/h" % speed_estimate, Vector2(342, 145), 13, MUTED)
	draw_set_transform(Vector2(layout_growth.x, menu_nodes.position.y))
	_menu_map()
	_lap_board()
	draw_set_transform(layout_growth)
	_right("键盘及手柄", Vector2(1374, 849), 14, MUTED)
	draw_set_transform(Vector2(0, layout_growth.y))
	draw_line(Vector2(66, 806), Vector2(size.x - 66, 806), HAIR)
	_txt("W / S", Vector2(67, 849), 15, ACCENT, mono)
	_txt("油门 / 制动", Vector2(129, 849), 15, PAPER)
	_txt("A / D", Vector2(256, 849), 15, ACCENT, mono)
	_txt("转向", Vector2(320, 849), 15, PAPER)
	_txt("V", Vector2(403, 849), 15, ACCENT, mono)
	_txt("视角", Vector2(427, 849), 15, PAPER)
	_txt("R", Vector2(507, 849), 15, ACCENT, mono)
	_txt("救援", Vector2(531, 849), 15, PAPER)
	_txt("SHIFT + W", Vector2(615, 849), 15, ACCENT, mono)
	_txt("半油门", Vector2(711, 849), 15, PAPER)
	_txt("SHIFT + S", Vector2(812, 849), 15, ACCENT, mono)
	_txt("半制动", Vector2(908, 849), 15, PAPER)
	draw_set_transform(Vector2.ZERO)

func _lap_board() -> void:
	_panel(Rect2(1014, 550, 360, 231), 0.92)
	draw_rect(Rect2(1032, 574, 15, 2), ACCENT)
	_txt("圈速榜", Vector2(1056, 582), 19, PAPER, bold)
	_right("计时赛", Vector2(1356, 581), 14, MUTED)
	_txt("赛道", Vector2(1032, 610), 14, MUTED, bold)
	for column in MENU_MODELS.size():
		_right(KartPhysics.MODEL_NAMES[MENU_MODELS[column]], Vector2(1248 + column * 108, 610), 15, MUTED, bold)
	draw_line(Vector2(1032, 619), Vector2(1356, 619), HAIR)
	for row in MENU_LAYOUTS.size():
		var layout: Track.Layout = MENU_LAYOUTS[row]
		var y := 643 + row * 27
		_txt(Track.LAYOUT_NAMES[layout], Vector2(1032, y), 15, PAPER, bold)
		for column in MENU_MODELS.size():
			var model: KartPhysics.Model = MENU_MODELS[column]
			var x := 1248 + column * 108
			var selected: bool = track.layout == layout and game.vehicle.model == model
			if selected:
				draw_rect(Rect2(x - 96, y - 18, 103, 25), Color(ACCENT, 0.10))
			var time: float = game.best_lap(layout, model)
			var tint := ACCENT if selected else (PAPER if time > 0.0 else MUTED)
			_right(format_time(time) if time > 0.0 else "—", Vector2(x, y), 16, tint, mono)
	draw_line(Vector2(1032, 737), Vector2(1356, 737), HAIR)
	_txt("当前组合幽灵圈速", Vector2(1032, 765), 14, MUTED)
	if game.ghost.replay_time > 0.0:
		_right(format_time(game.ghost.replay_time), Vector2(1356, 765), 15, LapGhost.TINT, mono)
	else:
		_right("待录制", Vector2(1356, 765), 14, MUTED)

func _menu_map() -> void:
	_panel(Rect2(1014, 342, 360, 195), 0.91)
	_txt(track.title, Vector2(1032, 372), 19, PAPER, bold)
	var info := track.region
	if track.layout == Track.Layout.WILLOW_BEND and game.vehicle.model == KartPhysics.Model.CLUB_70 and game.vehicle.setup.label() == "标准":
		info = "干地参考  0:50   /   原创"
	_right(info, Vector2(1356, 371), 14, MUTED)
	if not track.flag.is_empty():
		for i in 3:
			draw_rect(Rect2(1271 + i * 9, 359, 9, 15), track.flag[i])
	_draw_map(Rect2(1044, 386, 300, 103), false)
	draw_line(Vector2(1032, 501), Vector2(1356, 501), HAIR)
	_txt("全长  %d m" % roundi(track.length), Vector2(1032, 524), 14, ACCENT, bold)
	_right("路宽  %.1f m" % (track.half_width * 2.0), Vector2(1356, 524), 14, MUTED)

func _draw_map(bounds: Rect2, show_kart: bool) -> void:
	var scale_value := minf(bounds.size.x / map_extent.x, bounds.size.y / map_extent.y)
	var fitted_size := map_extent * scale_value
	bounds = Rect2(bounds.get_center() - fitted_size * 0.5, fitted_size)
	var scaled := PackedVector2Array()
	for point in map:
		scaled.append(bounds.position + point * bounds.size)
	draw_polyline(scaled, Color("#6d776e"), 6.0, true)
	draw_polyline(scaled, PAPER, 1.6, true)
	for gate in [3, 6]:
		var p := (track.points[track.gates[gate]] - map_start) / map_extent
		var marker := bounds.position + p * bounds.size
		draw_circle(marker, 3.3, INK, true, -1, true)
		draw_circle(marker, 2.0, LapGhost.TINT, true, -1, true)
	var direction := track.tangents[0]
	var normal := track.right(direction)
	var line := scaled[0]
	draw_line(line - normal * 5, line + normal * 5, INK, 5.0, true)
	draw_line(line - normal * 4, line + normal * 4, ACCENT, 3.0, true)
	if not show_kart:
		draw_colored_polygon(PackedVector2Array([line + direction * 12, line + direction * 5 + normal * 3.5,
			line + direction * 5 - normal * 3.5]), ACCENT)
	if show_kart:
		if game.ghost.visible:
			var at: Vector3 = game.ghost.position
			var ghost_point := (Vector2(at.x, at.z) - map_start) / map_extent
			draw_circle(bounds.position + ghost_point * bounds.size, 4.5, INK)
			draw_circle(bounds.position + ghost_point * bounds.size, 3.0, LapGhost.TINT)
		var p: Vector2 = (game.vehicle.p - map_start) / map_extent
		var at := bounds.position + p * bounds.size
		var facing: Vector2 = game.vehicle.forward()
		var across := track.right(facing)
		draw_circle(at, 6.2, INK, true, -1, true)
		draw_colored_polygon(PackedVector2Array([at + facing * 7.5, at - facing * 4 + across * 4,
			at - facing * 2, at - facing * 4 - across * 4]), Color("#ff8455"))

func _hud() -> void:
	var driving: KartPhysics = game.vehicle
	var speed := driving.velocity.length() * 3.6
	_panel(Rect2(32, 29, 304, 199))
	draw_rect(Rect2(32, 29, 3, 199), ACCENT if game.lap_valid else Color("#ff805e"))
	_txt("计时赛" if game.timed_mode else "自由练习", Vector2(53, 57), 13, MUTED, bold)
	_right("第 %02d 圈" % game.lap_number if game.lap_running else "出场圈", Vector2(315, 57), 13, PAPER)
	_txt(format_time(game.lap_elapsed) if game.lap_running else "--:--.---", Vector2(50, 110), 37, PAPER, mono)
	draw_line(Vector2(52, 128), Vector2(315, 128), HAIR)
	_txt("当前条件最佳" if game.timed_mode else "本次最佳", Vector2(53, 156), 13, MUTED)
	_txt(format_time(game.best), Vector2(145, 157), 15, ACCENT, mono)
	draw_line(Vector2(52, 172), Vector2(315, 172), HAIR)
	_txt("Δ 秒差", Vector2(53, 204), 15, PAPER, bold)
	var gap: float = game.lap_delta.live_delta() if game.lap_running and game.lap_valid else NAN
	if is_finite(gap):
		var tint := PAPER
		if absf(gap) >= 0.0005:
			tint = Color("#92ebaa") if gap < 0.0 else Color("#ff947a")
		_right(format_delta(gap), Vector2(315, 206), 23, tint, mono)
	else:
		var hint := "—"
		if game.lap_running and game.lap_valid and game.lap_delta.reference.is_empty():
			hint = "建立参考圈中"
		_right(hint, Vector2(315, 204), 14, MUTED)

	draw_set_transform(Vector2(layout_growth.x, 0))
	_panel(Rect2(1141, 29, 267, 79))
	_txt(track.title, Vector2(1160, 59), 15, PAPER, bold)
	_right(game.WEATHER_NAMES[game.weather_index], Vector2(1388, 59), 15, ACCENT, bold)
	_txt("抓地力 %d%%" % game.grip_percent, Vector2(1160, 88), 14, MUTED)
	var wind := "静风" if game.wind_speed == 0 else "%s风 %d m/s" % [game.WIND_FROM[game.wind_from], game.wind_speed]
	_right(wind, Vector2(1388, 88), 14, PAPER)

	draw_set_transform(Vector2(layout_growth.x * 0.5, 0))
	if game.lap_running:
		_panel(Rect2(571, 29, 298, 43), 0.75)
		for i in 3:
			var at := Vector2(587 + i * 96, 57)
			var active: bool = i == game.current_sector
			_txt("S%d" % (i + 1), at, 12, ACCENT if active else MUTED, mono)
			var split: float = game.splits[i]
			_txt("%.2f" % split if split >= 0.0 else "—", at + Vector2(29, 0), 13, PAPER, mono)
	if game.notice_for > 0.0:
		var notice_font := bold.get_string_size(game.notice, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		var width := maxf(240, notice_font + 45)
		_panel(Rect2(720 - width * 0.5, 90, width, 43))
		_txt(game.notice, Vector2(720 - notice_font * 0.5, 117), 17, ACCENT, bold)
	elif game.lap_running and not game.lap_valid:
		_panel(Rect2(626, 90, 188, 43), 0.76)
		_txt("本圈无效", Vector2(685, 117), 17, Color("#ff9c79"), bold)

	var lift := 235.0 if touch.visible else 0.0
	draw_set_transform(Vector2(0, layout_growth.y - lift))
	_panel(Rect2(32, 654, 182, 185), 0.78)
	_txt("赛道图", Vector2(47, 681), 12, MUTED, bold)
	_draw_map(Rect2(47, 696, 152, 123), true)
	var look_hint := "     Q / E  左右看" if game.onboard else ""
	if not touch.visible:
		_driving_hint("V  切换视角" + look_hint + "     R  救援     ESC  暂停     F11  全屏 / 窗口", 33)

	draw_set_transform(layout_growth - Vector2(0, lift))
	_tyre_status(driving, 749 if game.onboard else 644)
	if game.onboard:
		_panel(Rect2(1110, 762, 298, 77), 0.78)
		_txt("RPM", Vector2(1129, 786), 11, MUTED, mono)
		_txt("%05d" % int(driving.rpm), Vector2(1167, 786), 14, PAPER, mono)
		if driving.drive_limit < 0.98 and driving.throttle > 0.0:
			_right("防空转", Vector2(1388, 786), 12, ACCENT, bold)
		elif driving.velocity.dot(driving.forward()) < -0.3:
			_right("倒车", Vector2(1388, 786), 12, PAPER, bold)
	else:
		_speedometer(driving, speed)
	_pedal(1129, "油门", driving.throttle, ACCENT)
	_pedal(1267, "制动", driving.brake, Color("#fa7d5b"))
	if not touch.visible:
		_driving_hint("第一人称" if game.onboard else "追尾视角", 1408, true)
	draw_set_transform(Vector2.ZERO)

func _tyre_status(driving: KartPhysics, y: int) -> void:
	_panel(Rect2(1110, y - 36, 298, 39), 0.78)
	for axle in 2:
		var temp := (driving.tyres[axle * 2].temperature + driving.tyres[axle * 2 + 1].temperature) * 0.5
		var x := 1129 + axle * 98
		var tint := Color("#ff905e") if temp > 80.0 else (LapGhost.TINT if temp < 32.0 else PAPER)
		_txt("前胎" if axle == 0 else "后胎", Vector2(x, y - 11), 12, MUTED, bold)
		_txt("%d°C" % roundi(temp), Vector2(x + 34, y - 11), 14, tint, mono)
	if driving.brake_lock() > 0.4:
		_right("抱死", Vector2(1389, y - 11), 14, Color("#ff905e"), bold)
	elif driving.brake_modulation > 0.065:
		_right("防抱死", Vector2(1389, y - 11), 13, LapGhost.TINT, bold)
	else:
		_right(driving.setup.label(), Vector2(1389, y - 11), 13, ACCENT, bold)

func _speedometer(driving: KartPhysics, speed: float) -> void:
	_panel(Rect2(1110, 657, 298, 182))
	_txt("RPM", Vector2(1129, 684), 11, MUTED, mono)
	if driving.drive_limit < 0.98 and driving.throttle > 0.0:
		_txt("防空转", Vector2(1180, 684), 12, ACCENT, bold)
	_right("%05d" % int(driving.rpm), Vector2(1388, 684), 13, PAPER, mono)
	for i in 22:
		var lit := float(i + 1) / 22.0 < driving.rpm / driving.redline
		draw_rect(Rect2(1129 + i * 12, 694, 8, 7), (ACCENT if i < 18 else Color("#f77a51")) if lit else HAIR)
	_txt("%03d" % roundi(speed), Vector2(1126, 772), 73, PAPER, display)
	_txt("KM/H", Vector2(1264, 763), 12, MUTED, mono)
	draw_rect(Rect2(1344, 719, 43, 49), ACCENT)
	var gear := "R" if driving.velocity.dot(driving.forward()) < -0.3 else "1"
	_txt(gear, Vector2(1355, 754), 32, INK, mono)

func _pedal(x: int, title: String, amount: float, tint: Color) -> void:
	_txt(title, Vector2(x, 817), 12, MUTED, bold)
	draw_rect(Rect2(x + 35, 810, 84, 4), HAIR)
	draw_rect(Rect2(x + 35, 810, 84 * amount, 4), tint)

func _pause() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.028, 0.038, 0.04, 0.78))
	draw_set_transform(pause_nodes.position)
	_panel(Rect2(398, 120, 644, 643), 0.98)
	draw_rect(Rect2(398, 120, 644, 3), ACCENT)
	_txt(track.english_name + " CIRCUIT", Vector2(442, 168), 15, ACCENT, bold)
	_txt("已暂停", Vector2(439, 236), 55, PAPER, bold)
	if game.lap_running:
		_txt("更改环境或调校会使本圈无效" if game.lap_valid else "本圈无效 · 下一圈重新计时", Vector2(442, 495), 14, MUTED)
	_txt("手柄  左摇杆转向 · 右摇杆左右看 · LT 制动 · RT 油门", Vector2(553, 686), 14, MUTED)
	_txt("Y 救援 · X 视角 · B 倒车 · Start 暂停", Vector2(553, 709), 14, MUTED)
	draw_set_transform(Vector2.ZERO)

func _tuning() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.028, 0.038, 0.04, 0.76))
	draw_set_transform(tuning_nodes.position)
	_panel(Rect2(0, 0, 680, 644), 0.98)
	draw_rect(Rect2(0, 0, 680, 3), ACCENT)
	_txt(track.english_name + "   /   " + game.vehicle.title.to_upper(), Vector2(39, 44), 15, ACCENT, bold)
	_txt("赛车调校", Vector2(37, 98), 41, PAPER, bold)
	_txt(draft.label(), Vector2(223, 95), 18, ACCENT, bold)
	_txt("快速预设", Vector2(39, 133), 13, MUTED, bold)
	var ratio: float = game.vehicle.base_drive_ratio * draft.gearing / 100.0
	var limit_speed: float = game.vehicle.redline / ratio * TAU * KartPhysics.RADIUS * 0.06
	var labels := ["终传齿比", "后轴制动力", "主销后倾角"]
	var values := ["%.2f  /  %d%%" % [ratio, draft.gearing], "%d%%" % draft.brake, "%d°" % draft.caster]
	var details := ["齿比越大，加速越快，极速越低。", "制动力越强，后轮越容易抱死。", "后倾角越大，弯内后轮越容易抬起。"]
	var brake_note := "辅助开启，入弯时会自动减压。" if draft.brake_assist else "辅助关闭，入弯前请逐步松开制动。"
	var notes := ["理论限转车速  %.1f km/h" % limit_speed, brake_note, "小角度更平稳，大角度便于过急弯。"]
	for i in 3:
		var y := 232 + i * 100
		draw_line(Vector2(39, y - 28), Vector2(641, y - 28), HAIR)
		_txt(labels[i], Vector2(39, y), 17, PAPER, bold)
		_right(values[i], Vector2(304, y), 16, ACCENT, mono)
		_txt(details[i], Vector2(348, y + 2), 15, PAPER)
		_txt(notes[i], Vector2(348, y + 31), 14, MUTED)
	draw_line(Vector2(39, 504), Vector2(641, 504), HAIR)
	var changing_lap: bool = game.state == game.PAUSED and game.lap_running and game.lap_valid
	if changing_lap:
		_txt("应用不同的调校会使本圈无效。", Vector2(39, 533), 15, Color("#ffb079"))
	else:
		_txt("调校将保存在「%s · %s」，切换预设会保留制动辅助开关。" % [track.title, game.vehicle.title], Vector2(39, 533), 14, MUTED)
	draw_set_transform(Vector2.ZERO)

func format_time(seconds: float) -> String:
	if seconds < 0.0:
		return "--:--.---"
	var ms := floori(seconds * 1000.0 + 0.0001)
	return "%02d:%02d.%03d" % [floori(ms / 60000.0), floori(ms / 1000.0) % 60, ms % 1000]

func format_delta(seconds: float) -> String:
	var ms := roundi(seconds * 1000.0)
	var prefix := "+" if ms > 0 else ("−" if ms < 0 else "")
	return "%s%.3f s" % [prefix, absi(ms) / 1000.0]
