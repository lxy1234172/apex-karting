extends SceneTree
## Run from the project directory with godot --headless --script res://tests/drivetrain.gd.
## Centrifugal clutch, launch, throttle response, engine braking and axle inertia.

const KartPhysics = preload("res://scripts/kart_physics.gd")
const Checks = preload("res://tests/keyboard_handling.gd")
const TICKS_PER_SECOND := 120
const DELTA := 1.0 / TICKS_PER_SECOND
const PARTIAL_GAS := 0.45
const MODELS := [KartPhysics.Model.CLUB_125, KartPhysics.Model.CLUB_70]

var skid_pad := Checks.SkidPad.new()
var failures := 0


func _stationary(model: KartPhysics.Model) -> KartPhysics:
	var kart := KartPhysics.new(skid_pad, model)
	for tick in 2 * TICKS_PER_SECOND:
		kart.step(DELTA, 0.0, 0.0, 0.0, false, false)
	return kart


func _rolling(model: KartPhysics.Model, speed: float) -> KartPhysics:
	var kart := _stationary(model)
	kart.velocity = kart.forward() * speed
	kart.axle_speed = speed / KartPhysics.RADIUS
	kart.rpm = kart.axle_speed * kart.drive_ratio * 60.0 / TAU
	return kart


func _check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1


func _initialize() -> void:
	_check_clutch_balance()
	_check_launch()
	_check_throttle_response()
	_check_engine_braking()
	_check_axle_inertia()
	_check_axle_solve_converges()
	if failures == 0:
		print("Clutch, launch, throttle response, engine braking and axle inertia checks passed.")
	quit(0 if failures == 0 else 1)


# The axle speed is found by bisection every tick. A crawl is moved by only a few newtons, so the
# root has to be converged far tighter than the 0.016 rad/s that thirteen halvings used to leave;
# noise that size held the original kart back on a slope and sped the lighter axle up.
func _check_axle_solve_converges() -> void:
	var kart := _rolling(KartPhysics.Model.CLUB_125, 0.3)
	var worst := 0.0
	for tick in TICKS_PER_SECOND:
		var previous := kart.axle_speed
		kart.step(DELTA, 0.0, 0.0, 0.0, false, false)
		# Nothing reached the axle through the drivetrain or the brakes, so the spin it gained must
		# match what the tyres put out. That is the balance the solve looks for.
		var solved := kart.axle_speed
		var residual := (previous - solved) * kart.axle_inertia / DELTA - KartPhysics.RADIUS * (kart._tyre_long(solved, 2) + kart._tyre_long(solved, 3))
		worst = maxf(worst, absf(residual))
	_check(worst < 0.01, "The axle solve should leave no residual torque at a crawl (worst %.4f Nm)" % worst)


# Held at rest so the clutch keeps slipping: the engine settles where its torque equals what
# the clutch can pass, and that point rises with the throttle.
func _check_clutch_balance() -> void:
	for model: KartPhysics.Model in MODELS:
		var kart := _stationary(model)
		var name: String = KartPhysics.MODEL_NAMES[model]
		var previous := 0.0
		var report := PackedStringArray()
		for gas: float in [0.2, 0.45, 0.7, 1.0]:
			for tick in 2 * TICKS_PER_SECOND:
				kart.p = Vector2.ZERO
				kart.velocity = Vector2.ZERO
				kart.axle_speed = 0.0
				kart.step(DELTA, 0.0, gas, 0.0, false, false, false)
			var torque: float = gas * kart.torque_at(kart.rpm)
			var capacity: float = kart._clutch_capacity(kart.rpm)
			var peak: float = kart.torque_nm.max()
			_check(absf(torque - capacity) < 0.03 * peak, "%s: at %.0f%% throttle the engine torque %.1f Nm should match the %.1f Nm the clutch passes" % [name, gas * 100.0, torque, capacity])
			_check(kart.rpm > previous, "%s: more throttle should hold the engine higher against the slipping clutch" % name)
			previous = kart.rpm
			report.append("%.0f%%: %d rpm" % [gas * 100.0, kart.rpm])
		_check(absf(kart.rpm - kart.launch_rpm) < 40.0, "%s: full throttle should settle at launch_rpm" % name)
		print("Slipping clutch, %s: %s (launch_rpm %d)" % [name, ", ".join(report), kart.launch_rpm])


func _check_launch() -> void:
	for model: KartPhysics.Model in MODELS:
		var kart := _stationary(model)
		var name: String = KartPhysics.MODEL_NAMES[model]
		var launch := 0.0
		var time_to_forty := INF
		for tick in 12 * TICKS_PER_SECOND:
			kart.step(DELTA, 0.0, 1.0, 0.0, false, true, true)
			if tick == 150:
				launch = kart.rpm
			if time_to_forty == INF and kart.velocity.length() * 3.6 >= 40.0:
				time_to_forty = (tick + 1) * DELTA
				break
		_check(absf(launch - kart.launch_rpm) < 60.0, "%s: the engine should launch at launch_rpm, not at idle plus a fixed rise" % name)
		_check(time_to_forty > 3.5 and time_to_forty < 6.6, "%s: full throttle should reach 40 km/h in about %.1f s" % [name, time_to_forty])
		print("Launch, %s: %d rpm, 40 km/h after %.1f s" % [name, launch, time_to_forty])


