extends RefCounted

const Track = preload("res://scripts/track.gd")
const KartSetup = preload("res://scripts/kart_setup.gd")
const Tyre = preload("res://scripts/kart_tyre.gd")
enum Model { CLUB_125, CLUB_70 }
const MODEL_NAMES := {Model.CLUB_125: "Club 125", Model.CLUB_70: "Club 70"}

const MASS := 162.0
const YAW_INERTIA := 47.0
const WHEELBASE := 1.04
const MAX_STEER := 0.52
const FRONT := 0.59
const REAR := 0.45
const TRACK_FRONT := 1.17
const TRACK_REAR := 1.22
const RADIUS := 0.139
const FRONT_RADIUS := 0.128
# Effective radial tyre and frame compliance. The kart has no suspension arms.
const FRONT_SPRING := 33000.0
const REAR_SPRING := 42500.0
const FRONT_DAMPER := 600.0
const REAR_DAMPER := 750.0
const PITCH_INERTIA := 31.0
const ROLL_INERTIA := 22.0
const GEARS := 6.25
const REDLINE := 12000.0
const IDLE := 2080.0
const CG_HEIGHT := 0.266
const WHEEL_X := [-TRACK_FRONT * 0.5, TRACK_FRONT * 0.5, -TRACK_REAR * 0.5, TRACK_REAR * 0.5]
const WHEEL_F := [FRONT, FRONT, -REAR, -REAR]
# Rounded outline of nose, exposed wheels and rear protector (half width, forward).
const HULL := [Vector2(.42, .964), Vector2(.632, FRONT), Vector2(.683, -REAR), Vector2(.622, -.735)]
const ENGINE_RPM := [2000.0, 4000.0, 5500.0, 7000.0, 9000.0, 10500.0, 11500.0, 12100.0]
const ENGINE_NM := [4.0, 8.1, 10.0, 12.6, 17.5, 16.3, 14.0, 11.3]
const GRIP := [1.43, 1.06, 0.64, 0.58]
const WET_GRIP := [0.89, 0.57, 0.52, 0.34]
const RESISTANCE := [0.016, 0.043, 0.091, 0.12]
const BRAKE_TORQUE := 190.0 # Nm at the rear disc for the standard linkage
const AXLE_ONLY_INERTIA := 0.20
const WHEELSPIN_ON := 0.16
const WHEELSPIN_OFF := 0.12
const WHEELSPIN_DELAY := 0.058
# Clutch torque capacity once locked, relative to the peak engine torque.
const CLUTCH_HOLD := 1.08

const BASIC_RPM := [1400.0, 2200.0, 3000.0, 3800.0, 4500.0, 5100.0]
const BASIC_NM := [8.2, 13.2, 16.2, 16.8, 15.3, 12.0]

var setup := KartSetup.new()
var tyres: Array[Tyre] = [Tyre.new(true), Tyre.new(true), Tyre.new(false), Tyre.new(false)]
var brake_capacity := BRAKE_TORQUE
var _caster_gain := 1.0
var base_drive_ratio := GEARS
var _base_inertia := 0.60
var stock_speed_kph := 96.5
var model: Model
var title: String
var redline := REDLINE
var idle_rpm := IDLE
var drive_ratio := GEARS
var torque_rpm := ENGINE_RPM
var torque_nm := ENGINE_NM
# Engine speed held by the slipping clutch at full throttle, and where the clutch first bites.
var launch_rpm := 7600.0
var clutch_start := 2850.0
# Crank, clutch and rear axle inertia as seen at the axle; motoring torque at redline.
var axle_inertia := 0.60
var engine_brake_nm := 3.5
var track: Track
var p := Vector2.ZERO
var velocity := Vector2.ZERO
var heading := 0.0
var yaw_rate := 0.0
var steer := 0.0
var _key_travel := 0.0
var throttle := 0.0
var drive_limit := 1.0
var brake := 0.0
var brake_modulation := 0.0 # Released disc pressure as a fraction of full pedal travel.
var axle_speed := 0.0
var rpm := IDLE
var progress := Vector3.ZERO
var rear_slip := 0.0
var tyre_scrub := 0.0
var curb := 0.0
var hit := 0.0
var wetness := 0.0
var track_grip := 1.0
var wind_velocity := Vector2.ZERO
var acceleration := Vector2.ZERO
var ground_accel := Vector2.ZERO
var wheel_angles := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var wheel_spin := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var previous_spin := wheel_spin.duplicate()
var wheel_surfaces := PackedInt32Array([0, 0, 0, 0])
var wheel_heights := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var previous_heights := wheel_heights.duplicate()
var wheel_loads := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
# Height at the CG, nose-up pitch slope, right-side-up roll slope.
var chassis := Vector3.ZERO
var previous_chassis := Vector3.ZERO
var _chassis_rate := Vector3.ZERO
var _contact_initialized := false
var _long := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _grip := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _wheelspin_time := 0.0
var _clutch_scale := 0.0
var _slip_rpm_table := PackedFloat32Array()

