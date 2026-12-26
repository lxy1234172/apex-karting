extends RefCounted

const Geo = preload("res://scripts/geometry.gd")
const Loft = preload("res://scripts/kart/skin.gd")
const RIM_RADIUS := 0.144
const GRIP_ANGLE := 0.195
# Coordinates relative to the centre of a grip, X pointing outboard.
const WRIST := Vector3(.012, -.053, .081)
const KNUCKLES := [.033, .011, -.0105, -.0305]
const WIDTHS := [.0106, .0112, .0103, .0091]

var palm := _cloth(Color("#1a2024"))
var suede := _cloth(Color("#344047"))
var suit := _cloth(Color("#1d2b37"))
var stretch := _cloth(Color("#36495a"))
var ivory := _cloth(Color("#cccac2"))
var accent: ShaderMaterial
var shade: ShaderMaterial
var grip := Geo.material(Color("#101517"), .78)
var rib := Geo.material(Color("#46545c"), .59)
var thread := Geo.material(Color("#b3b8ae"), .91)

func _init(club: bool) -> void:
	accent = _cloth(Color("#108389") if club else Color("#af321b"))
	shade = _cloth(Color("#185365") if club else Color("#912b1d"))

func _cloth(color: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/race_fabric.gdshader")
	mat.set_shader_parameter("dye", color)
	return mat

func hand(parent: Node3D, side: float) -> Node3D:
	var root := Node3D.new()
	root.name = "LeftGlove" if side < 0 else "RightGlove"
	parent.add_child(root)
	# Each glove has its own outward axis. The reflected frame mirrors the
	# entire thumb, finger curl and stitch pattern together about the wheel.
	var outward := Basis(Vector3.RIGHT * side, Vector3.UP, Vector3.BACK)
	var frame := Basis(Vector3.BACK, side * GRIP_ANGLE) * outward
	root.transform = Transform3D(frame, frame.x * RIM_RADIUS)
	var back := Loft.new()
	# Outboard offset, station along the grip, distance off its plane,
	# followed by half-width and depth of the glove at that station.
	for row in [[.010,-.057,.043,.011,.009], [.004,-.049,.041,.020,.0150],
			[.001,-.036,.041,.025,.019], [-.004,-.024,.039,.025,.020],
			[-.006,-.009,.037,.024,.019], [-.006,.008,.035,.023,.018],
			[-.005,.023,.032,.023,.0165], [-.004,.035,.029,.021,.014],
			[-.003,.042,.024,.015,.009], [.003,.044,.022,.009,.005]]:
		back.ring(Vector3(row[0],row[1],row[2]), Vector3.RIGHT * row[3], Vector3.FORWARD * row[4], .86)
	back.solid(root, palm, 32)
	back.inlay(root, accent, [Vector3(.6,-2.54,-.53),Vector3(2,-2.95,-.31),
		Vector3(5,-3.03,-.14),Vector3(7.4,-2.64,-.44),Vector3(8.65,-2.22,-.83)], .0010, 22)
	# Bind the thumb web and the trailing edge of the knuckle padding in
	# dark leather. Both remain legible against the matching nose fairing.
	back.inlay(root, shade, [Vector3(.85,-2.85,-2.1),Vector3(2.6,-3.13,-2.51),
		Vector3(5,-3.21,-2.8),Vector3(7.4,-2.63,-2.56)], .0016)
	back.inlay(root, palm, [Vector3(6.8,-1.43,-1.32),Vector3(7.5,-2.10,-.36),
		Vector3(8.15,-2.55,-.46),Vector3(8.9,-2.03,-1.03)], .0019, 16)
	back.inlay(root, ivory, [Vector3(2.0,-1.35,-1.27),Vector3(3.4,-2.12,-1.40),
		Vector3(5.7,-2.65,-1.95),Vector3(7.3,-2.63,-2.55)], .0019)
	# A darker support panel sits just behind the finger pads.
	back.inlay(root, suede, [Vector3(1.41,-1.15,-.92),Vector3(2.42,-1.42,-.48),
		Vector3(5.66,-1.47,-.18),Vector3(7.32,-1.37,-.38),Vector3(8.1,-1.14,-.91)], .0022)
	var welt := PackedVector3Array()
	for k in [Vector2(1,-2.66),Vector2(2,-2.77),Vector2(3,-2.84),Vector2(4,-2.93),
			Vector2(5,-2.99),Vector2(6,-2.81),Vector2(7,-2.66),Vector2(7.8,-2.29)]:
		welt.append(back.point(k.x,k.y,.00195))
	Loft.cord(root,welt,.00065,thread,6)
	for i in 4:
		_finger(root, i)
	_thumb(root)
	# The knitted gusset fills the heel of the hand as the cuff pivots.
	var gusset := Loft.new()
	for row in [[.026,.003,-.026,.023,.020],[.036,.003,-.027,.027,.025],
			[.050,.007,-.032,.030,.023],[.070,.012,-.044,.030,.026],[.092,.017,-.053,.024,.022]]:
		gusset.ring(Vector3(row[1],row[2],row[0]),Vector3.RIGHT*row[3],Vector3.UP*row[4],.94)
	gusset.solid(root, palm, 24)
	gusset.inlay(root, accent, [Vector3(.1,-.94,2.53),Vector3(1,-.84,2.69),
		Vector3(2,-1.11,2.85),Vector3(2.79,-.64,2.48)],.0009,20)
	for row in [2.84, 3.15]:
		gusset.inlay(root, suede, [Vector3(row,.14,2.92),Vector3(row+.135,.06,2.89)],.0013,16)
	return root

func _finger(root: Node3D, index: int) -> void:
	var t: float = KNUCKLES[index]
	var w: float = WIDTHS[index]
	# Follow the curvature of the steering rim. Each fingertip curls behind
	# the grip, and the little finger has a shorter reach than the middle one.
	var r := sqrt(RIM_RADIUS * RIM_RADIUS - t * t) - RIM_RADIUS
	var scale: float = [1.00, 1.04, .97, .89][index]
	var curve := PackedVector2Array([Vector2(.003,.039),Vector2(.016,.039),Vector2(.026,.031),
		Vector2(.031,.015),Vector2(.028,-.004),Vector2(.023,-.016),Vector2(.014,-.023),
		Vector2(.002,-.026),Vector2(-.011,-.024),Vector2(-.019,-.017),
		Vector2(-.023,-.009),Vector2(-.023,-.005)])
	var radii := [.80,1.0,1.05,1.01,.92,.94,.90,.85,.82,.83,.64,.29]
	var finger := Loft.new()
	for i in curve.size():
		var p := curve[i]
		var tangent := (curve[mini(i+1,curve.size()-1)] - curve[maxi(i-1,0)]).normalized()
		var outside := Vector3(-tangent.y,0,tangent.x)
		var reach := lerpf(1.0, scale, smoothstep(5.0, 11.0, i))
		var raised := (1.0 - smoothstep(1, 3.2, i)) * (.0025 + index * .0032)
		var centre := Vector3(r + p.x * reach, t - i * .00031, p.y * reach + raised)
		var radius: float = w * radii[i]
		finger.ring(centre, Vector3.UP * radius, outside * (radius * .98), .85)
	finger.solid(root, palm, 14)
	finger.inlay(root, shade, [Vector3(.16,.40,2.82),Vector3(2,.19,2.94),Vector3(4.18,.44,2.78)],.00075,10)
	finger.inlay(root, accent, [Vector3(.22,.71,2.49),Vector3(1.09,.48,2.56),
		Vector3(2.39,.71,2.40),Vector3(2.70,1.24,1.97)],.00125,12)
	finger.inlay(root, grip, [Vector3(.51,1.21,1.85),Vector3(.94,.75,2.34),
		Vector3(1.86,.63,2.53),Vector3(2.26,.79,2.30),Vector3(2.61,1.16,2.01)],.0021,12)
	finger.inlay(root, ivory, [Vector3(3.52,.40,2.77),Vector3(3.83,.46,2.76)],.00137,9)
	for a in [1.28,1.84]:
		var guard := PackedVector3Array()
		for row in [1.06,1.50,1.86,2.15]:
			guard.append(finger.point(row,a,.00218))
		Loft.cord(root,guard,.00086,rib,6)
	var seam := PackedVector3Array()
	for row in range(2, 10):
		seam.append(finger.point(row, .25, .00086))
	Loft.cord(root, seam, .00068, thread, 5)

func _thumb(root: Node3D) -> void:
	# The thumb crosses the inside of the web and hooks over the rim.
	var path := PackedVector3Array([Vector3(-.009,-.035,.041), Vector3(-.024,-.022,.037),
		Vector3(-.033,-.005,.031), Vector3(-.037,.011,.024), Vector3(-.035,.024,.015),
		Vector3(-.031,.033,.008), Vector3(-.029,.038,.000), Vector3(-.028,.039,-.005)])
	var sizes := [.013,.017,.0165,.0145,.0138,.0133,.010,.004]
	var thumb := Loft.new()
	for i in path.size():
		var tangent := (path[mini(i+1, path.size()-1)] - path[maxi(0, i-1)]).normalized()
		var u := tangent.cross(Vector3.BACK - Vector3.LEFT * .20).normalized()
		var v := tangent.cross(u)
		thumb.ring(path[i],u*sizes[i],v*sizes[i],.92)
	thumb.solid(root, suede, 20)
	thumb.inlay(root, accent, [Vector3(0,-2.6,-.3),Vector3(2,-3.2,-.08),
		Vector3(4,-3.3,.19),Vector3(6.8,-2.83,-.39)], .0010, 14)
	thumb.inlay(root, palm, [Vector3(2.9,-2.14,-1.88),Vector3(3.4,-2.62,-.52),
		Vector3(5.6,-2.88,-.40),Vector3(6.5,-2.46,-.94)],.00186,12)
	for k in 2:
		var t := 4.1 + k*.59
		thumb.inlay(root, ivory, [Vector3(t,-2.56,-.89),Vector3(t+.23,-2.42,-.78)],.00231,8)

# Local Y runs along a solved limb, X/Z stay in physical metres. The
# forearm tapers into a short three-layer gauntlet over the suit sleeve.
func sleeve(parent: Node3D, upper: bool, side: float) -> Node3D:
	var limb := Node3D.new()
	limb.name = ("Left" if side < 0 else "Right") + ("UpperArm" if upper else "Forearm")
	parent.add_child(limb)
	var profile := Loft.new()
	var sections := [[-.115,.022,.023],[-.060,.045,.045],[.035,.056,.059],[.17,.060,.058],
		[.32,.056,.052],[.48,.054,.050],[.62,.052,.049],[.73,.047,.046],
		[.79,.049,.047],[.83,.046,.045],[.89,.047,.049],[.99,.043,.042],
		[1.08,.033,.032],[1.13,.014,.013]] if upper else [
		[-.14,.015,.016],[-.085,.037,.036],[.012,.047,.048],[.08,.049,.050],
		[.14,.046,.047],[.19,.049,.049],[.26,.047,.048],[.38,.046,.046],
		[.49,.043,.044],[.555,.044,.043],[.59,.041,.041],[.63,.043,.042],
		[.68,.037,.037],[.82,.033,.034],[.96,.031,.030],[1.05,.024,.022]]
	for row in sections:
		profile.ring(Vector3.UP*row[0],Vector3.RIGHT*row[1],Vector3.FORWARD*row[2],.90)
	profile.solid(limb, suit, 28)
	var bands := [Vector3(1,-2.24,-.95),Vector3(3,-2.40,-.48),Vector3(6,-2.10,-.58),
		Vector3(8.7,-1.83,-.41),Vector3(11,-1.99,-.88),Vector3(12.6,-1.95,-1.5)]
	_mirror_inlay(limb,profile,stretch,bands,side,.00125)
	if upper:
		_mirror_inlay(limb,profile,accent,[Vector3(1.6,-1.32,-.88),Vector3(2.3,-1.89,-.81),
			Vector3(3.1,-1.96,-.58),Vector3(4.2,-1.23,-.53),Vector3(7.7,-.63,-.46)],side,.0023)
		_mirror_inlay(limb,profile,ivory,[Vector3(1.9,-1.76,-1.7),Vector3(3.4,-2.16,-2.0),
			Vector3(5.3,-1.53,-1.47)],side,.0026)
	else:
		_mirror_inlay(limb,profile,accent,[Vector3(1.6,-.68,-.56),Vector3(5.1,-1.10,-.48),
			Vector3(8.4,-1.79,-.72),Vector3(12,-1.94,-.89)],side,.00235)
		_mirror_inlay(limb,profile,ivory,[Vector3(3.6,-1.2,-1.15),Vector3(8.4,-1.99,-1.84),
			Vector3(12,-2.09,-2.03)],side,.00267)
		_gauntlet(limb, side)
	return limb

func _mirror_inlay(parent: Node3D, profile: Loft, mat: Material, keys: Array, side: float, gap: float) -> void:
	var mapped: Array[Vector3] = []
	for k: Vector3 in keys:
		mapped.append(k if side > 0.0 else Vector3(k.x,-PI-k.z,-PI-k.y))
	profile.inlay(parent,mat,mapped,gap,16)

func _gauntlet(limb: Node3D, side: float) -> void:
	var cuff := Loft.new()
	for row in [[.596,.040],[.614,.045],[.647,.0455],[.70,.0435],[.775,.0405],
			[.82,.039],[.862,.036],[.907,.035],[.948,.035],[1.015,.031],[1.055,.024]]:
		cuff.ring(Vector3.UP*row[0],Vector3.RIGHT*row[1]*.97,Vector3.FORWARD*row[1]*.94,.86)
	cuff.solid(limb,palm,32)
	cuff.inlay(limb,shade,[Vector3(1,0,TAU),Vector3(2,0,TAU)],.00085,32)
	cuff.inlay(limb,accent,[Vector3(2,0,TAU),Vector3(5.9,0,TAU)],.0010,32)
	_mirror_inlay(limb,cuff,ivory,[Vector3(2.46,-2.55,-1.83),Vector3(3.0,-2.25,-1.58),
		Vector3(3.53,-1.94,-1.29),Vector3(4.0,-1.69,-1.01),Vector3(4.65,-1.37,-.70)],side,.0021)
	cuff.inlay(limb,grip,[Vector3(5.0,0,TAU),Vector3(8,0,TAU)],.00132,36)
	_mirror_inlay(limb,cuff,suede,[Vector3(5.34,-2.34,-.80),Vector3(5.6,-2.5,-.56),
		Vector3(7.45,-2.55,-.57),Vector3(7.76,-2.4,-.79)],side,.00284)
	for i in 3:
		var low := -2.18 + i * .40
		_mirror_inlay(limb,cuff,ivory if i==0 else accent,[Vector3(5.83,low,low+.23),
			Vector3(7.23,low+.27,low+.48)],side,.00367)
	cuff.inlay(limb,accent,[Vector3(8.10,0,TAU),Vector3(9.23,0,TAU)],.00083,32)
	cuff.inlay(limb,shade,[Vector3(9.24,0,TAU),Vector3(9.47,0,TAU)],.0010,32)
