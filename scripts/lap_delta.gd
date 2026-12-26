extends RefCounted

# Each sample is the first arrival time at an evenly spaced point on the centreline.
const INTERVALS := 512

var reference := PackedFloat64Array()
var _samples := PackedFloat64Array()
var _progress := 0.0
var _time := 0.0

func load_reference(saved: Variant) -> void:
	reference = PackedFloat64Array()
	if not saved is PackedFloat64Array or saved.size() != INTERVALS + 1 or saved[0] != 0.0:
		return
	for i in range(1, saved.size()):
		if not is_finite(saved[i]) or saved[i] <= saved[i - 1]:
			return
	reference = saved

func start_lap() -> void:
	_samples = PackedFloat64Array([0.0])
	_progress = 0.0
	_time = 0.0

func update(track_fraction: float, seconds: float) -> void:
	# Keep a reverse crossing near the start at negative progress.
	var progress := _progress + wrapf(track_fraction - _progress, -0.5, 0.5)
	_record_until(progress, seconds)

func _record_until(progress: float, seconds: float) -> void:
	while _samples.size() < INTERVALS:
		var target := float(_samples.size()) / INTERVALS
		if target > progress:
			break
		_samples.append(lerpf(_time, seconds, inverse_lerp(_progress, progress, target)))
	_progress = progress
	_time = seconds

func live_delta() -> float:
	if reference.is_empty() or _progress < 0.0:
		return NAN
	var index := clampf(_progress, 0.0, 1.0) * INTERVALS
	var lower := mini(floori(index), INTERVALS - 1)
	return _time - lerpf(reference[lower], reference[lower + 1], index - lower)

func finish_valid_lap(seconds: float) -> bool:
	if not reference.is_empty() and seconds >= reference[INTERVALS]:
		return false
	_record_until(1.0, seconds)
	_samples.append(seconds)
	reference = _samples
	return true