func _init(layout: Track, selection := Model.CLUB_125) -> void:
	track = layout
	model = selection
	title = MODEL_NAMES[model]
	if model == Model.CLUB_70:
		redline = 5000.0
		idle_rpm = 1400.0
		base_drive_ratio = 3.62
		stock_speed_kph = 70.4
		torque_rpm = BASIC_RPM
		torque_nm = BASIC_NM
		launch_rpm = 3700.0
		clutch_start = 1720.0
		_base_inertia = 0.38
		engine_brake_nm = 5.5
		rpm = idle_rpm
	_build_clutch()
	apply_setup(setup)

func apply_setup(settings: KartSetup) -> void:
	setup = KartSetup.new(settings.values())
	var scale := setup.gearing / 100.0
	drive_ratio = base_drive_ratio * scale
	# Crank inertia reflected through the chain varies with ratio squared.
	axle_inertia = AXLE_ONLY_INERTIA + (_base_inertia - AXLE_ONLY_INERTIA) * scale * scale
	brake_capacity = BRAKE_TORQUE * setup.brake / 100.0
	_caster_gain = tan(deg_to_rad(setup.caster)) / tan(deg_to_rad(12.0))

func reset(s: float, lateral := 0.0, keep_heat := false) -> void:
	p = track.sample(s, lateral)
	var tangent: Vector2 = track.tangents[track.index_at(s)]
	heading = atan2(tangent.x, -tangent.y)
	velocity = Vector2.ZERO
	yaw_rate = 0.0
	steer = 0.0
	_key_travel = 0.0
	throttle = 0.0
	drive_limit = 1.0
	_wheelspin_time = 0.0
	brake = 0.0
	brake_modulation = 0.0
	axle_speed = 0.0
	rpm = idle_rpm
	progress = track.closest(p)
	rear_slip = 0.0
	tyre_scrub = 0.0
	curb = 0.0
	hit = 0.0
	acceleration = Vector2.ZERO
	ground_accel = Vector2.ZERO
	wheel_angles.fill(0.0)
	wheel_spin.fill(0.0)
	previous_spin.fill(0.0)
	_long.fill(0.0)
	for tyre in tyres:
		tyre.reset(wetness, keep_heat)
	_contact_initialized = false
	_sample_contacts(forward(), track.right(forward()))
	_update_wheel_loads(0.0, 0.0)

func forward() -> Vector2:
	return Vector2(sin(heading), -cos(heading))

func brake_lock() -> float:
	var slip := minf(-tyres[2].slip_ratio, -tyres[3].slip_ratio)
	return smoothstep(0.12, 0.72, slip) * smoothstep(1.0, 6.0, velocity.dot(forward())) * smoothstep(0.0, 0.25, brake)

func torque_at(engine_rpm: float) -> float:
	for i in range(1, torque_rpm.size()):
		if engine_rpm <= torque_rpm[i]:
			return lerpf(torque_nm[i - 1], torque_nm[i], clampf(inverse_lerp(torque_rpm[i - 1], torque_rpm[i], engine_rpm), 0.0, 1.0))
	return torque_nm.back()

