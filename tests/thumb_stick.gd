extends SceneTree
## Run from the project directory with godot --headless --script res://tests/thumb_stick.gd.
## The thumb stick path: full travel follows the settled steering range instead of spinning the kart.

const KartPhysics = preload("res://scripts/kart_physics.gd")
const Checks = preload("res://tests/keyboard_handling.gd")
const TICKS_PER_SECOND := 120
const DELTA := 1.0 / TICKS_PER_SECOND
const G := 9.81
# Speeds in m/s from a tight hairpin to top speed.
const SPEEDS := [4.0, 6.0, 8.0, 10.0, 12.0, 15.0, 18.0, 20.0, 22.0, 24.0, 25.5]

var skid_pad := Checks.SkidPad.new()
var failures := 0


# A settled kart already rolling at speed, with its engine on the coupled rpm.
func _moving_kart(speed: float, wetness: float) -> KartPhysics:
	var kart := KartPhysics.new(skid_pad)
	for tick in 2 * TICKS_PER_SECOND:
		kart.step(DELTA, 0.0, 0.0, 0.0, false, false)
	kart.wetness = wetness
	kart.velocity = kart.forward() * speed
	kart.axle_speed = speed / KartPhysics.RADIUS
	kart.rpm = kart.axle_speed * kart.drive_ratio * 60.0 / TAU
	return kart


# One tick with the stick hard over and the pedals worked only to hold the set speed.
func _cruise(kart: KartPhysics, speed: float, direction: float) -> void:
	var error := speed - kart.velocity.length()
	kart.step(DELTA, direction, clampf(error * 2.0, 0.0, 1.0), clampf(-error * 2.0, 0.0, 1.0), false, false)


# Hold the stick hard over at a set speed: report the worst body slip angle over the last three
# seconds, the settled lateral acceleration and the steering angle it took.
func _hold_stick(speed: float, wetness: float, direction: float) -> Dictionary:
	var kart := _moving_kart(speed, wetness)
	var peak := 0.0
	for tick in 5 * TICKS_PER_SECOND:
		_cruise(kart, speed, direction)
		if tick >= 2 * TICKS_PER_SECOND:
			peak = maxf(peak, absf(rad_to_deg(kart.forward().angle_to(kart.velocity))))
	return {"slide": peak, "g": absf(kart.velocity.length() * kart.yaw_rate) / G, "steer": rad_to_deg(kart.steer)}


func _check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1


func _initialize() -> void:
	_check_full_stick_settles()
	_check_limit_follows_speed_and_grip()
	_check_countersteer()
	_check_tight_turn()
	if failures == 0:
		print("Thumb stick checks passed from a hairpin to top speed on dry and wet asphalt.")
	quit(0 if failures == 0 else 1)


func _check_full_stick_settles() -> void:
	for wetness: float in [0.0, 1.0]:
		var report := PackedStringArray()
		for speed: float in SPEEDS:
			var worst := 0.0
			var gentlest := INF
			var angle := 0.0
			for direction: float in [-1.0, 1.0]:
				var result := _hold_stick(speed, wetness, direction)
				worst = maxf(worst, result.slide)
				gentlest = minf(gentlest, result.g)
				angle = maxf(angle, result.steer)
			_check(worst < 12.0, "Full stick at %.0f km/h, wetness %.2f: the kart should settle, not spin (%.1f deg of body slip)" % [speed * 3.6, wetness, worst])
			_check(gentlest > (0.3 if wetness > 0.0 else 0.5), "Full stick at %.0f km/h, wetness %.2f should still corner hard (%.2f g)" % [speed * 3.6, wetness, gentlest])
			report.append("%.0f: %.2fg/%.0fdeg/%.1fdeg" % [speed * 3.6, gentlest, angle, worst])
		print("Full stick held, wetness %.2f (km/h: lateral g / steer angle / worst body slip): %s" % [wetness, "  ".join(report)])


func _check_limit_follows_speed_and_grip() -> void:
	var slow: float = _hold_stick(10.0, 0.0, 1.0).steer
	var fast: float = _hold_stick(20.0, 0.0, 1.0).steer
	_check(fast < slow * 0.5, "Full stick should steer much less at 72 km/h than at 36 km/h (%.1f against %.1f deg)" % [fast, slow])
	var crawl: float = _hold_stick(2.5, 0.0, 1.0).steer
	_check(crawl > rad_to_deg(KartPhysics.MAX_STEER) * 0.95, "Full lock should still be available at walking pace (%.1f deg)" % crawl)
	var wet: float = _hold_stick(15.0, 1.0, 1.0).steer
	var dry: float = _hold_stick(15.0, 0.0, 1.0).steer
	_check(wet < dry * 0.85, "With less grip the stick should ask for less steering angle (%.1f against %.1f deg)" % [wet, dry])


# The rear has stepped out at 72 km/h: the nose is 20 degrees across the travel direction and
# still rotating. Full opposite lock must not throw the kart into a spin the other way.
func _check_countersteer() -> void:
	for direction: float in [-1.0, 1.0]:
		var kart := _moving_kart(20.0, 0.0)
		kart.velocity = kart.forward().rotated(-0.35 * direction) * 20.0
		kart.yaw_rate = 1.05 * direction
		var worst_yaw := 0.0
		for tick in 3 * TICKS_PER_SECOND:
			kart.step(DELTA, -direction, 0.0, 0.0, false, false)
			worst_yaw = maxf(worst_yaw, absf(kart.yaw_rate))
		var slip := absf(rad_to_deg(kart.forward().angle_to(kart.velocity)))
		_check(worst_yaw < 1.5, "Full opposite lock should stay measured (worst %.2f rad/s)" % worst_yaw)
		_check(slip < 5.0, "Countersteering should bring the slide back under control (%.1f deg of body slip after 3 s)" % slip)


# Full stick at 9 km/h: the kart should still be able to turn around in its own length.
func _check_tight_turn() -> void:
	var kart := _moving_kart(3.0, 0.0)
	var distance := 0.0
	var angle := 0.0
	for tick in 3 * TICKS_PER_SECOND:
		var before := kart.velocity
		var position := kart.p
		_cruise(kart, 3.0, 1.0)
		if tick >= TICKS_PER_SECOND:
			distance += position.distance_to(kart.p)
			angle += absf(before.angle_to(kart.velocity))
	var radius := distance / angle if angle > 0.0 else INF
	_check(radius < 2.6, "Full stick at low speed should still turn tightly (%.2f m path radius)" % radius)
