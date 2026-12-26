extends RefCounted

const Physics = preload("res://scripts/kart_physics.gd")
const Kart = preload("res://scripts/kart_model.gd")

enum View { CLOSED = -1, BODY, COCKPIT, ENGINE }
const TITLES := ["整车", "驾驶位", "动力总成"]
var view := View.CLOSED
var active: bool:
	get: return view != View.CLOSED
var steer := 0.0
var _offset := Vector2.ZERO
var _zoom := 1.0
var _held_angle := 0.0

func select(index: int) -> void:
	view = clampi(index, View.CLOSED, View.ENGINE) as View
	_offset = Vector2.ZERO
	_zoom = 1.0
	_held_angle = 0.0
	steer = 0.0

func drag(motion: Vector2) -> void:
	# Motion is measured in viewport heights for consistent mouse/trackpad travel.
	if view == View.COCKPIT:
		_held_angle = clampf(_held_angle + motion.x * 2.0, -Physics.MAX_STEER, Physics.MAX_STEER)
		_offset.y = clampf(_offset.y + motion.y * .35, -.067, .12)
	else:
		_offset += motion * Vector2(-4.8, 2.7)
		if view == View.ENGINE:
			_offset = _offset.clamp(Vector2(-.76, -.34), Vector2(1.49, .80))
		else:
			_offset.x = wrapf(_offset.x, -PI, PI)
			_offset.y = clampf(_offset.y, -.21, 1.18)

func zoom(steps: float) -> void:
	_zoom = clampf(_zoom * pow(.92, steps), .54, 1.24)

func pointer(event: InputEvent, height: float) -> bool:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		drag(event.relative / height)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		zoom(event.factor * (1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1))
	elif event is InputEventPanGesture:
		drag(event.delta * .009)
	elif event is InputEventMagnifyGesture and event.factor > 0.0:
		_zoom = clampf(_zoom / event.factor, .54, 1.24)
	else:
		return false
	return true

func advance(delta: float) -> void:
	var orbit := Vector2(float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_UP)))
	var turn := float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		var id := pads[0]
		var stick := Vector2(Input.get_joy_axis(id, JOY_AXIS_RIGHT_X), Input.get_joy_axis(id, JOY_AXIS_RIGHT_Y))
		if stick.length() > .16:
			orbit = stick
		var wheel := Input.get_joy_axis(id, JOY_AXIS_LEFT_X)
		if absf(wheel) > .1:
			turn = wheel
		zoom((Input.get_joy_axis(id, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(id, JOY_AXIS_TRIGGER_LEFT)) * delta * 7.0)
	if not orbit.is_zero_approx():
		drag(orbit * delta * .45)
	if not is_zero_approx(turn):
		_held_angle = 0.0
	steer = move_toward(steer, _held_angle + turn * Physics.MAX_STEER, 2.45 * delta)

func position_camera(camera: Camera3D, light: OmniLight3D, body: Node3D) -> void:
	var target := Vector3(0, .341, -.12)
	var origin: Vector3
	var field := 37.0
	if view == View.COCKPIT:
		origin = Kart.EYE_AT_REST
		target = Vector3(0, .435 + _offset.y, -.266)
		field = 43.0
	else:
		var yaw := 2.54 + _offset.x
		var pitch := .22 + _offset.y
		var radius := 2.64 + .79 * smoothstep(.20, 1.22, pitch)
		if view == View.ENGINE:
			yaw = .69 + _offset.x
			pitch = .59 + _offset.y
			target = Vector3(.304, .227, .347)
			radius = .92
		origin = target + Vector3(sin(yaw)*cos(pitch), sin(pitch), cos(yaw)*cos(pitch)) * radius
	var aspect := camera.get_viewport().get_visible_rect().size.aspect()
	var scale := _zoom * maxf(1.0, 1.55 / aspect)
	camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(field * .5)) * scale))
	camera.set_cull_mask_value(Kart.UPPER_BODY_LAYER, view != View.COCKPIT)
	camera.global_transform = body.global_transform * Transform3D(Basis.IDENTITY, origin).looking_at(target)
	# Keep the fill off the optical axis so the visor and fairings retain
	# the track's highlights. The driver's hands sit much closer to the light.
	var ray := (origin - target).normalized()
	var offset := ray.cross(Vector3.UP).normalized() * .96
	light.global_position = body.to_global(target + ray * 1.7 + offset + Vector3.UP * 1.25)
