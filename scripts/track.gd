extends RefCounted

const EuropeanCircuits = preload("res://scripts/european_circuits.gd")
enum Layout { PINE_RIDGE, WILLOW_BEND, LONATO, GENK }
const LAYOUT_NAMES := {
	Layout.PINE_RIDGE: "松岭赛道", Layout.WILLOW_BEND: "柳湾短道",
	Layout.LONATO: "洛纳托", Layout.GENK: "亨克",
}
# Stable IDs keep the original Pine Ridge and Willow Bend save keys intact.
const SAVE_PREFIX := {Layout.PINE_RIDGE: "", Layout.WILLOW_BEND: "willow_", Layout.LONATO: "lonato_", Layout.GENK: "genk_"}
const CURB_WIDTH := 0.84
const CURB_BLOCK := 0.92
const GRAVEL_WIDTH := 2.2
const GRAVEL_LIP := 0.22
const VERGE_WIDTH := 0.68
const GRAVEL_DROP := -0.031
const GRASS_DROP := -0.120
const SEGMENTS_PER_SPAN := 24
const CELL := 20.0
const GATE_COUNT := 9
const BARRIER_RUN := 2.25
const POINTS := [
	Vector2(0, 64), Vector2(0, 18), Vector2(3, -38), Vector2(17, -70),
	Vector2(47, -82), Vector2(73, -64), Vector2(72, -36), Vector2(52, -18),
	Vector2(48, -2), Vector2(66, 12), Vector2(99, 0), Vector2(126, -10),
	Vector2(153, 3), Vector2(160, 32), Vector2(146, 56), Vector2(111, 68),
	Vector2(82, 78), Vector2(76, 102), Vector2(81, 126), Vector2(64, 146),
	Vector2(37, 152), Vector2(12, 136), Vector2(2, 111), Vector2(0, 91)
]

# From the start straight into a right hairpin, then back through linked bends.
const WILLOW_POINTS := [
	Vector2(0, 50), Vector2(0, 12), Vector2(0, -23), Vector2(5, -36),
	Vector2(16, -39), Vector2(26, -32), Vector2(29, -19), Vector2(31, -3),
	Vector2(40, 6), Vector2(54, 5), Vector2(64, -6), Vector2(67, -22),
	Vector2(78, -33), Vector2(96, -32), Vector2(113, -18), Vector2(123, 4),
	Vector2(123, 34), Vector2(113, 43), Vector2(100, 42), Vector2(84, 30),
	Vector2(69, 31), Vector2(62, 46), Vector2(73, 61), Vector2(94, 74),
	Vector2(97, 90), Vector2(85, 103), Vector2(62, 103), Vector2(43, 90),
	Vector2(28, 83), Vector2(14, 83), Vector2(3, 74), Vector2(0, 62)
]

var layout: Layout
var half_width := 4.3
var title: String
var english_name := "PINE RIDGE"
var region := "原创"
var flag: Array[Color] = []
# Turn-in stations used by the metre boards and outside chevrons.
var braking_zones := PackedFloat32Array([107.0])
var bounds := Rect2()
var points := PackedVector2Array()
var tangents := PackedVector2Array()
var distances := PackedFloat32Array()
var bends := PackedFloat32Array()
var length := 0.0
var gates := PackedInt32Array()
var cells: Dictionary = {}

func _init(selection := Layout.PINE_RIDGE) -> void:
	layout = selection
	title = LAYOUT_NAMES[layout]
	match layout:
		Layout.LONATO:
			english_name = "SOUTH GARDA"
			region = "意大利"
			flag = [Color("#218961"), Color("#f5f0db"), Color("#e24539")]
			half_width = 4.5
			braking_zones = PackedFloat32Array([53, 131, 472, 564, 776, 929])
			points = EuropeanCircuits.new().lonato()
		Layout.GENK:
			english_name = "GENK"
			region = "比利时"
			flag = [Color("#171e20"), Color("#ffcd37"), Color("#d03c32")]
			half_width = 5.0
			braking_zones = PackedFloat32Array([73, 311, 471, 736, 977, 1179])
			points = EuropeanCircuits.new().genk()
		Layout.WILLOW_BEND:
			half_width = 3.0
			english_name = "WILLOW BEND"
			_spline(WILLOW_POINTS, 1.0)
		_:
			_spline(POINTS, 1.16)
	_index_path()
	if layout == Layout.WILLOW_BEND:
		braking_zones[0] = distances[3 * SEGMENTS_PER_SPAN]