func _build_clutch() -> void:
	# A centrifugal clutch passes torque that grows with the square of engine speed. Scale the
	# curve so that full throttle against the slipping clutch settles the engine at launch_rpm.
	var peak: float = torque_nm.max()
	var hold := CLUTCH_HOLD * peak
	var lock_squared := clutch_start * clutch_start + (launch_rpm * launch_rpm - clutch_start * clutch_start) * hold / torque_at(launch_rpm)
	var lock := sqrt(lock_squared)
	_clutch_scale = hold / (lock_squared - clutch_start * clutch_start)
	# While it slips the engine sits where its torque equals what the clutch can pass.
	for entry in 65:
		var throttle := float(entry) / 64.0
		var low := clutch_start
		var high := lock
		for _iteration in 24:
			var mid := 0.5 * (low + high)
			if throttle * torque_at(mid) > _clutch_capacity(mid):
				low = mid
			else:
				high = mid
		_slip_rpm_table.append(0.5 * (low + high))

func _clutch_capacity(engine_rpm: float) -> float:
	return _clutch_scale * maxf(engine_rpm * engine_rpm - clutch_start * clutch_start, 0.0)

func _slip_rpm(throttle: float) -> float:
	if throttle <= 0.0:
		return idle_rpm
	var at := clampf(throttle, 0.0, 1.0) * 64.0
	var low := mini(floori(at), 63)
	return lerpf(_slip_rpm_table[low], _slip_rpm_table[low + 1], at - low)

# Reserve part of the rear friction circle for the current longitudinal force.
func _steering_grip(speed: float) -> float:
	var grip := (_grip[2] + _grip[3]) * 0.5
	var usage := absf(tyres[2].fx + tyres[3].fx) / maxf(1.0, tyres[2].capacity + tyres[3].capacity)
	var reserve := sqrt(maxf(0.28, 1.0 - usage * usage))
	return grip * lerpf(1.0, reserve, smoothstep(5.0, 12.0, speed))

# Since a key or stick cannot transmit aligning torque, unwind the rack as the
# loaded rear tyre starts to slide. This only affects requested steering travel.
func _steering_range(turn: float, limit: float, forward_speed: float) -> float:
	if forward_speed < 2.5 or is_zero_approx(turn):
		return limit
	if yaw_rate * turn < 0.0:
		# Countersteer needs enough lock to point back into the slide.
		var drift := forward().angle_to(velocity) * signf(turn)
		return minf(MAX_STEER, limit + maxf(0.0, drift - 0.045) * 0.75)
	var left := tyres[2]
	var right := tyres[3]
	var capacity := maxf(1.0, left.capacity + right.capacity)
	var angle := -(left.slip_angle * left.capacity + right.slip_angle * right.capacity) * signf(turn) / capacity
	var usage := maxf(0.0, left.fx + right.fx) / capacity
	var onset := lerpf(0.094, 0.030, smoothstep(0.24, 0.84, usage))
	var fade := smoothstep(onset, onset * 1.88, angle)
	return limit * (1.0 - 0.94 * fade)

