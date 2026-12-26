extends SceneTree
## Run from the project directory with godot --headless --script res://tests/guard_rail.gd.
## The guard rail the player sees and the surface _wall() collides with are the same line.

const Track = preload("res://scripts/track.gd")
const Kart = preload("res://scripts/kart_physics.gd")
const DELTA := 1.0 / 120.0
# Gap left between the widest hull corner and the rail in the parked and driving sweeps.
const CLEARANCE := 0.07
# Where the collision wall used to jump a metre or more away from the drawn rail:
# layout, side of the track, station to start from.
const OLD_FAULTS := [[Track.Layout.WILLOW_BEND, 1.0, 120.0], [Track.Layout.WILLOW_BEND, -1.0, 539.0],
	[Track.Layout.WILLOW_BEND, -1.0, 66.0], [Track.Layout.WILLOW_BEND, 1.0, 404.0],
	[Track.Layout.WILLOW_BEND, -1.0, 322.0], [Track.Layout.PINE_RIDGE, -1.0, 650.0],
	[Track.Layout.PINE_RIDGE, 1.0, 631.0]]

var failures := 0


func _check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1


# Lateral offset of the kart centre that leaves the widest hull corner CLEARANCE from the rail.
func _hull_offset() -> float:
	var widest := 0.0
	for corner: Vector2 in Kart.HULL:
		widest = maxf(widest, corner.x)
	return widest + CLEARANCE


# Offset from the centreline at which rail_node() stands the node that starts `run`.
func _node_offset(t: Track, run: int, side: float) -> float:
	var distance := fposmod(float(run) * t.length / t.barrier_run_count(), t.length)
	return t.barrier_width(t.index_at(distance), side)


func _initialize() -> void:
	for layout: int in Track.Layout.values():
		var t := Track.new(layout)
		_check_surface_is_the_drawn_rail(t)
		_check_parked_kart_is_left_alone(t)
		_check_no_driving_through(t)
	_check_driving_along_the_rail()
	if failures == 0:
		print("Guard rail checks passed: collision surface matches the drawn rail on all tracks.")
	quit(0 if failures == 0 else 1)


# Every point of the drawn rail should be the collision surface for the line it stands on.
func _check_surface_is_the_drawn_rail(t: Track) -> void:
	var worst := 0.0
	for side: float in [-1.0, 1.0]:
		var runs := t.barrier_run_count()
		for i in runs:
			var a := t.rail_node(i, side)
			var b := t.rail_node((i + 1) % runs, side)
			for step in 9:
				var at := a.lerp(b, step / 8.0)
				var c := t.closest(at)
				var normal := t.right(t.tangents[int(c.z)]) * side
				var surface := t.rail_reach(at - normal * absf(c.y), normal, c.x, side)
				worst = maxf(worst, absf(surface - absf(c.y)))
	_check(worst < 0.01, "%s: the collision surface should coincide with the drawn rail (off by %.3f m)" % [t.title, worst])


# Park the kart with its widest hull corner 7 cm clear of a straight stretch of rail, heading
# along the track, and _wall() has no business moving it.
func _check_parked_kart_is_left_alone(t: Track) -> void:
	var runs := t.barrier_run_count()
	var kart := Kart.new(t)
	kart.reset(0.0, 0.0)
	var worst := 0.0
	var places := 0
	for side: float in [-1.0, 1.0]:
		for i in runs:
			var s := float(i) * t.length / runs
			var next := float(i + 1) * t.length / runs
			# Only where the rail keeps one offset from the road across this run and both neighbours.
			var straight := true
			for node in range(i - 1, i + 3):
				straight = straight and _node_offset(t, i, side) == _node_offset(t, node, side)
			if not straight:
				continue
			var a := t.rail_node(i, side)
			var b := t.rail_node((i + 1) % runs, side)
			for step in 21:
				var tangent: Vector2 = t.tangents[t.index_at(lerpf(s, next, step / 20.0))]
				kart.p = a.lerp(b, step / 20.0) - t.right(tangent) * side * _hull_offset()
				kart.heading = atan2(tangent.x, -tangent.y)
				kart.velocity = Vector2.ZERO
				var before := kart.p
				kart._wall()
				worst = maxf(worst, before.distance_to(kart.p))
				places += 1
	_check(worst < 0.05, "%s: a kart 7 cm clear of a straight guard rail should not be moved (largest move %.2f m over %d places)" % [t.title, worst, places])


# A kart whose centre is 30 cm beyond the rail must be pushed back inside everywhere on the lap.
func _check_no_driving_through(t: Track) -> void:
	var runs := t.barrier_run_count()
	var kart := Kart.new(t)
	kart.reset(0.0, 0.0)
	var unopposed := 0
	var samples := 0
	for side: float in [-1.0, 1.0]:
		for i in runs:
			var a := t.rail_node(i, side)
			var b := t.rail_node((i + 1) % runs, side)
			for step in 9:
				var at := a.lerp(b, step / 8.0)
				var c := t.closest(at)
				var tangent: Vector2 = t.tangents[int(c.z)]
				kart.p = at + t.right(tangent) * side * 0.30
				kart.heading = atan2(tangent.x, -tangent.y)
				kart.velocity = Vector2.ZERO
				kart._wall()
				samples += 1
				# Back inside means the centre is over half a metre to the road side of the rail.
				if t.closest(kart.p).y * side > absf(c.y) - 0.5:
					unopposed += 1
	_check(unopposed == 0, "%s: a kart 30 cm beyond the rail should be pushed back everywhere (%d of %d places unopposed)" % [t.title, unopposed, samples])


# Drive at 72 km/h along the rail with the hull 7 cm clear of it: no tick may throw the kart
# sideways. Before the fix these runs were shoved between 0.6 m and 2 m in a single tick.
func _check_driving_along_the_rail() -> void:
	for fault: Array in OLD_FAULTS:
		var t := Track.new(fault[0])
		var side: float = fault[1]
		var from: float = fault[2]
		var kart := Kart.new(t)
		kart.reset(from, side * (t.barrier_width(t.index_at(from), side) - _hull_offset()))
		var tangent: Vector2 = t.tangents[t.index_at(from)]
		kart.velocity = Vector2(tangent.x, tangent.y) * 20.0
		kart.axle_speed = 20.0 / Kart.RADIUS
		var worst := 0.0
		var last := kart.progress.y
		for tick in 90:
			kart.step(DELTA, 0.0, 0.0, 0.0, false, false)
			worst = maxf(worst, absf(kart.progress.y - last))
			last = kart.progress.y
		_check(worst < 0.3, "%s, side %+.0f from %.0f m: driving along the rail should not shove the kart sideways (%.2f m in one tick)" % [t.title, side, from, worst])