func _spline(controls: Array, scale_factor: float) -> void:
	for span in controls.size():
		var a: Vector2 = controls[posmod(span - 1, controls.size())]
		var b: Vector2 = controls[span]
		var c: Vector2 = controls[(span + 1) % controls.size()]
		var d: Vector2 = controls[(span + 2) % controls.size()]
		for step in SEGMENTS_PER_SPAN:
			var t := float(step) / SEGMENTS_PER_SPAN
			points.append((2.0 * b + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t
				+ (-a + 3.0 * b - 3.0 * c + d) * t * t * t) * (0.5 * scale_factor))

func _index_path() -> void:
	bounds = Rect2(points[0], Vector2.ZERO)
	for i in points.size():
		bounds = bounds.expand(points[i])
		var previous := points[posmod(i - 1, points.size())]
		var next := points[(i + 1) % points.size()]
		var in_dir := (points[i] - previous).normalized()
		var out_dir := (next - points[i]).normalized()
		tangents.append((in_dir + out_dir).normalized())
		bends.append(in_dir.angle_to(out_dir) / maxf(0.1, previous.distance_to(next) * 0.5))
		distances.append(length)
		length += points[i].distance_to(next)
		var low := _cell(points[i].min(next) - Vector2(18, 18))
		var high := _cell(points[i].max(next) + Vector2(18, 18))
		for x in range(low.x, high.x + 1):
			for y in range(low.y, high.y + 1):
				var key := Vector2i(x, y)
				if not cells.has(key):
					cells[key] = []
				cells[key].append(i)
	for i in GATE_COUNT:
		gates.append(index_at(length * i / GATE_COUNT))

func _cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.y / CELL))

func index_at(distance: float) -> int:
	var s := fposmod(distance, length)
	var low := 0
	var high := points.size()
	while high - low > 1:
		var mid := (low + high) / 2
		if distances[mid] <= s:
			low = mid
		else:
			high = mid
	return low

func right(direction: Vector2) -> Vector2:
	return Vector2(-direction.y, direction.x)

func sample(distance: float, lateral := 0.0) -> Vector2:
	var s := fposmod(distance, length)
	var i := index_at(s)
	var j := (i + 1) % points.size()
	var end := length if j == 0 else distances[j]
	var t := (s - distances[i]) / (end - distances[i])
	return points[i].lerp(points[j], t) + right(tangents[i].lerp(tangents[j], t).normalized()) * lateral

func closest(p: Vector2, fallback := true) -> Vector3:
	var candidates: Array = cells.get(_cell(p), [])
	var best := INF
	var signed_offset := INF
	var progress := 0.0
	var index := 0
	var count := candidates.size()
	if count == 0 and fallback:
		count = points.size()
	for k in count:
		var i: int = candidates[k] if not candidates.is_empty() else k
		var a := points[i]
		var edge := points[(i + 1) % points.size()] - a
		var t := clampf((p - a).dot(edge) / edge.length_squared(), 0.0, 1.0)
		var delta := p - (a + edge * t)
		var d := delta.length_squared()
		if d < best:
			best = d
			signed_offset = sqrt(d) * (-1.0 if edge.cross(delta) < 0.0 else 1.0)
			progress = distances[i] + t * edge.length()
			index = i
	return Vector3(progress, signed_offset, index)

func curb_side(index: int) -> float:
	var count := points.size()
	var bend := (bends[posmod(index - 4, count)] + bends[index] + bends[(index + 4) % count]) / 3.0
	return signf(bend) if absf(bend) > 0.019 else 0.0

func curb_width(index: int, side: float) -> float:
	return CURB_WIDTH if side == curb_side(index) else 0.0

# The same cross-section and longitudinal ribs are used by the mesh and the tyres.
func curb_lift(distance: float, across: float) -> float:
	var ridge := 1.0 - absf(2.0 * fposmod(distance / CURB_BLOCK, 1.0) - 1.0)
	var crown := 0.035 + 0.023 * ridge
	if across <= 0.54:
		return lerpf(0.0, crown, across / 0.54)
	return lerpf(crown, GRAVEL_DROP, (across - 0.54) / (CURB_WIDTH - 0.54))