func _steering(delta: float, turn: float, speed: float, forward_speed: float, digital: bool) -> void:
	if not digital:
		_key_travel = 0.0
		var wanted := turn * _steering_range(turn, stick_limit(speed), forward_speed)
		var rate := 2.8 if absf(wanted) > absf(steer) else 4.4
		steer = move_toward(steer, wanted, delta * rate)
		return

	var rear_grip := _steering_grip(speed)
	var low_speed := 1.0 - smoothstep(7.0, 12.0, speed)
	var fast_budget := lerpf(1.02, .69, smoothstep(18.0, 31.0, speed))
	var budget := lerpf(fast_budget, lerpf(1.20, 1.57, wetness), low_speed)
	var geometric_angle := atan2(WHEELBASE * 9.81 * rear_grip * budget, speed * speed)
	var limit := _steering_range(turn, minf(lerpf(MAX_STEER, .60, low_speed), geometric_angle), forward_speed)
	if turn * _key_travel <= 0.0:
		_key_travel = 0.0
	_key_travel = move_toward(_key_travel, turn, delta * lerpf(3.35, 5.8, low_speed))
	var initial_gain := lerpf(.32, .44, low_speed)
	var demand := _key_travel * lerpf(initial_gain, 1.0, absf(_key_travel))
	var target := limit * demand
	# Add tyre slip angle when the kart runs wide, then unwind it as the nose rotates.
	var wanted_yaw := tan(target) * forward_speed / WHEELBASE
	var yaw_shortfall := signf(demand) * (wanted_yaw - yaw_rate)
	var extra_lock := clampf(.075 * yaw_shortfall, -limit, .06)
	target += demand * smoothstep(7.0, 13.0, forward_speed) * extra_lock
	# The rack still has to travel back through centre when releasing or reversing.
	var rack_rate := maxf(limit * 9.0, absf(steer) * 14.0)
	steer = move_toward(steer, target, rack_rate * delta)

# A thumb stick has no feel for speed, so full travel maps onto a share of the steering angle
# that would load the rear tyres to their grip limit. The settled range is wider once the kart
# is moving, and narrows again near top speed.
func stick_limit(speed: float) -> float:
	var rear_grip := _steering_grip(speed)
	var slow_share := lerpf(0.80, 1.04, smoothstep(5.0, 7.8, speed))
	var share := lerpf(slow_share, 1.64, smoothstep(6.0, 15.0, speed)) - 0.18 * smoothstep(20.0, 27.0, speed)
	share *= 1.0 - 0.20 * wetness * smoothstep(10.0, 20.0, speed)
	return minf(MAX_STEER, atan2(WHEELBASE * 9.81 * rear_grip * share, speed * speed))

func step(delta: float, turn: float, gas: float, pedal: float, reverse: bool, digital: bool, keyboard_throttle := false) -> void:
	var f := forward()
	var r := track.right(f)
	var speed := velocity.length()
	var f_speed := velocity.dot(f)
	var r_speed := velocity.dot(r)
	hit = move_toward(hit, 0.0, delta * 3.8)
	_sample_contacts(f, r)
	_steering(delta, turn, speed, f_speed, digital)
	var gas_target := 0.0 if reverse else gas
	if keyboard_throttle:
		gas_target *= 1.0 - pedal
	var throttle_rise := 2.6 if keyboard_throttle else 5.3
	throttle = move_toward(throttle, gas_target, delta * (throttle_rise if gas_target > throttle else 10.0))
	# Build pedal force progressively on approach, but take up the brakes
	# immediately for hill holding and release quickly on corner entry.
	var brake_rate := 7.5 if pedal > brake and speed > 1.0 else 15.0
	if not setup.brake_assist:
		brake_rate = 11.0
	brake = move_toward(brake, pedal, delta * brake_rate)
	if throttle <= 0.0 or reverse or (not keyboard_throttle and gas > 0.0):
		drive_limit = 1.0
		_wheelspin_time = 0.0

	# Caster pushes down the inside front and unloads the inside rear,
	# helping the fixed rear axle turn.
	var jacking := clampf(300.0 * tan(steer) * _caster_gain, -160.0, 160.0) * smoothstep(1.0, 8.0, absf(f_speed))
	_update_wheel_loads(delta, jacking)
	_prepare_tyres(delta, f_speed, r_speed)
	_solve_axle(delta, _drive_torque(delta, f_speed, reverse))
	var left_slip := _slip(axle_speed, 2)
	var right_slip := _slip(axle_speed, 3)
	rear_slip = maxf(absf(left_slip), absf(right_slip))
	var traction_enabled := keyboard_throttle and not reverse and f_speed > -0.2 and pedal < 0.02 and brake < 0.05
	# The unloaded inside tyre of a rigid axle often scrubs without wheelspin.
	_update_traction(delta, minf(left_slip, right_slip), traction_enabled)
	_integrate_forces(delta, f, r)
	_wall()

