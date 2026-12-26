extends Node3D

const KartModel = preload("res://scripts/kart_model.gd")
const SteeringRig = preload("res://scripts/kart/steering_rig.gd")
const SAMPLE_PERIOD := 1.0 / 30.0
const FRAME_SIZE := 8 # Time, position (XYZ), heading, pitch, roll, steering.
const TINT := Color("#63e7ff")

var recording := PackedFloat32Array()
var replay := PackedFloat32Array()
var replay_time := -1.0
var _visual: Node3D
var _rig: SteeringRig
var _material := ShaderMaterial.new()

func _init() -> void:
	hide()
	_material.shader = preload("res://assets/lap_ghost.gdshader")
	_material.set_shader_parameter("tint", TINT)

func load_replay(saved: Variant) -> void:
	replay = PackedFloat32Array()
	replay_time = -1.0
	if not saved is Dictionary or not saved.get("frames") is PackedFloat32Array:
		return
	var saved_time: Variant = saved.get("time")
	if not (saved_time is float or saved_time is int):
		return
	var time := float(saved_time)
	var frames: PackedFloat32Array = saved.frames
	if frames.size() < FRAME_SIZE * 2 or frames.size() % FRAME_SIZE != 0 or frames[0] != 0.0:
		return
	if not is_finite(time) or time <= 0.0 or not is_equal_approx(time, frames[-FRAME_SIZE]):
		return
	for offset in range(0, frames.size(), FRAME_SIZE):
		if offset > 0 and frames[offset] <= frames[offset - FRAME_SIZE]:
			return
		for i in range(offset, offset + FRAME_SIZE):
			if not is_finite(frames[i]):
				return
	replay = frames
	replay_time = time

func start_lap(at: Vector3, angles: Vector3, steer: float) -> void:
	stop_recording()
	_append_frame(0.0, at, angles, steer)

func stop_recording() -> void:
	recording = PackedFloat32Array()

func sample(seconds: float, at: Vector3, angles: Vector3, steer: float) -> void:
	if not recording.is_empty() and seconds - recording[-FRAME_SIZE] >= SAMPLE_PERIOD - 0.00001:
		_append_frame(seconds, at, angles, steer)

func finish_lap(seconds: float, at: Vector3, angles: Vector3, steer: float) -> bool:
	if recording.is_empty() or (replay_time > 0.0 and seconds >= replay_time):
		return false
	# A crossing can fall within one float32 timestamp of the last sample.
	if seconds - recording[-FRAME_SIZE] < 0.0001 and recording.size() > FRAME_SIZE:
		recording.resize(recording.size() - FRAME_SIZE)
	_append_frame(seconds, at, angles, steer)
	replay = recording
	replay_time = seconds
	return true

func _append_frame(seconds: float, at: Vector3, angles: Vector3, steer: float) -> void:
	recording.append_array(PackedFloat32Array([seconds, at.x, at.y, at.z, angles.x, angles.y, angles.z, steer]))

func clear_visual() -> void:
	hide()
	if is_instance_valid(_visual):
		_visual.free()
	_rig = null

func prepare_visual(kart: KartModel) -> void:
	if is_instance_valid(_visual):
		return
	_visual = kart.body.duplicate(0)
	add_child(_visual)
	_rig = SteeringRig.new(_visual)
	# A replay stores the rack angle, not the live driver's pose at copy time.
	_rig.driver.rotation = Vector3.ZERO
	_rig.driver.position.y = .141
	_visual.get_node("Driver/Neck").rotation = Vector3.ZERO
	for hub in kart.hubs:
		(_visual.get_node(kart.body.get_path_to(hub)) as Node3D).scale = Vector3.ONE
	for node in _visual.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		mesh.layers = 1
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.material_override = _material
	for label in _visual.find_children("*", "Label3D", true, false):
		label.hide()

func play_at(seconds: float, camera_at: Vector3) -> void:
	if replay.is_empty() or seconds < 0.0 or seconds > replay_time or not is_instance_valid(_visual):
		hide()
		return
	var lower := 0
	var upper := floori(float(replay.size()) / FRAME_SIZE) - 1
	while upper - lower > 1:
		var middle := (lower + upper) >> 1
		if replay[middle * FRAME_SIZE] <= seconds:
			lower = middle
		else:
			upper = middle
	lower *= FRAME_SIZE
	upper *= FRAME_SIZE
	var weight := clampf(inverse_lerp(replay[lower], replay[upper], seconds), 0.0, 1.0)
	var a := Vector3(replay[lower + 1], replay[lower + 2], replay[lower + 3])
	var b := Vector3(replay[upper + 1], replay[upper + 2], replay[upper + 3])
	position = a.lerp(b, weight)
	rotation.y = -lerp_angle(replay[lower + 4], replay[upper + 4], weight)
	_visual.rotation.x = lerpf(replay[lower + 5], replay[upper + 5], weight)
	_visual.rotation.z = lerpf(replay[lower + 6], replay[upper + 6], weight)
	var steer := lerpf(replay[lower + 7], replay[upper + 7], weight)
	_rig.pose(steer)
	var distance := camera_at.distance_to(position + Vector3.UP * 0.5)
	_material.set_shader_parameter("opacity", 0.57 * smoothstep(0.9, 2.7, distance))
	show()
