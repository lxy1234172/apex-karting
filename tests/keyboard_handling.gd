extends SceneTree
## Run from the project directory with godot --headless --script res://tests/keyboard_handling.gd.

const Track = preload("res://scripts/track.gd")
const KartPhysics = preload("res://scripts/kart_physics.gd")
const TICKS_PER_SECOND := 120
const DELTA := 1.0 / TICKS_PER_SECOND
const PARTIAL_GAS := 0.45
# Maximum path radii in meters, indexed by wetness and initial speed in m/s.
const TIGHT_TURN_RADII := {
	0.0: {3.0: 2.25, 6.0: 2.50, 8.0: 6.50, 9.0: 10.80},
	1.0: {3.0: 2.70, 6.0: 6.30, 8.0: 13.60, 9.0: 19.00},
}


# An open, level pad isolates steering and traction from the other track features.
class SkidPad extends Track:
	var surface_kind := 0

	func closest(_p: Vector2, _fallback := true) -> Vector3:
		return Vector3.ZERO

	func terrain_height(_p: Vector2) -> float:
		return 0.0

	func surface(_location: Vector3) -> int:
		return surface_kind


var skid_pad := SkidPad.new()
var failures := 0


func _initialize() -> void:
	for direction: float in [-1.0, 1.0]:
		_check_tap_and_hold(20.0, direction, 47.0)
		_check_tap_and_hold(26.0, direction, 89.0)
	for wetness in TIGHT_TURN_RADII:
		for speed in TIGHT_TURN_RADII[wetness]:
			var max_radius: float = TIGHT_TURN_RADII[wetness][speed]
			_check_tight_turn(speed, wetness, -1.0, max_radius)
			_check_tight_turn(speed, wetness, 1.0, max_radius)
	for wetness in [0.0, 0.52, 1.0]:
		for speed in [12.0, 18.0, 25.0, 30.0, 33.0]:
			_check_powered_turn(speed, wetness, -1.0)
			_check_powered_turn(speed, wetness, 1.0)
	_check_partial_throttle()
	_check_analog_throttle()
	_check_clean_corner_drive()
	_check_inside_tire_scrub()
	_check_wheelspin_assist()
	_check_braking_keeps_assist_idle()
	_check_driving_conditions()
	_check_default_pace()
	if failures == 0:
		print("Keyboard steering and traction checks passed on asphalt and wet grass.")
	quit(0 if failures == 0 else 1)


func _moving_kart(speed: float, wetness: float) -> KartPhysics:
	var kart := KartPhysics.new(skid_pad)
	kart.wetness = wetness
	kart.velocity = kart.forward() * speed
	kart.axle_speed = speed / KartPhysics.RADIUS
	kart.rpm = kart.axle_speed * KartPhysics.GEARS * 60.0 / TAU
	kart.throttle = 1.0
	return kart


func _cruise_step(kart: KartPhysics, speed: float, turn: float) -> void:
	var gas := clampf(.12 + (speed - kart.velocity.length()) * 1.4, 0.0, 1.0)
	kart.step(DELTA, turn, gas, 0.0, false, true, true)


func _check_tap_and_hold(speed: float, direction: float, max_radius: float) -> void:
	var tap := _moving_kart(speed, 0.0)
	tap.throttle = 0.0
	for tick in TICKS_PER_SECOND:
		_cruise_step(tap, speed, direction if tick < 12 else 0.0)
	var heading_change := direction * rad_to_deg(tap.heading)
	_check(heading_change > .06 and heading_change < .32, "A 100 ms correction should give a small, measurable heading change")
	_check(is_zero_approx(tap.steer), "Released steering should return to centre")

	var held := _moving_kart(speed, 0.0)
	held.throttle = 0.0
	var distance := 0.0
	var angle := 0.0
	for tick in 2 * TICKS_PER_SECOND:
		var previous_velocity := held.velocity
		var previous_position := held.p
		_cruise_step(held, speed, direction)
		if tick >= TICKS_PER_SECOND:
			distance += held.p.distance_to(previous_position)
			angle += direction * previous_velocity.angle_to(held.velocity)
	_check(angle > 0.0 and distance / angle < max_radius, "Holding the same key should tighten the actual path")
	_check(held.velocity.length() > speed * .95, "Corner radius must be achieved close to the test speed")
	for tick in 18:
		_cruise_step(held, speed, -direction)
	_check(held.steer * direction < 0.0, "Countersteering should move the front wheels through centre promptly")
	for tick in 20:
		_cruise_step(held, speed, -direction)
	_check(held.yaw_rate * direction < 0.0, "The kart should rotate into the second bend as its tyres take the load")


