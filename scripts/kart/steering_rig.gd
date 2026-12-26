extends RefCounted

const Physics = preload("res://scripts/kart_physics.gd")
const Gloves = preload("res://scripts/kart/gloves.gd")
const Gear = preload("res://scripts/kart/running_gear.gd")
const HUMERUS := .267
const FOREARM := .244
const MAX_REACH := HUMERUS + FOREARM - .002

var driver: Node3D
var column: Node3D
var wheel: Node3D
var yoke: Node3D
var hands: Array[Node3D] = []
var arms: Array[Node3D] = []
var hubs: Array[Node3D] = []
var rods: Array[Node3D] = []

# A replay duplicates the body and shares its meshes, but needs independent
# joints. Bind by name once so that changes to the batching order are harmless.
func _init(body: Node3D) -> void:
	driver = body.get_node("Driver")
	column = body.get_node("Column")
	wheel = column.get_node("SteeringWheel")
	yoke = body.get_node("SteeringYoke")
	for side in ["Left", "Right"]:
		hands.append(wheel.get_node(side + "Glove"))
		arms.append(body.get_node(side + "UpperArm"))
		arms.append(body.get_node(side + "Forearm"))
		hubs.append(body.get_node(side + "FrontHub"))
		rods.append(body.get_node(side + "TieRod"))

func pose(rack: float, kick := 0.0) -> void:
	wheel.rotation.z = -rack * 2.12 + kick
	yoke.rotation.y = -rack * 1.36
	var pivot := column.transform * wheel.transform
	var tangent := tan(rack)
	for i in 2:
		var side := float(i * 2 - 1)
		var hand := pivot * hands[i].transform
		_pose_arm(i, side, hand)
		hubs[i].rotation.y = -Physics.front_angle(tangent, Physics.WHEEL_X[i])
		_place_link(rods[i], yoke.transform * Gear.pin(side), hubs[i].transform * Gear.end(side))

func _place_link(link: Node3D, from: Vector3, to: Vector3) -> void:
	link.position = (from + to) * .5
	link.quaternion = Quaternion(Vector3.UP, (to - from).normalized())
	link.scale.y = from.distance_to(to)

# Work entirely in chassis space. Even at the far end of a long track,
# the wrist closes on its grip without subtracting large world coordinates.
func _pose_arm(i: int, side: float, hand: Transform3D) -> void:
	var shoulder := driver.transform * Vector3(side * .17, .407, .082)
	var wrist := hand * Gloves.WRIST
	var reach := wrist - shoulder
	var along := reach.normalized()
	var pole := Vector3(side * .64, -.84, .13)
	var bend := (pole - along * along.dot(pole)).normalized()
	# Let the shoulder follow a long reach under the suit. The elbow never
	# quite locks and neither sleeve stretches when the driver leans back.
	var d := reach.length()
	if d > MAX_REACH - .016:
		var t := clampf((d - MAX_REACH + .016) / .032, 0.0, 1.0)
		d = minf(MAX_REACH, d - .016 * t*t)
		shoulder = wrist - along * d
	var top := (d*d + HUMERUS*HUMERUS - FOREARM*FOREARM) / (2.0*d)
	var elbow := shoulder + along * top + bend * sqrt(maxf(0.0, HUMERUS*HUMERUS - top*top))
	_place_sleeve(arms[2*i], shoulder, elbow, Vector3(side, .34, .14))
	_place_sleeve(arms[2*i + 1], elbow, wrist, hand.basis.z + Vector3(side*.3, .61, 0))

func _place_sleeve(link: Node3D, from: Vector3, to: Vector3, dorsal: Vector3) -> void:
	var span := to - from
	var along := span.normalized()
	var across := along.cross(dorsal).normalized()
	link.transform = Transform3D(Basis(across, span, across.cross(along)), from)