# Shared by the contact patches, the rendered steering and saved lap replays.
static func front_angle(tangent: float, x: float) -> float:
	return atan(tangent * WHEELBASE / (WHEELBASE - x * tangent))

func _prepare_tyres(delta: float, f_speed: float, r_speed: float) -> void:
	var curb_count := 0
	var tangent := tan(steer)
	for i in 4:
		var x: float = WHEEL_X[i]
		var z: float = WHEEL_F[i]
		# Ackermann geometry makes the two front contact patches follow different radii.
		var angle := front_angle(tangent, x) if i < 2 else 0.0
		wheel_angles[i] = angle
		var c := cos(angle)
		var s := sin(angle)
		var along := f_speed - x * yaw_rate
		var across := r_speed + z * yaw_rate
		_long[i] = along * c + across * s
		tyres[i].prepare(delta, _long[i], across * c - along * s, wheel_loads[i], _grip[i])
		if wheel_surfaces[i] == 1:
			curb_count += 1
	curb = move_toward(curb, float(curb_count) / 2.0, delta * 8.0)

func _drive_torque(delta: float, f_speed: float, reverse: bool) -> float:
	var coupled_rpm := absf(axle_speed) * drive_ratio * 60.0 / TAU
	# Once the axle spins faster than the slipping clutch would hold the engine, they lock together.
	rpm = lerpf(rpm, maxf(coupled_rpm, _slip_rpm(throttle)), 1.0 - exp(-delta * 15.0))
	var limiter := 1.0 - smoothstep(redline * (1.0 - 290.0 / REDLINE), redline * (1.0 + 80.0 / REDLINE), rpm)
	# Below engagement speed the engine can rev freely without moving the kart.
	var output := minf(torque_at(rpm) * throttle * limiter * drive_limit, _clutch_capacity(rpm))
	var drive_torque := output * drive_ratio * 0.94
	if throttle < 0.11 and coupled_rpm > idle_rpm and engine_brake_nm > 0.0:
		# On a closed throttle the wheels motor the engine through whatever bite the clutch has.
		var motoring := engine_brake_nm * (coupled_rpm - idle_rpm) / (redline - idle_rpm)
		var bite := minf(1.0, _clutch_capacity(coupled_rpm) / motoring)
		drive_torque -= signf(axle_speed) * (1.0 - throttle / 0.11) * motoring * bite * drive_ratio
	if reverse and f_speed < 1.1:
		drive_torque = -41.0 * (1.0 - smoothstep(2.3, 4.1, -f_speed))
	return drive_torque

# Back off the rear disc as the tyres run out of lateral reserve. The
# shaft speed is still solved freely. The pedal can never *add* drive.
func _disc_torque(delta: float, drive_torque: float) -> float:
	var requested := brake_capacity * brake
	var speed := 0.5 * (_long[2] + _long[3])
	if not setup.brake_assist or requested <= 0.0 or speed < 1.0:
		return requested
	var load := tyres[2].capacity + tyres[3].capacity
	# A bouncing rear axle has no ground speed reference while airborne.
	# Release the disc until contact returns so it cannot land locked.
	if load < 1.0:
		return 0.0
	var supported := (_long[2] * tyres[2].capacity + _long[3] * tyres[3].capacity) / load
	var grip := maxf(0.1, 0.5 * (_grip[2] + _grip[3]))
	var predicted := absf(tan(steer)) * speed * speed / WHEELBASE
	var lateral := maxf(absf(ground_accel.x), absf(yaw_rate) * speed)
	var demand := maxf(0.48 * predicted, lateral) / (grip * 9.81)
	var slide := absf(tyres[2].slip_angle * tyres[2].capacity + tyres[3].slip_angle * tyres[3].capacity) / load
	var turn := maxf(smoothstep(0.02, 0.68, demand), smoothstep(0.008, 0.075, slide))
	var target := lerpf(0.145, 0.020, turn)
	var floor_speed := maxf(0.0, supported * (1.0 - target)) / RADIUS
	# Solve the same torque balance at the target slip to find the disc
	# torque the loaded axle can sustain, including inertia and engine drag.
	var safe := clampf(_axle_torque(floor_speed, drive_torque, delta), 0.0, requested)
	return lerpf(requested, safe, smoothstep(1.0, 3.0, speed))