func _check_tight_turn(speed: float, wetness: float, direction: float, max_radius: float) -> void:
	var kart := _moving_kart(speed, wetness)
	kart.throttle = PARTIAL_GAS
	var distance := 0.0
	var turn_angle := 0.0
	var peak_slide := 0.0
	for tick in TICKS_PER_SECOND:
		var previous_position := kart.p
		var previous_velocity := kart.velocity
		kart.step(DELTA, direction, PARTIAL_GAS, 0.0, false, true, true)
		peak_slide = maxf(peak_slide, absf(kart.forward().angle_to(kart.velocity)))
		# Measure the curvature of the path once the steering input has settled.
		if tick >= 45:
			distance += previous_position.distance_to(kart.p)
			turn_angle += direction * previous_velocity.angle_to(kart.velocity)
	var radius := distance / turn_angle if turn_angle > 0.0 else INF
	var scenario := "%.0f km/h tight turn, wetness %.2f, steer %+.0f" % [speed * 3.6, wetness, direction]
	_check(radius <= max_radius, "%s: %.2f m path radius exceeds %.2f m" % [scenario, radius, max_radius])
	var slide_limit := 15.0 if speed <= 3.0 else 9.0
	_check(rad_to_deg(peak_slide) < slide_limit, "%s: %.1f° peak sideslip" % [scenario, rad_to_deg(peak_slide)])


func _check_powered_turn(speed: float, wetness: float, direction: float) -> void:
	var kart := _moving_kart(speed, wetness)
	var largest_slide := 0.0
	var minimum_throttle := 1.0
	for tick in TICKS_PER_SECOND * 2:
		kart.step(DELTA, direction, 1.0, 0.0, false, true, true)
		largest_slide = maxf(largest_slide, absf(kart.forward().angle_to(kart.velocity)))
		minimum_throttle = minf(minimum_throttle, kart.throttle)
	var scenario := "%.0f km/h, wetness %.2f, steer %+.0f" % [speed * 3.6, wetness, direction]
	_check(rad_to_deg(largest_slide) < 8.0, "%s: %.1f° peak sideslip" % [scenario, rad_to_deg(largest_slide)])
	var turn_angle := rad_to_deg(kart.heading) * direction
	_check(turn_angle > 8.0, "%s: %.1f° two-second steering response" % [scenario, turn_angle])
	_check(minimum_throttle >= 0.99, scenario + ": the requested pedal should stay at full throttle")

	largest_slide = 0.0
	for tick in TICKS_PER_SECOND * 2:
		kart.step(DELTA, 0.0, 1.0, 0.0, false, true, true)
		largest_slide = maxf(largest_slide, absf(kart.forward().angle_to(kart.velocity)))
	_check(rad_to_deg(largest_slide) < 8.0, "%s: %.1f° sideslip on corner exit" % [scenario, rad_to_deg(largest_slide)])
	_check(kart.throttle >= 0.99, scenario + ": the requested pedal should stay at full throttle on corner exit")


