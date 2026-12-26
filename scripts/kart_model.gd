extends Node3D

const Geo = preload("res://scripts/geometry.gd")
const KartPhysics = preload("res://scripts/kart_physics.gd")
const Bodywork = preload("res://scripts/kart/bodywork.gd")
const Powertrain = preload("res://scripts/kart/powertrain.gd")
const RunningGear = preload("res://scripts/kart/running_gear.gd")
const SteeringRig = preload("res://scripts/kart/steering_rig.gd")
const Wheel = preload("res://scripts/kart/steering_wheel.gd")
const Helmet = preload("res://scripts/kart/helmet.gd")
const Loft = preload("res://scripts/kart/skin.gd")
const Gloves = preload("res://scripts/kart/gloves.gd")
const DriverMotion = preload("res://scripts/driver_motion.gd")
const UPPER_BODY_LAYER := 2
const EYE_AT_REST := Vector3(0, .755, .167)
const FRONT_HUB_Z := -KartPhysics.FRONT
const REAR_HUB_Z := KartPhysics.REAR

var number_plate := "27"
var body := Node3D.new()
var driver := Node3D.new()
var cockpit := Node3D.new()
var steering := Node3D.new()
var eye := Marker3D.new()
var neck := Node3D.new()
var motion := DriverMotion.new()
var pedals: Array[Node3D] = []
var wheel := Wheel.new()
var rig: SteeringRig
var gear := RunningGear.new()
var yoke := Node3D.new()
var rear_axle := Node3D.new()
var hubs: Array[Node3D] = []
var wheels: Array[Node3D] = []
var batch := preload("res://scripts/kart/batch.gd").new()
var gloves: Gloves
var boots: Array[Node3D] = []

var black := Geo.material(Color("#222425"), 0.73)
var rubber := Geo.material(Color("#2b2c2b"), 0.92)
var rubber_edge := Geo.material(Color("#393a37"), 0.83)
var steel := Geo.material(Color("#777c77"), 0.40, 0.54)
var chrome := Geo.material(Color("#a7ad9f"), 0.30, 0.65)
var anodized := Geo.material(Color("#a57941"), 0.42, 0.53)
var frame := Geo.material(Color("#94604b"), 0.42, 0.30)
var plastic := Geo.material(Color("#e25128"), 0.30, 0.13)
var red := Geo.material(Color("#a53427"), 0.46, 0.12)
var cream := Geo.material(Color("#f8ead1"), 0.40)
var fabric := _fabric(Color("#303e49"))
var fabric_panel := _fabric(Color("#566678"))
var fabric_red := _fabric(Color("#b95035"))
var seam := Geo.material(Color("#888b82"), 0.95)
var tag_font := preload("res://scripts/typeface.gd").face(["Avenir Next Condensed", "Arial"], 850, true)

