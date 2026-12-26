extends Control

# Track each finger separately so releasing the wheel never releases the gas.
var fingers: Dictionary[int, String] = {}
var zones: Dictionary[String, Rect2] = {}
var game
var captions := {"left":"左", "right":"右", "brake":"刹车", "gas":"油门", "back":"倒车",
	"camera":"视角", "recover":"救援", "pause":"暂停"}

func configure(controller) -> void:
	game = controller
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	clear()
	var y := size.y - 157.0
	zones = {
		"left":Rect2(48,y,141,117), "right":Rect2(202,y,141,117),
		"brake":Rect2(size.x-352,y,140,117), "gas":Rect2(size.x-198,y-16,150,133),
		"back":Rect2(48,y-91,126,77), "camera":Rect2(187,y-91,126,77),
		"recover":Rect2(size.x-338,y-106,130,77), "pause":Rect2(size.x-194,y-106,146,77)}
	queue_redraw()

func clear() -> void:
	fingers.clear()
	queue_redraw()

func held(action: String) -> bool:
	return fingers.values().has(action)

func _input(event: InputEvent) -> void:
	if not visible or not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	var pressed := event is InputEventScreenTouch
	if pressed and (not event.pressed or event.canceled):
		fingers.erase(event.index)
		queue_redraw()
		return
	if not pressed and not fingers.has(event.index):
		return
	var action := ""
	for key in zones:
		if zones[key].has_point(event.position):
			action = key
			break
	if pressed and action.is_empty():
		return
	get_viewport().set_input_as_handled()
	fingers[event.index] = action
	queue_redraw()
	if pressed:
		match action:
			"pause": game.toggle_pause()
			"camera": game.switch_view()
			"recover": game.recover()

func _draw() -> void:
	for key in zones:
		var rect := zones[key]
		var tint := Color("#ecfd75") if key == "gas" else (Color("#ff8667") if key == "brake" else Color("#f4f2e5"))
		var active := held(key)
		draw_rect(rect, tint if active else Color(.03,.06,.06,.80))
		draw_rect(rect,tint, false,3.0 if key in ["brake","gas"] else 1.5)
		var height := 34 if rect.size.y > 90 else 25
		draw_string(game.dashboard.bold, rect.position + Vector2(0, (rect.size.y+height*.7)*.5),
			captions[key], HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, height, Color("#111b1c") if active else tint)
