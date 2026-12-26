extends SceneTree

const Track = preload("res://scripts/track.gd")
const Kart = preload("res://scripts/kart_physics.gd")
const DriverMotion = preload("res://scripts/driver_motion.gd")
const DT := 1.0 / 120.0

class Straight extends Track:
	var kerb_side := 1.0

	func _init() -> void:
		tangents = PackedVector2Array([Vector2.UP, Vector2.UP])

	func index_at(_distance: float) -> int:
		return 0

	func sample(distance: float, lateral := 0.0) -> Vector2:
		return Vector2(lateral, -distance)

	func terrain_height(_p: Vector2) -> float:
		return 0.0

	func closest(p: Vector2, _fallback := true) -> Vector3:
		return Vector3(-p.y, p.x, 1 if -p.y > 3.0 and -p.y < 9.0 else 0)

	func curb_side(index: int) -> float:
		return kerb_side if index == 1 else 0.0

	func barrier_width(_index: int, _side: float) -> float:
		return 10.0

var pad := Straight.new()
var failures := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1

func _initialize() -> void:
	_check_runoff()
	var kart := Kart.new(pad)
	for tick in 240:
		kart.step(DT, 0.0, 0.0, 0.0, false, false)
	var weight := 0.0
	for load in kart.wheel_loads:
		weight += load
	check(absf(weight - Kart.MASS * 9.81) < 0.2, "Contact forces must support the stationary kart")
	check(absf(kart.chassis.x - pad.road_height(kart.p)) < .0001, "Chassis must settle at road height")
	check(absf(kart.chassis.y) + absf(kart.chassis.z) < .0001, "Level asphalt must not excite the chassis")

	kart.p = Vector2(4.23, 0)
	kart.velocity = Vector2.UP * 10.0
	kart.axle_speed = 10.0 / Kart.RADIUS
	var front_first := false
	var rear_followed := false
	var peak_load := 0.0
	var min_load := INF
	var peak_roll := 0.0
	for tick in 200:
		kart.step(DT, 0.0, 0.25, 0.0, false, false)
		if kart.wheel_surfaces[1] == 1 and kart.wheel_surfaces[3] != 1:
			front_first = true
		if kart.wheel_surfaces[3] == 1 and front_first:
			rear_followed = true
		if kart.wheel_surfaces[1] == 1:
			peak_load = maxf(peak_load, kart.wheel_loads[1])
			min_load = minf(min_load, kart.wheel_loads[1])
			peak_roll = maxf(peak_roll, kart.chassis.z)
		for load in kart.wheel_loads:
			check(load >= 0.0 and is_finite(load), "A tyre cannot pull the chassis toward the ground")
	check(front_first and rear_followed, "Axles must encounter the right-hand kerb in order")
	check(peak_load > 600.0 and min_load < 100.0, "Riding the ribs should load and unload the tyre")
	check(peak_roll > .012, "A raised right tyre should roll the chassis to the left")
	kart.reset(0.0)
	check(kart.chassis == kart.previous_chassis and kart.wheel_spin == kart.previous_spin,
		"Recovery should clear the old pose before interpolation")

	kart.p = Vector2(9.36, 0.0)
	kart.heading = 0.0
	kart.velocity = Vector2(1.0, -18.0)
	kart._wall()
	check(kart.hit > 0.0 and -kart.velocity.y > 17.0, "A glancing contact should preserve most speed along the rail")
	check(absf(kart.yaw_rate) > 0.1, "An off-centre impact should turn the kart")
	kart.p = Vector2(9.25, 0.0)
	kart.heading = PI * 0.5
	kart.yaw_rate = 0.0
	kart.velocity = Vector2(10.0, 0.0)
	kart._wall()
	check(kart.p.x < 9.01 and kart.velocity.x < 0.0, "A square bumper strike should separate and rebound")
	check(absf(kart.yaw_rate) < .001, "A centred impact should not spin the kart")
	_check_driver_feedback()
	if failures == 0:
		print("Static support, kerb contact, recovery, barrier and driver feedback checks passed.")
	quit(0 if failures == 0 else 1)

func _check_runoff() -> void:
	# Cross both shoulders on a section without a raised kerb. A sharp
	# drop in height would kick the rear axle up while the driver brakes.
	for side: float in [-1.0, 1.0]:
		var last := pad.road_height(Vector2.ZERO)
		for i in 321:
			var p := Vector2(side * (pad.half_width + 0.01 * i), 0.0)
			var location := pad.closest(p)
			var h := pad.contact_height(p, location, pad.surface(location))
			check(h <= last + 0.00001 and h >= last - 0.0015, "Gravel and grass must form a continuous shoulder")
			if i == 120:
				check(is_equal_approx(h, pad.road_height(p) + Track.GRAVEL_DROP), "Gravel shelf height")
			last = h
		check(is_equal_approx(last, pad.road_height(Vector2.ZERO) + Track.GRASS_DROP), "Shoulder must meet the grass mesh")

func _check_driver_feedback() -> void:
	for side: float in [-1.0, 1.0]:
		pad.kerb_side = side
		var kart := Kart.new(pad)
		var motion := DriverMotion.new()
		kart.reset(0.0)
		for tick in 60:
			kart.step(DT, side, 0.0, 1.0, false, true)
			motion.step(kart, DT)
		check(motion.displacement.length() < .0001 and is_zero_approx(motion.gaze_yaw),
			"Stationary pedal and steering inputs must leave the viewpoint still")
		kart.reset(0.0)
		kart.velocity = Vector2.UP * 16.0
		kart.axle_speed = 16.0 / Kart.RADIUS
		for tick in 55:
			kart.step(DT, side * .72, 0.0, .68, false, true)
			motion.step(kart, DT)
		check(motion.displacement.z < -.015 and side * motion.displacement.x < -.005,
			"Braking in a turn should load the driver forward and outwards")
		check(side * motion.gaze_yaw > .015 and absf(motion.rim_kick) < .0001,
			"Gaze should lead the turn without a kerb kick on smooth asphalt")
		kart.reset(0.0, side * 4.23)
		motion.reset()
		kart.velocity = Vector2.UP * 10.0
		kart.axle_speed = 10.0 / Kart.RADIUS
		var kick := 0.0
		var sound := 0.0
		for tick in 150:
			kart.step(DT, 0.0, .25, 0.0, false, true)
			motion.step(kart, DT)
			if kart.wheel_surfaces[3] != 1 and kart.wheel_surfaces[2] != 1:
				kick = maxf(kick, side * motion.rim_kick)
			sound = maxf(sound, motion.kerb_sound)
			check(motion.displacement.length() < .10 and absf(motion.rim_kick) < .12,
				"Driver travel and kickback must stay bounded over consecutive ribs")
		check(kick > .005 and sound > .50, "The first loaded front tyre must kick the rim toward its own side")
		motion.reset()
		check(motion.previous_displacement == Vector3.ZERO and motion.displacement == Vector3.ZERO and
			is_zero_approx(motion.previous_kick) and is_zero_approx(motion.kerb_sound), "Recovery should clear feedback")
