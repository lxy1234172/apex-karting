extends SceneTree

const Track = preload("res://scripts/track.gd")
const Kart = preload("res://scripts/kart_physics.gd")
const Checks = preload("res://tests/keyboard_handling.gd")
const DT := 1.0 / 120.0

func _initialize() -> void:
	var straight := Kart.new(Checks.SkidPad.new(), Kart.Model.CLUB_70)
	for tick in 50 * 120:
		straight.step(DT, 0, 1, 0, false, true, true)
	var top_speed := straight.velocity.length() * 3.6
	var track := Track.new(Track.Layout.WILLOW_BEND)
	var kart := Kart.new(track, Kart.Model.CLUB_70)
	kart.reset(-13.5)
	var start := -1.0
	var laps := PackedFloat64Array()
	var gate := 1
	var min_speed := INF
	var max_offset := 0.0
	for tick in 210 * 120:
		var previous := kart.p
		drive(kart)
		if start >= 0:
			max_offset = maxf(max_offset, absf(kart.progress.y))
			if not laps.is_empty():
				min_speed = minf(min_speed, kart.velocity.length() * 3.6)
			if kart.hit > 0.54 or (kart.wheel_surfaces[0] > 1 and kart.wheel_surfaces[1] > 1 and kart.wheel_surfaces[2] > 1 and kart.wheel_surfaces[3] > 1):
				push_error("Invalid calibration lap at %.2f m, offset %.2f m" % [kart.progress.x, kart.progress.y])
				quit(1)
				return
			if gate < Track.GATE_COUNT and track.crossed_gate(gate, previous, kart.p) >= 0:
				gate += 1
		var crossing := track.crossed_gate(0, previous, kart.p)
		if crossing >= 0:
			var at := (tick + crossing) * DT
			if start >= 0:
				if gate != Track.GATE_COUNT:
					push_error("Missed a timing gate")
					quit(1)
					return
				laps.append(at - start)
			start = at
			gate = 1
			if laps.size() == 3:
				break
	print("Club 70: %.2f km/h on level asphalt. Willow Bend: %.1f m x %.1f m. Laps %s. Slowest %.1f km/h, max centreline offset %.2f m." % [top_speed, track.length, track.half_width * 2, laps, min_speed, max_offset])
	var passed := top_speed >= 68 and top_speed <= 72 and laps.size() == 3
	for lap in laps:
		passed = passed and lap >= 46 and lap <= 54
	quit(0 if passed else 1)

# Follow the centreline with steering, throttle and brake through the normal tyre model.
static func drive(kart: Kart, speed_cap := 21.0, corner_accel := 8.3, decel := 3.8, preview := 45) -> void:
	var track := kart.track
	var s := kart.progress.x
	var speed := kart.velocity.length()
	var look := clampf(speed * 0.38, 2.6, 7.0)
	var target := track.sample(s + look) - kart.p
	var angle := kart.forward().angle_to(target)
	var steer := atan(2.0 * Kart.WHEELBASE * sin(angle) / maxf(1.0, target.length()))
	# Extra lock accounts for tyre slip at speed. Stick travel is a share of the speed-dependent limit.
	var turn := clampf(steer * (1.0 + speed * speed * 0.006) / kart.stick_limit(speed), -1.0, 1.0)
	var wanted := speed_cap
	for ahead in range(0, preview, 2):
		var curvature := absf(track.bends[track.index_at(s + ahead)])
		var corner_speed_sq := corner_accel / maxf(curvature, 0.001)
		wanted = minf(wanted, sqrt(corner_speed_sq + 2.0 * decel * ahead))
	var gas := clampf((wanted - speed) * 1.5, 0.0, 1.0)
	var brake := clampf((speed - wanted) * 0.60, 0.0, 1.0)
	kart.step(DT, turn, gas, brake, false, false)