func _check_partial_throttle() -> void:
	var kart := _moving_kart(12.0, 0.0)
	kart.throttle = 0.0
	kart.step(DELTA, 0.0, PARTIAL_GAS, 0.0, false, true, true)
	_check(kart.throttle > 0.0 and kart.throttle < PARTIAL_GAS, "Keyboard throttle should build progressively")
	for tick in TICKS_PER_SECOND:
		kart.step(DELTA, 0.0, PARTIAL_GAS, 0.0, false, true, true)
	_check(is_equal_approx(kart.throttle, PARTIAL_GAS), "Reduced keyboard gas should settle at the requested value")


func _check_analog_throttle() -> void:
	# The gas source is independent of the steering source.
	var kart := _moving_kart(18.0, 0.52)
	const TRIGGER := 0.73
	for tick in TICKS_PER_SECOND:
		kart.step(DELTA, 1.0, TRIGGER, 0.0, false, true, false)
	_check(is_equal_approx(kart.throttle, TRIGGER), "Analog gas should follow the trigger while the keyboard steers")


func _check_clean_corner_drive() -> void:
	var keyboard := _moving_kart(25.0, 0.0)
	var analog := _moving_kart(25.0, 0.0)
	var minimum_limit := 1.0
	for tick in TICKS_PER_SECOND * 2:
		keyboard.step(DELTA, 1.0, 1.0, 0.0, false, true, true)
		analog.step(DELTA, 1.0, 1.0, 0.0, false, true, false)
		minimum_limit = minf(minimum_limit, keyboard.drive_limit)
	_check(is_equal_approx(minimum_limit, 1.0), "A clean asphalt corner should deliver full requested torque")
	_check(keyboard.p.is_equal_approx(analog.p) and keyboard.velocity.is_equal_approx(analog.velocity),
		"Keyboard and analog full throttle should drive identically through a clean corner")


func _check_inside_tire_scrub() -> void:
	var kart := _moving_kart(6.0, 0.0)
	kart.throttle = PARTIAL_GAS
	var minimum_limit := 1.0
	var peak_scrub := 0.0
	for tick in TICKS_PER_SECOND * 2:
		kart.step(DELTA, 1.0, PARTIAL_GAS, 0.0, false, true, true)
		minimum_limit = minf(minimum_limit, kart.drive_limit)
		var inside_speed := kart.velocity.dot(kart.forward()) - kart.yaw_rate * KartPhysics.TRACK_REAR * 0.5
		var tread_speed := kart.axle_speed * KartPhysics.RADIUS
		peak_scrub = maxf(peak_scrub, (tread_speed - inside_speed) / maxf(2.2, tread_speed))
	_check(peak_scrub > 0.25, "The tight turn should produce inside rear wheel scrub")
	_check(is_equal_approx(minimum_limit, 1.0), "Inside tire scrub alone should preserve full requested torque")


func _check_wheelspin_assist() -> void:
	skid_pad.surface_kind = 3
	var keyboard := _moving_kart(8.0, 1.0)
	var analog := _moving_kart(8.0, 1.0)
	var minimum_limit := 1.0
	var keyboard_spin := 0.0
	var analog_spin := 0.0
	for tick in TICKS_PER_SECOND * 2:
		keyboard.step(DELTA, 0.0, 1.0, 0.0, false, true, true)
		analog.step(DELTA, 0.0, 1.0, 0.0, false, true, false)
		minimum_limit = minf(minimum_limit, keyboard.drive_limit)
		keyboard_spin = maxf(keyboard_spin, keyboard.axle_speed * KartPhysics.RADIUS - keyboard.velocity.length())
		analog_spin = maxf(analog_spin, analog.axle_speed * KartPhysics.RADIUS - analog.velocity.length())
	_check(analog_spin > 2.0, "Wet grass should induce genuine rear wheelspin")
	_check(minimum_limit < 0.9 and keyboard_spin < analog_spin, "Keyboard assistance should reduce sustained wheelspin in a straight line")
	_check(is_equal_approx(analog.drive_limit, 1.0), "Analog gas should bypass keyboard traction assistance")
	_check(is_equal_approx(keyboard.throttle, 1.0), "Traction assistance should leave the requested pedal unchanged")

	skid_pad.surface_kind = 0
	keyboard.wetness = 0.0
	for tick in TICKS_PER_SECOND * 2:
		keyboard.step(DELTA, 0.25, 1.0, 0.0, false, true, true)
	_check(is_equal_approx(keyboard.drive_limit, 1.0), "Full torque should return when the tires regain traction during a turn")