func _check_throttle_response() -> void:
	for model: KartPhysics.Model in MODELS:
		var name: String = KartPhysics.MODEL_NAMES[model]
		var previous := 0.0
		var report := PackedStringArray()
		for gas: float in [0.15, 0.3, PARTIAL_GAS, 0.6, 1.0]:
			var kart := _stationary(model)
			for tick in 3 * TICKS_PER_SECOND:
				kart.step(DELTA, 0.0, gas, 0.0, false, false, false)
			var speed := kart.velocity.length() * 3.6
			_check(speed > previous + 0.3, "%s: %.0f%% throttle should roll faster than less throttle (was %.1f km/h after 3 s, less throttle %.1f km/h)" % [name, gas * 100.0, speed, previous])
			previous = speed
			report.append("%.0f%%: %.1f km/h" % [gas * 100.0, speed])
		# The keyboard's reduced pedal is Shift + W.
		var half := _stationary(model)
		for tick in 8 * TICKS_PER_SECOND:
			half.step(DELTA, 0.0, PARTIAL_GAS, 0.0, false, true, true)
		_check(half.velocity.length() * 3.6 > 14.0, "%s: Shift + W should get the kart rolling, not crawling (%.1f km/h after 8 s)" % [name, half.velocity.length() * 3.6])
		print("Throttle response, %s, speed after 3 s: %s; Shift + W after 8 s: %.1f km/h" % [name, ", ".join(report), half.velocity.length() * 3.6])


# Mean deceleration over two seconds on a closed throttle.
func _coast_deceleration(kart: KartPhysics) -> float:
	var before := kart.velocity.length()
	for tick in 2 * TICKS_PER_SECOND:
		kart.step(DELTA, 0.0, 0.0, 0.0, false, false)
	return (before - kart.velocity.length()) / 2.0


func _check_engine_braking() -> void:
	var at_speed := {}
	for model: KartPhysics.Model in MODELS:
		var name: String = KartPhysics.MODEL_NAMES[model]
		var totals := PackedFloat32Array()
		var braking := PackedFloat32Array()
		var report := PackedStringArray()
		for speed in range(3, 21):
			var kart := _rolling(model, speed)
			var drag := _rolling(model, speed)
			# The same coast with the motoring torque switched off leaves drag and rolling loss only.
			drag.engine_brake_nm = 0.0
			var total := _coast_deceleration(kart)
			var engine := total - _coast_deceleration(drag)
			totals.append(total)
			braking.append(engine)
			report.append("%.0f: %.2f/%.2f" % [speed * 3.6, total, engine])
		var top := braking.size() - 1
		_check(absf(braking[0]) < 0.05, "%s: below idle speed a closed throttle should not brake at all (%.2f m/s2 at %.0f km/h)" % [name, braking[0], 3 * 3.6])
		for i in range(1, braking.size()):
			# The old model switched a constant torque on at one engine speed. An engine motoring
			# against a closing throttle builds with rpm.
			_check(absf(braking[i] - braking[i - 1]) < 0.15, "%s: engine braking should build smoothly with speed, not switch on at one point (%.2f against %.2f m/s2 around %.0f km/h)" % [name, braking[i - 1], braking[i], (i + 3) * 3.6])
		_check(braking[top] > 0.3, "%s: engine braking should do real work at speed (%.2f m/s2 at 72 km/h)" % [name, braking[top]])
		_check(totals[top] > totals[0] * 6.0, "%s: lifting off at speed should slow the kart far harder than at a crawl" % name)
		at_speed[model] = totals[top]
		print("Lift-off deceleration m/s2 by km/h, %s, total / engine share: %s" % [name, ", ".join(report)])
	var four_stroke: float = at_speed[KartPhysics.Model.CLUB_70]
	var two_stroke: float = at_speed[KartPhysics.Model.CLUB_125]
	_check(four_stroke > two_stroke * 1.08, "The four-stroke should engine-brake harder than the two-stroke (%.2f against %.2f m/s2)" % [four_stroke, two_stroke])


func _check_axle_inertia() -> void:
	var share := KartPhysics.new(skid_pad).axle_inertia / KartPhysics.RADIUS ** 2 / KartPhysics.MASS
	_check(share < 0.25, "Axle and engine inertia should add less than a quarter of the kart's mass (%.0f%%)" % [share * 100.0])
	_check(KartPhysics.new(skid_pad, KartPhysics.Model.CLUB_70).axle_inertia < KartPhysics.new(skid_pad).axle_inertia, "The lower-geared basic kart should reflect less engine inertia to its axle")