# Metres out from the white line. Blend the two changes of level rather
# than dropping a tyre off a vertical ledge as it leaves the track.
func runoff_drop(across: float) -> float:
	if across < GRAVEL_LIP:
		return GRAVEL_DROP * clampf(across / GRAVEL_LIP, 0.0, 1.0)
	return lerpf(GRAVEL_DROP, GRASS_DROP, clampf((across - GRAVEL_WIDTH) / VERGE_WIDTH, 0.0, 1.0))

func contact_height(p: Vector2, location: Vector3, kind: int) -> float:
	var height := road_height(p)
	match kind:
		1: return height + curb_lift(location.x, absf(location.y) - half_width)
		2, 3: return height + runoff_drop(absf(location.y) - half_width)
	return height

func terrain_height(p: Vector2) -> float:
	if layout == Layout.LONATO:
		return 0.38 * sin(p.x * 0.023) + 0.45 * cos(p.y * 0.035 + p.x * 0.011)
	if layout == Layout.GENK:
		return 1.15 * sin(p.x * 0.017) * cos(p.y * 0.013) + 0.55 * sin(p.y * 0.043)
	return 1.25 * sin(p.x * 0.019 + p.y * 0.012) + 1.85 * sin(p.y * 0.016 - 0.3) + 0.52 * sin(p.x * 0.037 - p.y * 0.02)

func road_height(p: Vector2) -> float:
	return terrain_height(p) + 0.075

func surface(location: Vector3) -> int:
	var offset := absf(location.y)
	if offset <= half_width:
		return 0
	if offset <= half_width + curb_width(int(location.z), signf(location.y)):
		return 1
	if offset <= half_width + GRAVEL_WIDTH:
		return 2
	return 3

func barrier_width(index: int, side: float) -> float:
	# The European layouts have closely spaced return lanes and short run-offs.
	if layout == Layout.LONATO:
		return 7.05
	if layout == Layout.GENK:
		return 8.3
	var bend := bends[index]
	return half_width + (4.0 if layout == Layout.WILLOW_BEND else 6.5) - 2.0 * smoothstep(0.010, 0.028, -bend * side)

# The guard rail is drawn as straight runs of BARRIER_RUN metres between the widths above.
# Collision reads the same piecewise-linear rail, so the two cannot drift apart.
func barrier_run_count() -> int:
	return ceili(length / BARRIER_RUN)

func barrier_width_at(distance: float, side: float) -> float:
	var runs := barrier_run_count()
	# Tracks built without geometry, such as test pads, keep whatever single width they report.
	if runs < 1:
		return barrier_width(0, side)
	var along := fposmod(distance, length) / length * runs
	var run := mini(floori(along), runs - 1)
	var a := barrier_width(index_at(float(run) * length / runs), side)
	var b := barrier_width(index_at(float((run + 1) % runs) * length / runs), side)
	return lerpf(a, b, along - run)

# Distance from a point on the centreline out to the drawn rail, along `normal`. Straight runs
# cut across curves, so the real surface is measured rather than inferred from the offset.
func rail_reach(origin: Vector2, normal: Vector2, distance: float, side: float) -> float:
	var runs := barrier_run_count()
	var fallback := barrier_width_at(distance, side)
	if runs < 1:
		return fallback
	var run := clampi(floori(fposmod(distance, length) / length * runs), 0, runs - 1)
	var reach := INF
	for i in range(run - 1, run + 2):
		var a := rail_node(posmod(i, runs), side)
		var edge := rail_node(posmod(i + 1, runs), side) - a
		var cross := normal.cross(edge)
		if absf(cross) < 1.0e-6:
			continue
		var away := (a - origin).cross(edge) / cross
		var along := (a - origin).cross(normal) / cross
		if away >= 0.0 and along >= 0.0 and along <= 1.0:
			reach = minf(reach, away)
	return fallback if reach == INF else reach

func rail_node(run: int, side: float) -> Vector2:
	var distance := float(run) * length / barrier_run_count()
	return sample(distance, side * barrier_width_at(distance, side))

func crossed_gate(gate: int, previous: Vector2, current: Vector2) -> float:
	var i := gates[gate]
	var center := points[i]
	var normal := tangents[i]
	var before := (previous - center).dot(normal)
	var after := (current - center).dot(normal)
	if before >= 0.0 or after < 0.0:
		return -1.0
	var fraction := -before / (after - before)
	var crossing := previous.lerp(current, fraction)
	return fraction if absf((crossing - center).dot(right(normal))) <= half_width + 1.07 else -1.0