func _check_braking_keeps_assist_idle() -> void:
	var kart := _moving_kart(18.0, 1.0)
	# Provoke a genuine lock to test that it cannot trigger traction control.
	kart.setup.brake_assist = false
	var minimum_limit := 1.0
	var peak_skid := 0.0
	for tick in int(TICKS_PER_SECOND * 0.5):
		kart.step(DELTA, 0.0, 1.0, 1.0, false, true, true)
		minimum_limit = minf(minimum_limit, kart.drive_limit)
		peak_skid = maxf(peak_skid, kart.rear_slip)
	_check(peak_skid > 0.35, "The braking test should produce rear tire skid")
	_check(is_equal_approx(minimum_limit, 1.0), "Braking skid should not activate drive torque control")

func _braking_distance(grip: float, wetness: float) -> float:
	var kart := _moving_kart(20.0, wetness)
	kart.track_grip = grip
	for tick in 12 * TICKS_PER_SECOND:
		kart.step(DELTA, 0.0, 0.0, 1.0, false, true)
		if kart.velocity.length() < 0.5:
			return kart.p.length()
	return INF

func _coast(wind: Vector2) -> Vector2:
	var kart := _moving_kart(22.0, 0.0)
	kart.wind_velocity = wind
	for tick in TICKS_PER_SECOND:
		kart.step(DELTA, 0.0, 0.0, 0.0, false, true)
	return kart.p

func _check_driving_conditions() -> void:
	var standard := _braking_distance(1.0, 0.0)
	var low := _braking_distance(0.6, 0.0)
	var wet := _braking_distance(1.0, 1.0)
	_check(is_finite(low) and low > standard * 1.15, "Lower asphalt grip should lengthen the braking distance")
	_check(is_finite(wet) and wet > standard * 1.15, "Rain should lengthen the braking distance at the same grip setting")
	print("72 km/h to below 1.8 km/h, dry 100%% / dry 60%% / heavy rain 100%%: %.1f / %.1f / %.1f m" % [standard, low, wet])
	skid_pad.surface_kind = 2
	_check(is_equal_approx(_braking_distance(0.6, 0.0), _braking_distance(1.2, 0.0)), "Track grip adjustment must leave gravel unchanged")
	skid_pad.surface_kind = 0
	var calm := _coast(Vector2.ZERO)
	var headwind := _coast(Vector2.DOWN * 12.0)
	var tailwind := _coast(Vector2.UP * 12.0)
	_check(-headwind.y < -calm.y and -calm.y < -tailwind.y, "Coasting distance should increase from headwind to calm to tailwind")
	var west := _coast(Vector2.RIGHT * 12.0)
	var east := _coast(Vector2.LEFT * 12.0)
	_check(west.x > calm.x + 0.01 and east.x < calm.x - 0.01, "Opposite crosswinds should move the kart to opposite sides")

func _check_default_pace() -> void:
	var kart := KartPhysics.new(skid_pad)
	var time_to_sixty := INF
	for tick in range(1, 45 * TICKS_PER_SECOND + 1):
		kart.step(DELTA, 0.0, 1.0, 0.0, false, true, true)
		if time_to_sixty == INF and kart.velocity.length() * 3.6 >= 60.0:
			time_to_sixty = tick * DELTA
	var top_speed := kart.velocity.length() * 3.6
	_check(time_to_sixty > 6.0 and time_to_sixty < 7.0, "Default kart should reach 60 km/h in about six and a half seconds, not the old ten")
	_check(top_speed > 94.0 and top_speed < 99.0, "Default kart should settle near 96 km/h on a level straight")

func _check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1
