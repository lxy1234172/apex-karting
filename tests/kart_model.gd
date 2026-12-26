extends SceneTree

const Track = preload("res://scripts/track.gd")
const Physics = preload("res://scripts/kart_physics.gd")
const Model = preload("res://scripts/kart_model.gd")
const Rig = preload("res://scripts/kart/steering_rig.gd")
const Gear = preload("res://scripts/kart/running_gear.gd")
const Gloves = preload("res://scripts/kart/gloves.gd")
const Ghost = preload("res://scripts/lap_ghost.gd")

var failures := 0
var poses := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if not ok:
		if failures < 8:
			push_error(message)
		failures += 1

func _run() -> void:
	var track := Track.new(Track.Layout.GENK)
	for type: Physics.Model in Physics.Model.values():
		var v := Physics.new(track, type)
		var kart := Model.new()
		root.add_child(kart)
		kart.build(type)
		v.reset(track.length * .63)
		kart.pose(v, v.p, v.heading, 1.0)
		_check(kart.number_plate == ("07" if type == Physics.Model.CLUB_70 else "27"), "Wrong number plate")
		_check_layer(kart.driver, 2)
		_check_layer(kart.steering, 1)
		_check(kart.find_children("*", "MeshInstance3D", true, false).size() < 90, "Fixed trim should be batched by assembly")
		_check_geometry(kart)
		_sweep(kart, v)
		_check_display(kart, v)
		_check_replay(kart)
		kart.free()
	if failures == 0:
		print("Kart model checks passed. %d poses, both dashboards, linkages, grips, layers and replays." % poses)
	quit(1 if failures else 0)

func _check_layer(part: Node3D, layer: int) -> void:
	var visuals := part.find_children("*", "VisualInstance3D", true, false)
	_check(not visuals.is_empty(), "Missing visible geometry")
	for mesh in visuals:
		_check(mesh.layers == layer, "Incorrect visibility layer on " + str(mesh.get_path()))

func _check_geometry(kart: Model) -> void:
	for node in kart.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		var box := part.get_aabb()
		_check(box.is_finite() and box.size.length() > .001, "Empty part or invalid vertices")
		_check(part.material_override != null, "Part lost its material after batching")

func _sweep(kart: Model, v: Physics) -> void:
	var rig := kart.rig
	var previous: Array[Quaternion] = [Quaternion(), Quaternion(), Quaternion(), Quaternion()]
	for lean in [Vector3.ZERO, Vector3(.06,-.042,.047), Vector3(-.06,-.042,.047),
			Vector3(.06,.038,-.065), Vector3(-.06,.038,-.065)]:
		kart.motion.displacement = lean
		for step in range(-60, 61):
			v.steer = step * .01
			v._prepare_tyres(1.0 / 120.0, 12.0, 0.0)
			kart.motion.rim_kick = -v.steer * .08
			kart.pose(v, v.p, v.heading, 1.0)
			poses += 1
			_check(is_equal_approx(rig.wheel.rotation.z, -v.steer * 2.12 + kart.motion.rim_kick), "Rim lost steering or kerb response")
			for j in 4:
				var sleeve := rig.arms[j]
				var frame := sleeve.basis.orthonormalized()
				var length := Rig.HUMERUS if j % 2 == 0 else Rig.FOREARM
				_check(frame.is_finite() and frame.determinant() > .999, "Degenerate arm basis")
				_check(absf(sleeve.basis.y.length() - length) < .00001, "Elbow lock stretched the sleeve")
				if step > -60:
					_check(previous[j].angle_to(frame.get_rotation_quaternion()) < .05, "Sudden sleeve flip")
				previous[j] = frame.get_rotation_quaternion()
			for i in 2:
				var side := float(i * 2 - 1)
				var hand := rig.hands[i]
				var upper := rig.arms[i*2]
				var lower := rig.arms[i*2+1]
				var wrist := rig.column.transform * rig.wheel.transform * hand.transform * Gloves.WRIST
				_check(is_equal_approx(hand.position.length(), Gloves.RIM_RADIUS) and hand.position.x * side > 0, "Hand lost the grip")
				_check((upper.transform * Vector3.UP).distance_to(lower.position) < .00001, "Detached elbow")
				_check((lower.transform * Vector3.UP).distance_to(wrist) < .00001, "Detached wrist")
				_check(is_equal_approx(-kart.hubs[i].rotation.y, v.wheel_angles[i]), "Front hub differs from tyre model")
				var link := rig.rods[i].transform
				_check((link * (Vector3.DOWN * .5)).distance_to(rig.yoke.transform * Gear.pin(side)) < .00001, "Disconnected steering yoke")
				_check((link * (Vector3.UP * .5)).distance_to(kart.hubs[i].transform * Gear.end(side)) < .00001, "Disconnected spindle")

func _check_display(kart: Model, v: Physics) -> void:
	var dash := kart.wheel
	for ratio: float in [.20,.65,1.00]:
		v.rpm = v.redline * ratio
		v.velocity = v.forward() * 18.33
		v.brake = ratio
		v.throttle = 1.0 - ratio
		kart.pose(v, v.p, v.heading, 1.0)
		_check(dash.speed_digits.text == "66" and dash.rev_digits.text == str(roundi(v.rpm/10.0)*10), "Display does not reflect speed and RPM")
		_check(dash.lights.size() == 8, "Missing rev lights")
		for i in dash.lights.size():
			var lit := (i < 4 if ratio == .65 else ratio == 1.0)
			var expected := dash.green if i < 4 else (dash.yellow if i < 6 else dash.red)
			_check(dash.lights[i].material_override == (expected if lit else dash.dim), "Rev light mismatch")
		_check(is_equal_approx(kart.pedals[0].rotation.x, -.43 * v.brake) and is_equal_approx(kart.boots[1].position.z, -.552 - .013 * v.throttle), "Pedal and boot travel")

func _check_replay(kart: Model) -> void:
	var ghost := Ghost.new()
	root.add_child(ghost)
	ghost.start_lap(Vector3.ZERO, Vector3.ZERO, -.3)
	ghost.finish_lap(1.0, Vector3.FORWARD * 8, Vector3.ZERO, .5)
	ghost.prepare_visual(kart)
	var live := kart.steering.transform
	ghost.play_at(.75, Vector3.BACK * 5)
	_check(ghost.visible and is_equal_approx(ghost._rig.wheel.rotation.z, -.3 * 2.12), "Ghost lost interpolated steering")
	_check(ghost._rig.driver.rotation.is_zero_approx() and kart.steering.transform == live, "Ghost borrowed the live driver's pose")
	_check(ghost._rig.arms[1].transform != kart.rig.arms[1].transform, "Ghost sleeves frozen on the live car")
	for mesh in ghost._visual.find_children("*", "MeshInstance3D", true, false):
		_check(mesh.layers == 1 and mesh.material_override == ghost._material, "Ghost body clipped in cockpit view")
	for label in ghost._visual.find_children("*", "Label3D", true, false):
		_check(not label.visible, "The ghost should not duplicate the live speed display")
	ghost.free()