func _solve_axle(delta: float, drive_torque: float) -> void:
	# Both rear wheels share one angular velocity. Solve the tire reactions implicitly
	# so a brake lock or an almost stationary axle stays stable at the fixed time step.
	var brake_torque := _disc_torque(delta, drive_torque)
	brake_modulation = clampf(brake - brake_torque / brake_capacity, 0.0, brake)
	var residual := _axle_torque(0.0, drive_torque, delta)
	if absf(residual) <= brake_torque:
		axle_speed = 0.0
	else:
		var signed_brake := signf(residual) * brake_torque
		var low := minf(axle_speed, minf(_long[2], _long[3]) / RADIUS) - 65.0
		var high := maxf(axle_speed, maxf(_long[2], _long[3]) / RADIUS) + 65.0
		# Thirty halvings leave the tyre forces converged to a fraction of a newton. Thirteen used
		# to leave the axle speed in 0.016 rad/s steps, noise as large as the forces on a kart that
		# is only creeping along a slope.
		for i in 30:
			var mid := (low + high) * 0.5
			if _axle_torque(mid, drive_torque - signed_brake, delta) > 0:
				low = mid
			else:
				high = mid
		axle_speed = (low + high) * 0.5

func _integrate_forces(delta: float, f: Vector2, r: Vector2) -> void:
	var force := Vector2.ZERO
	var moment := 0.0
	tyre_scrub = 0.0
	for i in 4:
		var tyre := tyres[i]
		var rolling: float = wheel_loads[i] * RESISTANCE[wheel_surfaces[i]] * clampf(_long[i] / 0.40, -1.0, 1.0)
		tyre.resolve(delta, axle_speed * RADIUS if i >= 2 else _long[i], rolling, wetness)
		var scrub := maxf(smoothstep(0.085, 0.36, absf(tyre.slip_angle)), smoothstep(0.10, 0.66, absf(tyre.slip_ratio)))
		var road_contact := clampf(wheel_loads[i] / 400.0, 0.0, 1.0) if wheel_surfaces[i] <= 1 else 0.0
		tyre_scrub = maxf(tyre_scrub, road_contact * scrub)
		var fx := tyre.fx - rolling
		var fy := tyre.fy
		var angle: float = wheel_angles[i]
		var wheel_force := Vector2(fy * cos(angle) + fx * sin(angle), fx * cos(angle) - fy * sin(angle))
		force += wheel_force
		moment += wheel_force.x * WHEEL_F[i] - wheel_force.y * WHEEL_X[i]
		var spin := axle_speed if i >= 2 else _long[i] / FRONT_RADIUS
		previous_spin[i] = wheel_spin[i]
		wheel_spin[i] = fposmod(wheel_spin[i] + spin * delta, TAU)
	var air_velocity := velocity - wind_velocity
	var drag := 0.49 * air_velocity.length() * air_velocity
	var planar_force := (f * force.y + r * force.x - drag)
	var slope := Vector2(
		track.terrain_height(p + Vector2(0.5, 0)) - track.terrain_height(p - Vector2(0.5, 0)),
		track.terrain_height(p + Vector2(0, 0.5)) - track.terrain_height(p - Vector2(0, 0.5)))
	# Once the axle stops, static contact can hold the kart on a bank. A
	# velocity-based slip curve alone would require it to creep to do so.
	if _can_hold(drag + MASS * 9.81 * slope, f, r):
		velocity = Vector2.ZERO
		yaw_rate = 0.0
		acceleration = Vector2.ZERO
		ground_accel = ground_accel.lerp(Vector2(slope.dot(r), slope.dot(f)) * 9.81, 0.21)
		return
	ground_accel = ground_accel.lerp(Vector2(planar_force.dot(r), planar_force.dot(f)) / MASS, 0.21)
	var world_accel := planar_force / MASS - 9.81 * slope
	acceleration = Vector2(world_accel.dot(r), world_accel.dot(f))
	velocity += world_accel * delta
	yaw_rate += moment / YAW_INERTIA * delta
	yaw_rate *= exp(-delta * 0.15)
	heading = wrapf(heading + yaw_rate * delta, -PI, PI)
	p += velocity * delta

