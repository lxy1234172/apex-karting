extends SceneTree

const Kart = preload("res://scripts/kart_physics.gd")
const Pad = preload("res://tests/keyboard_handling.gd").SkidPad
const Straight = preload("res://tests/contact_dynamics.gd").Straight
const Setup = preload("res://scripts/kart_setup.gd")
const DT := 1.0 / 120.0
var pad := Pad.new()
var failures := 0

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	var count := 0
	var worst := 0.0
	for model: Kart.Model in Kart.Model.values():
		var speed := 20.0 if model == Kart.Model.CLUB_125 else 18.0
		_check_airborne(model, speed)
		for wet in [0.0, 1.0]:
			_check_stops(model, speed, wet)
			_check_runoff(model, speed, wet)
			for digital in [true, false]:
				# Begin braking mid-bend, turn in immediately, or turn after
				# 0.4 / 0.8 s on the pedal. Include both steering directions.
				for v in [0.50 * speed, 0.82 * speed, speed]:
					for brake in [0.5, 0.75, 1.0]:
						for turn in [0.25, -0.65, 1.0]:
							for start in [-48, 0, 48, 96]:
								var peak := _corner(model, v, wet, brake, turn, start, digital)
								worst = maxf(worst, peak)
								count += 1
								_check(peak < 16.0, "%s, %.1f m/s, wet %s, brake %.2f steering %.2f start %d digital %s: %.1f° sideslip" %
									[Kart.MODEL_NAMES[model], v, wet, brake, turn, start, digital, peak])
	if failures == 0:
		print("Brake stability checks passed: %d entries, peak %.1f degrees, plus stops, airborne and split-surface braking." % [count, worst])
	quit(0 if failures == 0 else 1)

func _kart(model: Kart.Model, speed: float, wet: float) -> Kart:
	var kart := Kart.new(pad, model)
	kart.wetness = wet
	kart.reset(0.0)
	kart.velocity = kart.forward() * speed
	kart.axle_speed = speed / Kart.RADIUS
	kart.rpm = kart.axle_speed * kart.drive_ratio * 60.0 / TAU
	return kart

func _check_stops(model: Kart.Model, speed: float, wet: float) -> void:
	var distances := []
	for enabled in [false, true]:
		var kart := _kart(model, speed, wet)
		kart.apply_setup(Setup.new({"brake_assist": enabled}))
		var origin := kart.p
		var lock := 0.0
		var relief := 0.0
		for tick in 1200:
			kart.step(DT, 0, 0, 1, false, true)
			lock = maxf(lock, kart.brake_lock())
			relief = maxf(relief, kart.brake_modulation)
			if kart.velocity.length() < 0.5:
				break
		distances.append(origin.distance_to(kart.p))
		_check(kart.velocity.length() < 0.5 and kart.brake == 1.0, "Stop while keeping the pedal input intact")
		_check(lock < 0.25 and relief > 0.05 if enabled else lock > 0.85 and relief < 0.001, "Only mechanical mode should lock the axle at speed")
		kart.reset(0.0)
		_check(kart.brake_modulation == 0.0, "Reset clears pressure relief")
	_check(distances[1] <= distances[0] * 1.04 and distances[1] >= distances[0] * 0.85, "Straight braking distance must stay realistic")

func _check_airborne(model: Kart.Model, speed: float) -> void:
	var kart := _kart(model, speed, 0.0)
	kart.chassis.x += 0.08
	kart.brake = 1.0
	kart.step(DT, 0, 0, 1, false, true)
	_check(kart.wheel_loads[2] + kart.wheel_loads[3] == 0.0, "Both rear tyres should be off the pad")
	_check(kart.brake_modulation == 1.0 and kart.axle_speed > 0.97 * speed / Kart.RADIUS, "Airborne rear axle must not lock")
	for tick in 90:
		kart.step(DT, 0, 0, 1, false, true)
	_check(kart.velocity.length() < speed - 2.0, "Brake pressure must return after landing")
	for tick in 9:
		kart.step(DT, 0, 0, 0, false, true)
	_check(kart.brake == 0.0 and kart.brake_modulation == 0.0, "Releasing the pedal clears the brake indicator")

func _check_runoff(model: Kart.Model, speed: float, wet: float) -> void:
	var straight := Straight.new()
	for side: float in [-1, 1]:
		straight.kerb_side = side
		for grip in [0.60, 1.0, 1.20]:
			for digital in [false, true]:
				var kart := Kart.new(straight, model)
				kart.apply_setup(Setup.new({"brake": 110, "caster": 16}))
				kart.track_grip = grip
				kart.wetness = wet
				kart.reset(0.0, side * (straight.half_width - 0.18))
				kart.velocity = Vector2.UP * speed
				kart.axle_speed = speed / Kart.RADIUS
				kart.rpm = kart.axle_speed * kart.drive_ratio * 60.0 / TAU
				kart.throttle = 1.0
				var peak := 0.0
				var kerb := false
				var gravel := false
				for tick in 210:
					var correction := -side * 0.55 if tick >= 36 and tick <= 114 else 0.0
					kart.step(DT, correction, 0, 1, false, digital)
					kerb = kerb or kart.wheel_surfaces.has(1)
					gravel = gravel or kart.wheel_surfaces.has(2)
					peak = maxf(peak, absf(rad_to_deg(kart.forward().angle_to(kart.velocity))))
				_check(kerb and gravel and not kart.hit, "One side traverses gravel, the kerb and its exit")
				_check(peak < 16.0 and kart.velocity.length() < speed - 2.0, "Stable split-surface deceleration (peak %.1f°)" % peak)

func _corner(model: Kart.Model, speed: float, wet: float, brake: float, turn: float, start: int, digital: bool) -> float:
	var kart := _kart(model, speed, wet)
	var peak := 0.0
	var response := 0.0
	for tick in range(mini(0, start), 1440):
		var request := turn if tick >= start and tick < start + 108 else 0.0
		kart.step(DT, request, 0.25 if tick < 0 else 0.0, brake if tick >= 0 else 0.0, false, digital)
		if kart.velocity.length() < 3.0:
			break
		response = maxf(response, kart.yaw_rate * signf(turn))
		if tick >= 0:
			peak = maxf(peak, absf(rad_to_deg(kart.forward().angle_to(kart.velocity))))
	_check(kart.velocity.is_finite() and kart.velocity.length() < 3.0, "Must slow down through the bend")
	if speed > 14.0 and absf(turn) > 0.6:
		_check(response > 0.055, "Stability must not come from eliminating steering response")
	return peak
