extends SceneTree

const Tyre = preload("res://scripts/kart_tyre.gd")
const Kart = preload("res://scripts/kart_physics.gd")
const Setup = preload("res://scripts/kart_setup.gd")
const Pad = preload("res://tests/keyboard_handling.gd").SkidPad
const DT := 1.0 / 120.0

class Hill extends Pad:
	func terrain_height(p: Vector2) -> float:
		return p.x * 0.024 + p.y * 0.06

var failures := 0
var level := Pad.new()

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	_check_forces()
	_check_heat()
	_check_brake_and_clutch()
	_check_hill()
	_check_setup()
	_check_corner_exits()
	if failures == 0:
		print("Combined forces, tyre response, heat, clutch, hill hold and setup checks passed.")
	quit(0 if failures == 0 else 1)

func _check_forces() -> void:
	var tyre := Tyre.new(false)
	tyre.prepare(DT, 15.0, 2.0, 400.0, 1.4)
	var initial := tyre.slip_angle
	for tick in 30:
		tyre.prepare(DT, 15.0, 2.0, 400.0, 1.4)
	_check(initial > 0.0 and initial < 0.8 * tyre.slip_angle, "Lateral force must build over a finite contact length")
	tyre.resolve(DT, 15.0, 0.0, 0.0)
	var rolling := absf(tyre.fy)
	tyre.resolve(DT, 0.0, 0.0, 0.0)
	_check(tyre.fx < 0.0 and absf(tyre.fy) < 0.30 * rolling, "A locked rear tyre must lose most of its cornering force")
	tyre.resolve(DT, 25.0, 0.0, 0.0)
	_check(tyre.fx > 0.0 and absf(tyre.fy) < 0.55 * rolling, "Wheelspin must consume lateral grip")
	for speed: float in [-16.0, 0.0, 0.2, 15.0, 29.0]:
		for side: float in [-8.0, 0.0, 3.0, 17.0]:
			for load: float in [0.0, 10.0, 340.0, 790.0]:
				tyre.prepare(DT, speed, side, load, 1.25)
				for tread in range(-30, 31, 3):
					var heat := tyre.temperature
					var probe := tyre.longitudinal(tread)
					_check(tyre.temperature == heat, "Probing the implicit axle must not advance the thermal state")
					tyre.resolve(DT, tread, 0.0, 0.0)
					_check(is_equal_approx(probe, tyre.fx), "Axle torque and body acceleration must use the same force")
					_check(is_finite(tyre.fx + tyre.fy) and Vector2(tyre.fx, tyre.fy).length() <= tyre.capacity + 0.001,
						"Combined force exceeded contact capacity")
					if load == 0.0:
						_check(tyre.fy == 0.0 and tyre.fx == 0.0 and tyre.slip_angle == 0.0, "Airborne tyres must unload")

func _check_heat() -> void:
	var rolling := Tyre.new(false)
	var sliding := Tyre.new(false)
	var rain := Tyre.new(false)
	for tick in 1200:
		for tyre: Tyre in [rolling, sliding, rain]:
			tyre.prepare(DT, 16.0, 0.0, 430.0, 1.35)
			tyre.resolve(DT, 0.0 if tyre == sliding else 16.0, 6.0, 1.0 if tyre == rain else 0.0)
	_check(sliding.temperature > rolling.temperature + 20.0, "Slip work should heat the tread more than free rolling")
	_check(rain.temperature < rolling.temperature - 1.0, "Rain must remove heat faster")
	var grip := []
	for temp in [20.0, 55.0, 110.0]:
		rolling.temperature = temp
		rolling.prepare(DT, 16.0, 0.0, 430.0, 1.35)
		grip.append(rolling.capacity)
	_check(grip[0] < grip[1] and grip[2] < grip[1], "A cold or overheated slick should have less grip")
	var kart := Kart.new(level)
	kart.tyres[3].temperature = 92.0
	kart.reset(0.0, 0.0, true)
	_check(kart.tyres[3].temperature == 92.0, "Recovery should not grant fresh rubber")
	kart.reset(0.0)
	_check(kart.tyres[3].temperature == 40.0, "New sessions should start from repeatable temperatures")

