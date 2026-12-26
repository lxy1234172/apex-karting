extends RefCounted

const KartPhysics = preload("res://scripts/kart_physics.gd")

# Motion of the upper body relative to the seat, in kart-local metres.
var displacement := Vector3.ZERO
var previous_displacement := Vector3.ZERO
var _velocity := Vector3.ZERO
var gaze_yaw := 0.0
var previous_gaze := 0.0
var rim_kick := 0.0
var previous_kick := 0.0
var _rim_rate := 0.0
var kerb_sound := 0.0

func reset() -> void:
	displacement = Vector3.ZERO
	previous_displacement = Vector3.ZERO
	_velocity = Vector3.ZERO
	gaze_yaw = 0.0
	previous_gaze = 0.0
	rim_kick = 0.0
	previous_kick = 0.0
	_rim_rate = 0.0
	kerb_sound = 0.0

func step(kart: KartPhysics, dt: float) -> void:
	previous_displacement = displacement
	previous_gaze = gaze_yaw
	previous_kick = rim_kick
	var support := 0.0
	var front_twist := 0.0
	var loudest := 0.0
	for i in 4:
		support += kart.wheel_loads[i]
		if kart.wheel_surfaces[i] == 1:
			var rise := clampf((kart.wheel_heights[i] - kart.previous_heights[i]) / dt, -2.5, 2.5)
			var impulse := rise * clampf(kart.wheel_loads[i] / 400.0, 0.0, 1.5)
			loudest = maxf(loudest, absf(impulse))
			if i < 2:
				front_twist += impulse * signf(KartPhysics.WHEEL_X[i])
	var vertical_accel := support / KartPhysics.MASS - 9.81
	var inertia := Vector3(-kart.ground_accel.x, -vertical_accel, kart.ground_accel.y)
	# Damped seat/neck response, integrated once per physics tick in both views.
	inertia = inertia.clamp(Vector3(-14, -19, -10), Vector3(14, 16, 8))
	_velocity += (inertia - displacement * Vector3(245, 440, 168) - _velocity * Vector3(26, 28, 20)) * dt
	displacement += _velocity * dt
	var look_into_turn := clampf(kart.yaw_rate * .17, -.14, .14) * smoothstep(1.0, 6.0, kart.velocity.dot(kart.forward()))
	gaze_yaw = lerpf(gaze_yaw, look_into_turn, 1.0 - exp(-dt * 8.5))
	_rim_rate += (front_twist * 49.0 - 970.0 * rim_kick - 32.0 * _rim_rate) * dt
	rim_kick += _rim_rate * dt
	kerb_sound = maxf(kerb_sound * exp(-dt * 17.0), clampf(loudest / 1.75, 0.0, 1.0))