func _fabric(tint: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/race_fabric.gdshader")
	material.set_shader_parameter("dye", tint)
	return material

func build(model := KartPhysics.Model.CLUB_125) -> void:
	var basic := model == KartPhysics.Model.CLUB_70
	gloves = Gloves.new(basic)
	if basic:
		number_plate = "07"
		plastic.albedo_color = Color("#288387")
		red.albedo_color = Color("#174c55")
		frame.albedo_color = Color("#37484a")
		fabric_red = _fabric(Color("#13858d"))
	add_child(body)
	add_child(eye)
	_frame()
	Bodywork.new().build(body, basic, number_plate, plastic, red, tag_font)
	_running_gear()
	if basic:
		_club_engine()
	else:
		_race_engine()
	Powertrain.new().build(body,basic,frame,plastic)
	_rear_drive()
	_controls()
	_driver()
	batch.combine(body)
	batch.combine(driver)
	for part in driver.get_children():
		if part is VisualInstance3D:
			part.layers = 1 << (UPPER_BODY_LAYER - 1)
	batch.combine(steering)
	rig = SteeringRig.new(body)

func pose(vehicle: KartPhysics, p: Vector2, heading: float, fraction: float, rack := NAN) -> void:
	var chassis := vehicle.previous_chassis.lerp(vehicle.chassis, fraction)
	position = Geo.point(p, chassis.x)
	rotation.y = -heading
	body.rotation.x = atan(chassis.y)
	body.rotation.z = atan(chassis.z)
	for i in 4:
		var radius := KartPhysics.FRONT_RADIUS if i < 2 else KartPhysics.RADIUS
		var ground := lerpf(vehicle.previous_heights[i], vehicle.wheel_heights[i], fraction)
		var hub_height := chassis.x + (body.basis * hubs[i].position).y
		hubs[i].scale.y = clampf((hub_height - ground) / radius, 0.76, 1.07)
		wheels[i].rotation.x = -lerp_angle(vehicle.previous_spin[i], vehicle.wheel_spin[i], fraction)
	rear_axle.rotation.x = wheels[2].rotation.x
	var shift := motion.previous_displacement.lerp(motion.displacement, fraction)
	var gaze := lerpf(motion.previous_gaze, motion.gaze_yaw, fraction)
	driver.rotation = Vector3(shift.z * 1.55, 0, -shift.x * 1.65)
	driver.position.y = .141 + shift.y * .52
	neck.rotation = Vector3(shift.z * .40, -gaze, shift.x * .64)
	eye.position = body.basis * (EYE_AT_REST + shift)
	eye.rotation = Vector3(-.245 + .66 * body.rotation.x + shift.z * 1.30, -gaze,
		.45 * body.rotation.z - shift.x * .68)
	rig.pose(vehicle.steer if is_nan(rack) else rack, lerpf(motion.previous_kick, motion.rim_kick, fraction))
	wheel.update(vehicle.velocity.length(), vehicle.rpm, vehicle.redline)
	for i in 2:
		var travel := vehicle.brake if i == 0 else vehicle.throttle
		pedals[i].rotation.x = -.43 * travel
		boots[i].position.z = -.552 - .013 * travel
		boots[i].rotation.x = -.042 * travel

func _loft(parent: Node3D, sections: Array[Vector4], mat: Material, at := Vector3.ZERO, sides := 36, power := 1.0, caps := true) -> MeshInstance3D:
	var shape := Loft.new()
	for s in sections:
		shape.ring(Vector3(0,s.y,s.x),Vector3.RIGHT*s.z,Vector3.UP*s.w,power)
	var part := shape.solid(parent,mat,sides,caps)
	part.position = at
	return part

func _round(parent: Node3D, sections: Array[Vector2], mat: Material, at := Vector3.ZERO, sides := 32) -> MeshInstance3D:
	var shape: Array[Vector4] = []
	for ring in sections:
		shape.append(Vector4(ring.x, 0.0, ring.y, ring.y))
	return _loft(parent, shape, mat, at, sides, 1.0, false)

func _pipe(parent: Node3D, path: PackedVector3Array, radii: PackedFloat32Array, mat: Material, sides := 12) -> MeshInstance3D:
	var rings: Array[PackedVector3Array] = []
	var closed := path[0].is_equal_approx(path[-1])
	var axis_a := Vector3.ZERO
	var last_tangent := Vector3.ZERO
	for i in path.size():
		var before := posmod(i - 1, path.size() - 1) if closed else maxi(0, i - 1)
		var after := (i + 1) % (path.size() - 1) if closed else mini(i + 1, path.size() - 1)
		var tangent := (path[after] - path[before]).normalized()
		if i == 0:
			var guide := Vector3.UP if absf(tangent.y) < 0.94 else Vector3.RIGHT
			axis_a = tangent.cross(guide).normalized()
		else:
			axis_a = Quaternion(last_tangent, tangent) * axis_a
		last_tangent = tangent
		var axis_b := tangent.cross(axis_a)
		var points := PackedVector3Array()
		for side in sides:
			var a := TAU * side / sides
			points.append(path[i] + (axis_a * cos(a) + axis_b * sin(a)) * radii[i])
		rings.append(points)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in range(rings.size() - 1):
		for side in sides:
			var next := (side + 1) % sides
			Geo.quad(tool, rings[ring][side], rings[ring][next], rings[ring + 1][next], rings[ring + 1][side])
	tool.generate_normals()
	tool.index()
	return Geo.mesh(parent, tool.commit(), mat)

func _frame() -> void:
	var outline := PackedVector3Array([
		Vector3(-0.28, 0.09, 0.66), Vector3(-0.37, 0.09, 0.61), Vector3(-0.42, 0.08, 0.35),
		Vector3(-0.41, 0.08, -0.37), Vector3(-0.38, 0.09, -0.54), Vector3(-0.27, 0.09, -0.84),
		Vector3(-0.20, 0.09, -0.91), Vector3(0.20, 0.09, -0.91), Vector3(0.27, 0.09, -0.84),
		Vector3(0.38, 0.09, -0.54), Vector3(0.41, 0.08, -0.37), Vector3(0.42, 0.08, 0.35),
		Vector3(0.37, 0.09, 0.61), Vector3(0.28, 0.09, 0.66), Vector3(-0.28, 0.09, 0.66)])
	var radii := PackedFloat32Array()
	radii.resize(outline.size())
	radii.fill(0.016)
	_pipe(body, outline, radii, frame)
	for z in [-0.61, -0.32, 0.36, 0.59]:
		Geo.tube(body, Vector3(-0.39, 0.095, z), Vector3(0.39, 0.095, z), 0.015, frame)
	Geo.box(body, Vector3(0.54, 0.012, 0.79), steel, Vector3(0, 0.093, -0.414))
	for side in [-1.0, 1.0]:
		Geo.tube(body, Vector3(side * 0.40, 0.091, FRONT_HUB_Z + 0.037), Vector3(side * 0.572, 0.123, FRONT_HUB_Z), 0.013, steel)
		Geo.tube(body, Vector3(side * 0.47, 0.072, -0.31), Vector3(side * 0.53, 0.072, 0.40), 0.015, frame)
		for z in [-0.67, -0.25, -0.02]:
			Geo.tube(body, Vector3(side * 0.231, 0.10, z), Vector3(side * 0.231, 0.107, z), 0.009, chrome, 6)
	Geo.tube(body, Vector3(-0.64, 0.139, REAR_HUB_Z), Vector3(0.64, 0.139, REAR_HUB_Z), 0.024, chrome)

func _tag(parent: Node3D, content: String, at: Vector3, size: float, tint: Color) -> Label3D:
	var sign_node := Geo.label(parent, content, at, size, tint)
	sign_node.font = tag_font
	sign_node.double_sided = false
	return sign_node

func _running_gear() -> void:
	for i in 4:
		var x: float = KartPhysics.WHEEL_X[i]
		var radius := KartPhysics.RADIUS if i >= 2 else KartPhysics.FRONT_RADIUS
		var width := .103 if i >= 2 else .067
		var side := signf(x)
		var hub_node := Node3D.new()
		hub_node.position = Vector3(x, radius, -KartPhysics.WHEEL_F[i])
		hub_node.name = ["LeftFrontHub", "RightFrontHub", "LeftRearHub", "RightRearHub"][i]
		body.add_child(hub_node)
		hubs.append(hub_node)
		var wheel_node := Node3D.new()
		hub_node.add_child(wheel_node)
		wheels.append(wheel_node)
		var tyre := _round(wheel_node, [
			Vector2(-.79 * width, .072), Vector2(-.99 * width, .084),
			Vector2(-1.01 * width, radius - .029), Vector2(-.97 * width, radius - .014),
			Vector2(-.85 * width, radius - .006), Vector2(-.66 * width, radius - .001),
			Vector2(-.31 * width, radius), Vector2(.31 * width, radius),
			Vector2(.66 * width, radius - .001), Vector2(.85 * width, radius - .006),
			Vector2(.97 * width, radius - .014), Vector2(1.01 * width, radius - .029),
			Vector2(.99 * width, .084), Vector2(.79 * width, .072)], gear.tyre, Vector3.ZERO, 56)
		tyre.rotation.y = PI / 2.0
		var outer := _round(wheel_node, [
			Vector2(.28 * width, .0008), Vector2(.30 * width, .032),
			Vector2(.44 * width, .043), Vector2(.63 * width, .051),
			Vector2(.78 * width, .056), Vector2(.98 * width, .060),
			Vector2(1.01 * width, .066), Vector2(1.00 * width, .071),
			Vector2(.96 * width, .072), Vector2(.38 * width, .071)], anodized, Vector3.ZERO, 48)
		outer.rotation.y = side * PI / 2.0
		var inner := _round(wheel_node, [
			Vector2(.11 * width, .003), Vector2(.48 * width, .037), Vector2(.63 * width, .052),
			Vector2(.93 * width, .062), Vector2(.95 * width, .072), Vector2(.30 * width, .072)],
			steel, Vector3.ZERO, 36)
		inner.rotation.y = -side * PI / 2.0
		var ring := TorusMesh.new()
		ring.inner_radius = .079
		ring.outer_radius = .081
		ring.rings = 48
		ring.ring_segments = 6
		Geo.mesh(wheel_node, ring, rubber_edge, Vector3(side * width * 1.006, 0, 0)).rotation.z = PI / 2
		var hub_x := side * width * 0.71
		Geo.tube(wheel_node, Vector3(hub_x * .78, 0, 0), Vector3(hub_x, 0, 0), .034, black, 24)
		Geo.tube(wheel_node, Vector3(hub_x, 0, 0), Vector3(hub_x + side * .017, 0, 0), .018, chrome, 12)
		gear.rim(wheel_node, side, width, radius)
		var valve := Vector3(side * width * .91, -.041, -.029)
		Geo.tube(wheel_node, valve, valve + Vector3(side * .011, -.005, -.003), .0043, black, 10)
		var sidewall := _tag(wheel_node, "APEX", Vector3(side * width * 1.026, radius - .033, 0), .024, Color("#d3cbb3"))
		sidewall.rotation.y = side * PI / 2.0
		batch.combine(wheel_node)
		if i < 2:
			var rod_shape := CylinderMesh.new()
			rod_shape.height = 1.0
			rod_shape.top_radius = .007
			rod_shape.bottom_radius = .007
			rod_shape.radial_segments = 10
			var rod := Node3D.new()
			rod.name = "LeftTieRod" if i == 0 else "RightTieRod"
			body.add_child(rod)
			Geo.mesh(rod, rod_shape, chrome)
			gear.spindle(hub_node, side, rod)
			batch.combine(hub_node)
			batch.combine(rod)

func _club_engine() -> void:
	# Air-cooled utility engine with a recoil housing, finned head and shielded muffler.
	var block := Vector3(.353, .210, .240)
	_loft(body, [Vector4(-.108, 0, .075, .063), Vector4(-.085, 0, .110, .078),
		Vector4(.070, 0, .110, .078), Vector4(.102, 0, .084, .065)], steel, block, 24, .65)
	Geo.tube(body, Vector3(.431, .178, .245), Vector3(.474, .178, .245), .060, black, 28)
	Geo.tube(body, Vector3(.248, .218, .228), Vector3(.227, .218, .228), .084, red, 32)
	Geo.tube(body, Vector3(.227, .218, .228), Vector3(.221, .218, .228), .035, black, 24)
	for i in 7:
		var r := Vector3(0, cos(TAU * i / 7), sin(TAU * i / 7))
		Geo.tube(body, Vector3(.226, .218, .228) + r * .044,
			Vector3(.226, .218, .228) + r * .066, .005, black, 8)
	for i in 6:
		Geo.box(body, Vector3(.12, .007, .112), steel, Vector3(.346, .277 + .010 * i, .277))
	for side in [-1.0, 1.0]:
		var guard := PackedVector3Array([Vector3(side*.409,.084,-.32), Vector3(side*.543,.093,-.380),
			Vector3(side*.641,.096,-.358), Vector3(side*.681,.098,-.296),
			Vector3(side*.694,.098,-.22), Vector3(side*.694,.098,.196),
			Vector3(side*.675,.098,.252), Vector3(side*.612,.093,.282),
			Vector3(side*.529,.091,.277), Vector3(side*.408,.086,.220)])
		_pipe(body, guard, PackedFloat32Array([.014,.017,.019,.020,.020,.020,.020,.019,.017,.014]), black, 16)

func _race_engine() -> void:
	var case_center := Vector3(.347, .170, .255)
	_loft(body, [
		Vector4(-.118, -.003, .065, .041), Vector4(-.097, .001, .106, .056),
		Vector4(-.055, .003, .112, .061), Vector4(.035, .005, .110, .065),
		Vector4(.085, -.002, .094, .058), Vector4(.111, -.003, .059, .039)],
		steel, case_center, 32, 0.73)
	Geo.tube(body, Vector3(.436, .178, .245), Vector3(.467, .178, .245), .066, chrome, 32)
	Geo.tube(body, Vector3(.468, .178, .245), Vector3(.477, .178, .245), .052, black, 32)
	Geo.tube(body, Vector3(.478, .178, .245), Vector3(.485, .178, .245), .029, anodized, 24)
	var cylinder := _round(body, [
		Vector2(0, .065), Vector2(.014, .080), Vector2(.081, .073),
		Vector2(.107, .077), Vector2(.123, .057)], chrome, Vector3(.347, .205, .267))
	cylinder.rotation.x = -1.66
	for i in 5:
		var y := .230 + i * .014
		Geo.box(body, Vector3(.157 - i * .004, .0046, .151), steel, Vector3(.348, y, .265))
	var head := _loft(body, [
		Vector4(-.075, 0, .062, .019), Vector4(-.060, 0, .079, .024),
		Vector4(.048, 0, .080, .025), Vector4(.070, 0, .067, .018)],
		red, Vector3(.345, .329, .264), 24, 0.70)
	head.rotation.x = -.05
	for x in [.297, .394]:
		for z in [.218, .314]:
			Geo.tube(body, Vector3(x, .343, z), Vector3(x, .354, z), .009, chrome, 6)
	Geo.tube(body, Vector3(.345, .345, .265), Vector3(.34, .383, .256), .009, cream, 12)
	_pipe(body, PackedVector3Array([Vector3(.340, .382, .255), Vector3(.326, .391, .242),
		Vector3(.302, .377, .208), Vector3(.306, .341, .177), Vector3(.336, .292, .127)]),
		PackedFloat32Array([.009, .008, .006, .005, .0045]), black)
	_loft(body, [
		Vector4(-.150, .004, .048, .035), Vector4(-.133, .006, .085, .065), Vector4(-.088, .005, .096, .075),
		Vector4(.035, 0, .092, .074), Vector4(.081, -.008, .057, .045), Vector4(.104, -.010, .024, .028)],
		black, Vector3(.323, .194, -.005), 30, 0.72)
	Geo.tube(body, Vector3(.333, .181, .09), Vector3(.345, .180, .158), .035, chrome, 18)
	_pipe(body, PackedVector3Array([Vector3(.364, .284, .324), Vector3(.380, .273, .365), Vector3(.408, .242, .419),
		Vector3(.415, .208, .474), Vector3(.405, .194, .526), Vector3(.368, .183, .564),
		Vector3(.309, .177, .584), Vector3(.236, .177, .591), Vector3(.123, .177, .593),
		Vector3(-.028, .177, .597), Vector3(-.117, .177, .601), Vector3(-.191, .177, .601),
		Vector3(-.284, .177, .604), Vector3(-.338, .175, .604)]),
		PackedFloat32Array([.026, .026, .027, .029, .035, .046, .051, .055, .055, .049, .033, .030, .030, .021]), steel, 24)
	Geo.tube(body, Vector3(-.328, .174, .604), Vector3(-.365, .174, .604), .024, chrome, 28)
	Geo.tube(body, Vector3(-.363, .174, .604), Vector3(-.367, .174, .604), .018, black, 24)
	Geo.tube(body, Vector3(.148, .176, .594), Vector3(.160, .176, .594), .054, chrome, 24)
	Geo.tube(body, Vector3(.265, .177, .588), Vector3(.278, .177, .588), .056, chrome, 24)

	var radiator := Node3D.new()
	radiator.position = Vector3(-.332, .260, .168)
	radiator.rotation.x = -.22
	body.add_child(radiator)
	Geo.box(radiator, Vector3(.159, .291, .038), steel, Vector3.ZERO)
	Geo.box(radiator, Vector3(.126, .235, .041), black, Vector3.ZERO)
	for i in 16:
		Geo.box(radiator, Vector3(.123, .0034, .048), chrome, Vector3(0, -.108 + i * .0145, 0))
	for x in [-.044, -.016, .016, .044]:
		Geo.box(radiator, Vector3(.0025, .233, .050), steel, Vector3(x, 0, 0))
	Geo.tube(radiator, Vector3(0, .142, 0), Vector3(0, .160, 0), .027, anodized, 14)
	batch.combine(radiator)

func _rear_drive() -> void:
	rear_axle.position = Vector3(0, KartPhysics.RADIUS, REAR_HUB_Z)
	body.add_child(rear_axle)
	_axle_disc(-.218, .084, false)
	_axle_disc(.482, .067, true)
	batch.combine(rear_axle)
	for x in [-.232, -.204]:
		Geo.box(body, Vector3(.014, .039, .048), red, Vector3(x, .206, REAR_HUB_Z + .023))
	Geo.box(body, Vector3(.040, .013, .048), red, Vector3(-.218, .227, REAR_HUB_Z + .023))
	_pipe(body, PackedVector3Array([Vector3(-.236,.214,.470), Vector3(-.25,.233,.458),
		Vector3(-.279,.196,.354), Vector3(-.282,.112,.206), Vector3(-.297,.103,-.407),
		Vector3(-.255,.115,-.609)]), PackedFloat32Array([.005,.005,.004,.004,.004,.004]), black)
	_drive_chain()

# Each slice has a hub, a web with open windows and an outer braking track or teeth.
func _axle_disc(x: float, radius: float, sprocket: bool) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 100 if sprocket else 72
	var half_width := .003 if sprocket else .004
	for i in steps:
		var a := Vector3(0, cos(TAU * i / steps), sin(TAU * i / steps))
		var b := Vector3(0, cos(TAU * (i + 1) / steps), sin(TAU * (i + 1) / steps))
		var edge_a := radius + (.003 if sprocket and i % 4 in [1, 2] else 0.0)
		var edge_b := radius + (.003 if sprocket and (i + 1) % 4 in [1, 2] else 0.0)
		var radii := [0.022, 0.034, radius * .77, radius]
		for band in 3:
			var period := 20 if sprocket else 9
			if band == 1 and i % period >= period / 3:
				continue
			var ri: float = radii[band]
			var ro: float = radii[band + 1]
			var corners := [a * ri, a * (edge_a if band == 2 else ro),
				b * (edge_b if band == 2 else ro), b * ri]
			var dx := Vector3(half_width, 0, 0)
			Geo.quad(mesh, corners[0]+dx, corners[1]+dx, corners[2]+dx, corners[3]+dx)
			Geo.quad(mesh, corners[3]-dx, corners[2]-dx, corners[1]-dx, corners[0]-dx)
			for k in 4:
				# Angular end walls are visible only where a web meets a window.
				if k == 0 and (band != 1 or i % period != 0):
					continue
				if k == 2 and (band != 1 or (i + 1) % period != period / 3):
					continue
				var j := (k + 1) % 4
				Geo.quad(mesh, corners[k]-dx, corners[j]-dx, corners[j]+dx, corners[k]+dx)
	mesh.generate_normals()
	mesh.index()
	Geo.mesh(rear_axle, mesh.commit(), anodized if sprocket else chrome, Vector3(x, 0, 0))
	Geo.tube(rear_axle, Vector3(x-.011,0,0), Vector3(x+.011,0,0), .028, steel, 32)
	for i in 6:
		var bolt := Vector3(x-.005, cos(TAU*i/6)*.030, sin(TAU*i/6)*.030)
		Geo.tube(rear_axle, bolt, bolt + Vector3(.010,0,0), .0034, black, 6)

func _drive_chain() -> void:
	var rear := Vector2(KartPhysics.RADIUS, REAR_HUB_Z)
	var clutch := Vector2(.178, .245)
	var centres := [rear, clutch]
	var radii := [.069, .032]
	var line := (clutch - rear).normalized()
	var normal := line.orthogonal()
	var tilt := asin((radii[0] - radii[1]) / rear.distance_to(clutch))
	var upper := (-normal).rotated(-tilt)
	var lower := normal.rotated(tilt)
	var path := Curve3D.new()
	for end in 2:
		var start := upper.angle() if end == 0 else lower.angle()
		var finish := lower.angle() if end == 0 else upper.angle()
		var arc := fposmod(finish - start, TAU)
		for i in 25:
			var yz: Vector2 = centres[end] + Vector2.from_angle(start + arc * i / 24.0) * float(radii[end])
			path.add_point(Vector3(.482, yz.x, yz.y))
	path.add_point(path.get_point_position(0))
	var length := path.get_baked_length()
	var count := roundi(length / .0095)
	for i in count:
		var a := path.sample_baked(length * i / count)
		var b := path.sample_baked(length * (i + 1) / count)
		var dx := Vector3(.005 if i % 2 == 0 else .0035, 0, 0)
		Geo.tube(body, a - dx, b - dx, .0025, black, 6)
		Geo.tube(body, a + dx, b + dx, .0025, black, 6)
		Geo.tube(body, a - dx * 1.3, a + dx * 1.3, .0022, steel, 8)

func _seat() -> void:
	var seat := Loft.new()
	for section: Vector4 in [
			Vector4(.102, .109, .118, .103), Vector4(.132, .107, .167, .162),
			Vector4(.177, .122, .194, .171), Vector4(.221, .161, .195, .133),
			Vector4(.300, .214, .195, .095), Vector4(.390, .240, .188, .067),
			Vector4(.475, .267, .170, .043), Vector4(.525, .275, .156, .031),
			Vector4(.547, .274, .128, .021), Vector4(.553, .273, .088, .005)]:
		seat.ring(Vector3(0,section.x,section.y+.012),Vector3.RIGHT*section.z,Vector3.FORWARD*section.w,.70)
	seat.solid(body,black,44)
	seat.inlay(body,rubber_edge,[Vector3(3.0,-1.85,-1.29),Vector3(4,-2.06,-1.08),
		Vector3(6.9,-2.18,-.96),Vector3(7.7,-2.02,-1.12)],.00165,24)
	var pad := Geo.material(Color("#20292f"),.52,.14)
	seat.inlay(body,pad,[Vector3(3.65,-1.67,-1.47),Vector3(4.89,-1.92,-1.22),
		Vector3(6.95,-2.08,-1.06),Vector3(7.31,-1.98,-1.16)],.00265,24)
	for side: float in [-1,1]:
		var edge := PackedVector3Array()
		for s in range(3,9):
			var a := -PI*.5 + side*(.48 + s*.026)
			edge.append(seat.point(s,a,.0014))
		Loft.cord(body,edge,.0056,rubber_edge,8)
		for s in [3.64,5.67,6.8]:
			var a := -PI*.5+side*.72
			var at := seat.point(s,a,.002)
			var axis := Vector3(side*.32,0,1).normalized()
			Geo.tube(body,at-axis*.002,at+axis*.004,.012,steel,16)
			Geo.tube(body,at+axis*.004,at+axis*.008,.0064,chrome,6)
			if s==5.67:
				var strut := Vector3(side*.245,.107,.345)
				Geo.tube(body,strut,at,.009,steel)
				Geo.tube(body,strut,strut.lerp(at,.14),.012,black)
		var s1 := seat.point(6.66,-PI*.5+side*.38,.0034)
		var s2 := seat.point(6.31,-PI*.5+side*.12,.0035)
		Loft.cord(body,[s1,s2],.005,plastic,8)
		Loft.cord(body,[s1-Vector3.UP*.026,s2-Vector3.UP*.026],.0035,cream,8)
	for side in [-1.0, 1.0]:
		_pipe(body, PackedVector3Array([Vector3(side * .150, .156, -.015), Vector3(side * .193, .193, .051),
			Vector3(side * .201, .248, .126), Vector3(side * .192, .341, .176),
			Vector3(side * .180, .438, .219), Vector3(side * .148, .525, .244)]),
			PackedFloat32Array([.007, .008, .0085, .0085, .0075, .0045]), rubber_edge)
		Geo.tube(body, Vector3(side * .165, .108, .275), Vector3(side * .181, .275, .255), .009, steel)

func _controls() -> void:
	_seat()
	var tank := _loft(body, [
		Vector4(-.422, .152, .045, .024), Vector4(-.390, .163, .089, .057),
		Vector4(-.310, .173, .090, .078), Vector4(-.190, .170, .082, .055),
		Vector4(-.138, .156, .043, .025)], cream, Vector3.ZERO, 28, .78)
	tank.rotation.x = .015
	Geo.tube(body, Vector3(0, .237, -.281), Vector3(0, .256, -.281), .027, black, 20)
	Geo.tube(body,Vector3(0,.256,-.281),Vector3(0,.263,-.281),.022,red,20)
	Geo.tube(body,Vector3(0,.263,-.281),Vector3(0,.267,-.281),.008,steel,12)
	Loft.cord(body,[Vector3(0,.266,-.281),Vector3(.015,.278,-.308),Vector3(.047,.267,-.336),
		Vector3(.072,.238,-.361),Vector3(.089,.167,-.399)],.0038,black,8)
	cockpit.name = "Column"
	cockpit.position = Vector3(0, .433, -.266)
	cockpit.rotation.x = -.575
	body.add_child(cockpit)
	gear.linkage(body, yoke, cockpit, frame)
	batch.combine(yoke)
	cockpit.add_child(steering)
	wheel.build(steering, plastic, tag_font)
	for side in [-1.0, 1.0]:
		var hand := gloves.hand(steering, side)
		batch.combine(hand)
		_pedal(side)

func _pedal(side: float) -> void:
	var pivot := Vector3(side * .163, .095, -.738)
	Geo.tube(body, pivot - Vector3.RIGHT * .041, pivot + Vector3.RIGHT * .041, .008, steel)
	var pedal := Node3D.new()
	pedal.position = pivot
	body.add_child(pedal)
	pedals.append(pedal)
	for x in [-.027, .027]:
		Geo.tube(pedal, Vector3(x, 0, 0), Vector3(x, .072, .015), .005, chrome, 12)
	for y in [.035, .051, .069]:
		Geo.tube(pedal, Vector3(-.031, y, y * .22), Vector3(.031, y, y * .22), .0055, rubber_edge)
	batch.combine(pedal)

func _driver() -> void:
	driver.name = "Driver"
	driver.position = Vector3(0, .141, .088)
	body.add_child(driver)
	var torso: Array[Vector4] = [
		Vector4(.015, -.062, .120, .094), Vector4(.055, -.061, .152, .115),
		Vector4(.143, -.074, .146, .110), Vector4(.218, -.093, .147, .107),
		Vector4(.291, -.107, .173, .115), Vector4(.366, -.100, .192, .115),
		Vector4(.417, -.083, .202, .095), Vector4(.448, -.064, .178, .075),
		Vector4(.473, -.041, .127, .064), Vector4(.485, -.018, .071, .052)]
	var suit := Loft.new()
	for layer in torso:
		suit.ring(Vector3(0,layer.x,-layer.y),Vector3.RIGHT*layer.z,Vector3.FORWARD*layer.w,.83)
	suit.solid(driver,fabric,48)
	for side: float in [-1,1]:
		var panels: Array[Vector3] = []
		var trims: Array[Vector3] = []
		var stripes: Array[Vector3] = []
		for line: Vector3 in [Vector3(1,.22,.29),Vector3(2.9,.28,.71),Vector3(4,.31,.86),
				Vector3(5.30,.12,1.35),Vector3(6,.06,1.29),Vector3(7.15,-.36,.81),Vector3(8,-.40,.01)]:
			var a := line.y if side > 0 else PI - line.z
			var b := line.z if side > 0 else PI - line.y
			panels.append(Vector3(line.x,a,b))
			trims.append(Vector3(line.x,b-.028,b+.036) if side>0 else Vector3(line.x,a-.036,a+.028))
			stripes.append(Vector3(line.x,lerpf(a,b,.36),b-.042) if side>0 else Vector3(line.x,a+.042,lerpf(b,a,.36)))
		suit.inlay(driver,fabric_panel,panels,.0018)
		suit.inlay(driver,fabric_red,stripes,.0033)
		suit.inlay(driver,cream,trims,.0042,6)
	var emblem := _tag(driver,"APEX",Vector3(-.042,.344,-.021),.029,Color("#f3f2e3"))
	emblem.basis = Basis(Vector3.UP,PI+.13)
	var zipper := PackedVector3Array()
	var piping := PackedFloat32Array()
	for section in torso.slice(2, 10):
		zipper.append(Vector3(.012, section.x, -section.y - section.w - .002))
		piping.append(.0035)
	_pipe(driver, zipper, piping, black, 8)
	var pull := zipper[-2]
	Geo.tube(driver, pull, pull + Vector3(.006, -.019, -.003), .0028, chrome, 8)
	suit.inlay(driver,fabric_panel,[Vector3(5,-2.76,-.38),Vector3(6,-2.47,-.67),
		Vector3(7,-2.2,-.95),Vector3(8,-2.12,-1.02),Vector3(9,-2.00,-1.12)],.0021,24)
	for side: float in [-1,1]:
		var back_ranges: Array[Vector3] = []
		for i in 5:
			var t := float(i) / 4.0
			var a := lerpf(-.88, -1.26, t)
			var b := a + lerpf(.19, .28, t)
			back_ranges.append(Vector3(3+i,a,b) if side > 0.0 else Vector3(3+i,-PI-b,-PI-a))
		suit.inlay(driver,fabric_red,back_ranges,.0032,9)
	var collar := Loft.new()
	for row in [[.446,.039,.090],[.469,.026,.086],[.481,.021,.081],[.490,.014,.078],[.516,.004,.066]]:
		collar.ring(Vector3(0,row[0],row[1]),Vector3.RIGHT*row[2],Vector3.FORWARD*row[2])
	collar.solid(driver,gloves.suit,32)
	collar.inlay(driver,fabric_red,[Vector3(1.8,0,TAU),Vector3(2.49,0,TAU)],.0015,36)
	_helmet()

	for side in [-1.0, 1.0]:
		var knee := Vector3(side * .146, .248, -.248)
		var ankle := Vector3(side * .163, .129, -.552)
		_pipe(body, PackedVector3Array([Vector3(side * .107, .164, .104), Vector3(side * .114, .199, .032),
			Vector3(side * .125, .218, -.070), Vector3(side * .138, .240, -.174), knee,
			Vector3(side * .152, .220, -.323), Vector3(side * .158, .178, -.444), ankle]),
			PackedFloat32Array([.080, .084, .082, .071, .065, .056, .047, .033]), fabric, 20)
		var pad := Loft.new()
		for r in [[-.090,.007,.032,.010],[-.060,.039,.053,.012],[-.026,.053,.059,.015],
				[.011,.057,.062,.015],[.054,.055,.060,.013],[.090,.040,.044,.012]]:
			var at := knee + Vector3(0,r[1],r[0])
			pad.ring(at,Vector3.RIGHT*r[2],Vector3.UP*r[3],.7)
		pad.solid(body,gloves.stretch,20)
		for row in [1.2,1.9,2.6]:
			pad.inlay(body,gloves.suit,[Vector3(row,.60,2.54),Vector3(row+.19,.62,2.52)],.0015)
		pad.inlay(body,gloves.accent,[Vector3(3.7,.42,2.71),Vector3(4.03,.63,2.51)],.0019)
		var boot := Node3D.new()
		boot.position = ankle
		body.add_child(boot)
		boots.append(boot)
		_loft(boot, [Vector4(-.172, -.005, .027, .011), Vector4(-.149, .001, .045, .026),
			Vector4(-.103, .005, .050, .033), Vector4(-.047, .015, .042, .039),
			Vector4(-.006, .026, .037, .054), Vector4(.034, .021, .036, .046),
			Vector4(.045, .006, .029, .027)], black, Vector3.ZERO, 32, .75)
		_loft(boot, [Vector4(-.172, -.020, .026, .005), Vector4(-.151, -.025, .045, .011),
			Vector4(-.078, -.025, .050, .011), Vector4(-.019, -.025, .04, .011),
			Vector4(.041, -.024, .031, .009)], rubber_edge, Vector3.ZERO, 26, .7)
		for i in 4:
			var z := -.110 + i * .016
			var y := .037 + .0045 * i
			for dir: float in [-1,1]:
				Geo.tube(boot,Vector3(-.017*dir,y,z),Vector3(.017*dir,y+.005,z+.012),.00165,seam,6)
		Geo.box(boot, Vector3(.012, .014, .075), fabric_red, Vector3(side * .042, .006, -.056))
		batch.combine(boot)
		for upper in [true, false]:
			var sleeve := gloves.sleeve(body, upper, side)
			batch.combine(sleeve)

func _helmet() -> void:
	neck.name = "Neck"
	driver.add_child(neck)
	neck.position = Vector3(0, .495, -.005)
	var helmet := Helmet.new().build(neck,plastic,red,number_plate,tag_font)
	batch.combine(helmet)
	for part in helmet.get_children():
		if part is VisualInstance3D:
			part.layers = 1 << (UPPER_BODY_LAYER - 1)