func _can_hold(required: Vector2, f: Vector2, r: Vector2) -> bool:
	if brake <= 0.0 or axle_speed != 0.0 or throttle > 0.0:
		return false
	if velocity.length_squared() > 0.0025 or absf(yaw_rate) > 0.05:
		return false
	var along := required.dot(f)
	var across := required.dot(r)
	var front_side := absf(across * REAR / WHEELBASE)
	var rear_force := Vector2(along, across * FRONT / WHEELBASE)
	return (absf(along) * RADIUS <= brake * brake_capacity
		and front_side <= tyres[0].capacity + tyres[1].capacity
		and rear_force.length() <= tyres[2].capacity + tyres[3].capacity)

func _sample_contacts(f: Vector2, r: Vector2) -> void:
	for i in 4:
		var patch := p + r * float(WHEEL_X[i]) + f * float(WHEEL_F[i])
		var location := track.closest(patch)
		wheel_surfaces[i] = track.surface(location)
		_grip[i] = _surface_grip(wheel_surfaces[i], location.y)
		previous_heights[i] = wheel_heights[i]
		wheel_heights[i] = track.contact_height(patch, location, wheel_surfaces[i])
	if not _contact_initialized:
		var front := 0.5 * (wheel_heights[0] + wheel_heights[1])
		var rear := 0.5 * (wheel_heights[2] + wheel_heights[3])
		chassis = Vector3((front * REAR + rear * FRONT) / WHEELBASE, (front - rear) / WHEELBASE,
			0.5 * ((wheel_heights[1] - wheel_heights[0]) / TRACK_FRONT + (wheel_heights[3] - wheel_heights[2]) / TRACK_REAR))
		previous_heights = wheel_heights.duplicate()
		_chassis_rate = Vector3.ZERO
		_contact_initialized = true

func _update_wheel_loads(delta: float, jacking: float) -> void:
	previous_chassis = chassis
	var weight := MASS * 9.81
	var force := -weight
	var pitch_moment := MASS * CG_HEIGHT * ground_accel.y
	var roll_moment := MASS * CG_HEIGHT * ground_accel.x
	for i in 4:
		var front := i < 2
		var lever := Vector3(1.0, WHEEL_F[i], WHEEL_X[i])
		var compression := wheel_heights[i] - chassis.dot(lever)
		# Limit the road input rate at sharp edges to approximate a finite contact patch.
		var road_rate := clampf((wheel_heights[i] - previous_heights[i]) / delta, -2.5, 2.5) if delta > 0.0 else 0.0
		var load := 0.5 * weight * (REAR if front else FRONT) / WHEELBASE
		load += jacking * signf(lever.z) * (1.0 if front else -1.0)
		load += (FRONT_SPRING if front else REAR_SPRING) * compression
		load += (FRONT_DAMPER if front else REAR_DAMPER) * (road_rate - _chassis_rate.dot(lever))
		wheel_loads[i] = maxf(0.0, load)
		force += wheel_loads[i]
		pitch_moment += wheel_loads[i] * lever.y
		roll_moment += wheel_loads[i] * lever.z
	_chassis_rate += Vector3(force / MASS, pitch_moment / PITCH_INERTIA, roll_moment / ROLL_INERTIA) * delta
	chassis += _chassis_rate * delta