func _check_brake_and_clutch() -> void:
	var kart := Kart.new(level)
	kart.step(DT, 0.0, 1.0, 0.0, false, true, true)
	_check(kart.rpm < kart.clutch_start and kart.axle_speed == 0.0, "A disengaged clutch must transmit no drive")
	for preset: String in ["标准", "雨地"]:
		# Isolate the mechanical linkage, independent of automatic pressure relief.
		var mechanical := Setup.new(Setup.PRESETS[preset])
		mechanical.brake_assist = false
		kart.apply_setup(mechanical)
		kart.wetness = 1.0
		kart.reset(0.0)
		kart.velocity = kart.forward() * 20.0
		kart.axle_speed = 20.0 / Kart.RADIUS
		kart.rpm = kart.axle_speed * kart.drive_ratio * 60.0 / TAU
		var peak_lock := 0.0
		for tick in 240:
			kart.step(DT, 0, 0, 1, false, false)
			peak_lock = maxf(peak_lock, kart.brake_lock())
		_check(peak_lock > 0.9 if preset == "标准" else peak_lock < 0.25, "Rear brake leverage should change wet lockup risk: " + preset)

func _check_hill() -> void:
	var kart := Kart.new(Hill.new())
	kart.reset(0.0)
	var parked := kart.p
	for tick in 600:
		kart.step(DT, 0, 0, 1, false, true)
	_check(kart.p == parked and kart.velocity == Vector2.ZERO, "Brakes should hold a stationary kart on a banked grade")
	for tick in 240:
		kart.step(DT, 0, 0, 0, false, true)
	_check(kart.p.distance_to(parked) > 0.25, "Releasing the pedal should let gravity move the kart")

func _check_setup() -> void:
	for model: Kart.Model in Kart.Model.values():
		var launch := []
		var top := []
		for preset: String in ["短道", "标准", "高速"]:
			var kart := Kart.new(level, model)
			kart.apply_setup(Setup.new(Setup.PRESETS[preset]))
			for tick in 4200:
				kart.step(DT, 0, 1, 0, false, true, true)
				if tick == 479:
					launch.append(kart.velocity.length())
			top.append(kart.velocity.length() * 3.6)
		print("%s, sprint / stock / long gearing, km/h: %s" % [Kart.MODEL_NAMES[model], top])
		_check(launch[0] > launch[1] and launch[1] > launch[2], "Short gearing should improve launch")
		_check(top[0] < top[1] and top[1] < top[2], "Taller gearing should raise the terminal speed")
	for side in [-1, 1]:
		var loads := []
		for caster in [8, 12, 16]:
			var kart := Kart.new(level)
			kart.apply_setup(Setup.new({"caster": caster}))
			kart.velocity = kart.forward() * 8.0
			kart.axle_speed = 8.0 / Kart.RADIUS
			kart.steer = side * 0.14
			kart.step(DT, side, 0, 0, false, false)
			loads.append(kart.wheel_loads[3 if side > 0 else 2])
		_check(loads[0] > loads[1] + 5.0 and loads[1] > loads[2] + 5.0, "Caster should unload the inside rear wheel in either direction")

# At full power check the low-speed steering transition as well as the wet
# exit from a fast turn. The driver asks for lock, then releases it.
func _check_corner_exits() -> void:
	for model: Kart.Model in Kart.Model.values():
		for preset: String in Setup.PRESETS:
			for wet: float in [0.0, 1.0]:
				for digital in [false, true]:
					for speed in [6, 18]:
						var kart := Kart.new(level, model)
						kart.apply_setup(Setup.new(Setup.PRESETS[preset]))
						kart.wetness = wet
						kart.reset(0.0)
						kart.velocity = kart.forward() * speed
						kart.axle_speed = speed / Kart.RADIUS
						kart.rpm = kart.axle_speed * kart.drive_ratio * 60.0 / TAU
						kart.throttle = 1.0
						var peak := 0.0
						var response := 0.0
						for tick in 410:
							kart.step(DT, 1.0 if tick < 280 else 0.0, 1.0, 0.0, false, digital, digital)
							peak = maxf(peak, absf(kart.forward().angle_to(kart.velocity)))
							response = maxf(response, kart.yaw_rate)
						_check(response > 0.09 and rad_to_deg(peak) < 15.0,
							"%s / %s / wet %.0f / keyboard %s / %d m/s: poor response or spin (%.1f°)" %
							[kart.title, preset, wet, digital, speed, rad_to_deg(peak)])
