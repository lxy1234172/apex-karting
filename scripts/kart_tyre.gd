extends RefCounted

# One contact patch. Positive Fx is traction, positive Fy pushes to the right.
# The implicit axle solver probes this tyre repeatedly, so only prepare() and
# resolve() may advance its state. All distances, speeds and forces are SI.
const LONG_STIFFNESS := 10.5
const FRONT_STIFFNESS := 8.2
const REAR_STIFFNESS := 10.8
const FRONT_RELAXATION := 0.16
const REAR_RELAXATION := 0.20
const HEAT_CAPACITY := 610.0 # J/K, effective tread layer

var temperature := 40.0
var slip_angle := 0.0
var slip_ratio := 0.0
var capacity := 0.0
var fx := 0.0
var fy := 0.0
var _side_demand := 0.0
var _speed := 0.0
var _side_speed := 0.0
var _front: bool

func _init(front: bool) -> void:
	_front = front

func reset(wetness: float, keep_heat: bool) -> void:
	slip_angle = 0.0
	slip_ratio = 0.0
	capacity = 0.0
	fx = 0.0
	fy = 0.0
	_side_demand = 0.0
	_speed = 0.0
	_side_speed = 0.0
	if not keep_heat:
		temperature = lerpf(40.0, 26.0, wetness)

func prepare(dt: float, speed: float, side_speed: float, load: float, friction: float) -> void:
	_speed = speed
	_side_speed = side_speed
	# Tread deformation builds over distance. At walking pace use a viscous
	# response instead of integrating a nearly frozen steering force at rest.
	var target := atan2(side_speed, maxf(absf(speed), 1.65))
	var relaxation := FRONT_RELAXATION if _front else REAR_RELAXATION
	var memory := exp(-absf(speed) * dt / relaxation) * smoothstep(1.5, 5.0, absf(speed))
	slip_angle = lerpf(target, slip_angle, memory) if load > 0.0 else 0.0
	var stiffness := FRONT_STIFFNESS if _front else REAR_STIFFNESS + 2.6 * smoothstep(0.024, 0.095, absf(slip_angle))
	_side_demand = -stiffness * slip_angle
	var cold := 1.0 - smoothstep(18.0, 45.0, temperature)
	var hot := smoothstep(72.0, 112.0, temperature)
	var grip := friction * (1.0 - 0.09 * cold - 0.17 * hot)
	# The wider rear slicks tolerate slightly more shear under the heavier axle.
	capacity = grip * (1.0 if _front else 1.045) * load * pow(maxf(load, 150.0) / 400.0, -0.12)

func ratio(tread_speed: float) -> float:
	return (tread_speed - _speed) / maxf(2.2, maxf(absf(_speed), absf(tread_speed)))

# Project both slip demands onto one saturating force curve. The resulting
# vector can never exceed mu * Fz after load and temperature correction.
func _scale(long_demand: float) -> float:
	var demand := sqrt(long_demand * long_demand + _side_demand * _side_demand)
	if demand < 0.00001:
		return capacity
	# Fade follows actual slip, independent of the axle's cornering stiffness.
	var slip := sqrt(long_demand * long_demand / (LONG_STIFFNESS * LONG_STIFFNESS) + 2.25 * slip_angle * slip_angle)
	var sliding := 1.0 - 0.16 * smoothstep(0.19, 0.97, slip)
	return capacity * tanh(demand) / demand * sliding

func longitudinal(tread_speed: float) -> float:
	var demand := LONG_STIFFNESS * ratio(tread_speed)
	return demand * _scale(demand)

func resolve(dt: float, tread_speed: float, rolling_loss: float, wetness: float) -> void:
	slip_ratio = ratio(tread_speed)
	var demand := LONG_STIFFNESS * slip_ratio
	var scale_factor := _scale(demand)
	fx = demand * scale_factor
	fy = _side_demand * scale_factor
	# Only dissipated power heats the rubber. Water increases heat rejection.
	var scrub_power := maxf(0.0, fx * (tread_speed - _speed) - fy * _side_speed)
	var heating := 0.50 * scrub_power + 0.80 * absf(rolling_loss * _speed)
	var ambient := lerpf(24.0, 16.0, wetness)
	var cooling := (temperature - ambient) * (1.2 + 0.13 * absf(_speed) + 4.5 * wetness)
	temperature = clampf(temperature + dt * (heating - cooling) / HEAT_CAPACITY, ambient, 145.0)