func _update_traction(delta: float, driven_slip: float, enabled: bool) -> void:
	if not enabled:
		_wheelspin_time = 0.0
		return
	if driven_slip > WHEELSPIN_ON:
		_wheelspin_time = minf(WHEELSPIN_DELAY, _wheelspin_time + delta)
		if _wheelspin_time >= WHEELSPIN_DELAY:
			var cut_rate := lerpf(3.0, 11.0, smoothstep(WHEELSPIN_ON, 0.43, driven_slip))
			drive_limit = move_toward(drive_limit, 0.24, delta * cut_rate)
	else:
		_wheelspin_time = 0.0
		if driven_slip < WHEELSPIN_OFF:
			drive_limit = move_toward(drive_limit, 1.0, delta * 1.7)

func _slip(omega: float, i: int) -> float:
	return tyres[i].ratio(omega * RADIUS)

func _surface_grip(surface: int, lateral: float) -> float:
	if surface > 1:
		return lerpf(GRIP[surface], WET_GRIP[surface], wetness)
	# On slicks the rubbered-in strip loses more grip in the rain.
	var rubber := 1.0 - smoothstep(0.35, 2.6, absf(lateral))
	var local_wet := wetness * (0.79 + 0.21 * rubber)
	return track_grip * lerpf(GRIP[surface], WET_GRIP[surface], local_wet)

func _tyre_long(omega: float, i: int) -> float:
	return tyres[i].longitudinal(omega * RADIUS)

func _axle_torque(omega: float, applied: float, delta: float) -> float:
	return (axle_speed - omega) * axle_inertia / delta + applied - RADIUS * (_tyre_long(omega, 2) + _tyre_long(omega, 3))

func _wall() -> void:
	progress = track.closest(p)
	var side := signf(progress.y)
	var travel: Vector2 = track.tangents[int(progress.z)]
	var normal := track.right(travel) * side
	var wall := track.barrier_width_at(progress.x, side)
	if absf(progress.y) < wall - 1.20:
		return
	# Straight rail runs cut across curves, so measure the real surface once the kart is close.
	wall = track.rail_reach(p - normal * absf(progress.y), normal, progress.x, side)
	var f := forward()
	var r := track.right(f)
	var nx := normal.dot(r)
	var nz := normal.dot(f)
	var reach := -INF
	var contact := Vector2.ZERO
	for corner: Vector2 in HULL:
		# Each corner meets the rail where it stands, which matters where the rail changes width.
		var distance := corner.x * absf(nx) + corner.y * nz - track.barrier_width_at(progress.x + corner.x * r.dot(travel) + corner.y * f.dot(travel), side)
		if distance > reach:
			reach = distance
			# A square-on bumper strike spans both ends, so its resultant is central.
			contact = r * corner.x * clampf(nx / 0.05, -1.0, 1.0) + f * corner.y
	var depth := absf(progress.y) + reach + 0.043 + track.barrier_width_at(progress.x, side) - wall
	if depth <= 0.0:
		return
	p -= normal * (depth + 0.001)
	var spin_velocity := track.right(contact)
	var outward := (velocity + yaw_rate * spin_velocity).dot(normal)
	if outward > 0.0:
		var lever := contact.cross(normal)
		var impulse := outward * 1.12 / (1.0 / MASS + lever * lever / YAW_INERTIA)
		velocity -= normal * (impulse / MASS)
		yaw_rate -= lever * impulse / YAW_INERTIA
		var tangent := track.right(normal)
		var slide := (velocity + yaw_rate * spin_velocity).dot(tangent)
		var tangent_lever := contact.cross(tangent)
		var friction := clampf(slide / (1.0 / MASS + tangent_lever * tangent_lever / YAW_INERTIA), -0.38 * impulse, 0.38 * impulse)
		velocity -= tangent * friction / MASS
		yaw_rate -= tangent_lever * friction / YAW_INERTIA
		hit = maxf(hit, clampf(outward / 10.0, 0.05, 1.0))
	progress = track.closest(p)
