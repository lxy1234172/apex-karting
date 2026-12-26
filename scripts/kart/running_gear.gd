extends RefCounted

const Geo = preload("res://scripts/geometry.gd")
const Loft = preload("res://scripts/kart/skin.gd")
const YOKE_ROOT := Vector3(0,.119,-.564)
const YOKE_PIN := Vector3(.056,0,.054)
const TRACK_ROD_END := Vector3(-.101,-.007,.058)

var tyre := ShaderMaterial.new()
var black := Geo.material(Color("#191e21"),.79)
var bright := Geo.material(Color("#abb6b5"),.26,.71)
var nut := Geo.material(Color("#565e61"),.37,.66)
var dish := Geo.material(Color("#bc8c48"),.32,.54)
var collar := Geo.material(Color("#805839"),.48,.35)
var mark := Geo.material(Color("#d5b449"),.60)

func _init() -> void:
	tyre.shader = preload("res://assets/kart_slick.gdshader")

static func end(side: float) -> Vector3:
	return Vector3(side * TRACK_ROD_END.x,TRACK_ROD_END.y,TRACK_ROD_END.z)

static func pin(side: float) -> Vector3:
	return Vector3(side * YOKE_PIN.x,YOKE_PIN.y,YOKE_PIN.z)

func linkage(body: Node3D, yoke: Node3D, cockpit: Node3D, frame: Material) -> void:
	yoke.position = YOKE_ROOT
	yoke.name = "SteeringYoke"
	body.add_child(yoke)
	var top := cockpit.position
	var axis := cockpit.basis.z
	var joint := top - axis*.080
	Geo.tube(body,YOKE_ROOT, joint,.0128,bright,18)
	Geo.tube(body,joint, top, .016,nut,18)
	Geo.tube(body,top-axis*.052,top-axis*.032,.029,collar,24)
	Geo.tube(body,top-axis*.057,top-axis*.052,.030,bright,24)
	Geo.tube(body,top-axis*.063,top-axis*.057,.024,black,24)
	var bracket := YOKE_ROOT.lerp(joint,.59)
	var rod := (joint-YOKE_ROOT).normalized()
	Geo.tube(body,bracket-rod*.025,bracket+rod*.025,.022,black,22)
	Geo.tube(body,bracket-rod*.016,bracket+rod*.016,.023,nut,22)
	Geo.tube(body,bracket+rod*.011,bracket+rod*.016,.024,bright,22)
	Geo.tube(body,YOKE_ROOT-Vector3.UP*.023,YOKE_ROOT+Vector3.UP*.040,.021,black,18)
	for side: float in [-1,1]:
		var at := pin(side)
		Geo.tube(yoke,Vector3.ZERO,at,.010,nut)
		Geo.tube(yoke,at-Vector3.UP*.013,at+Vector3.UP*.011,.012,collar)
		Geo.tube(yoke,at+Vector3.UP*.011,at+Vector3.UP*.022,.0085,bright,6)
		var foot := Vector3(.116*side,.098,-.479)
		var clamp_at := bracket+Vector3(side*.021,0,0)
		Geo.tube(body,foot,clamp_at,.0095,frame)
		Geo.tube(body,bracket,clamp_at+Vector3(side*.012,0,0),.010,bright,6)
		Geo.tube(body,foot-Vector3.UP*.007,foot+Vector3.UP*.010,.016,black)
		Geo.tube(body,Vector3(side*.244,.090,-.58),Vector3(side*.455,.116,-.565),.014,frame)
		Geo.tube(body,Vector3(side*.307,.095,-.392),Vector3(side*.455,.116,-.565),.013,frame)
	# Coiled logger harness tied to the column, behind the wheel.
	var spiral := PackedVector3Array()
	for i in 55:
		var f := i/54.0
		var a := f*TAU*4.5
		spiral.append(joint.lerp(bracket,f)+Vector3(.032+.007*cos(a),.005*sin(a),-.005*sin(a)))
	Loft.cord(body,spiral,.0026,black,6)
	Loft.cord(body,[joint+Vector3(.039,0,0),joint+Vector3(.041,.019,.004),
		top+Vector3(.050,.049,-.023)],.0033,black)
	Loft.cord(body,[spiral[-1],bracket+Vector3(.038,-.015,0),Vector3(.109,.113,-.474)],.003,black)

func spindle(hub: Node3D, side: float, link: Node3D) -> void:
	var at := end(side)
	var pin_at := Vector3(-side*.094,0,0)
	Geo.tube(hub,Vector3.ZERO,pin_at,.018,bright,16)
	Geo.tube(hub,pin_at,at,.0105,nut)
	Geo.tube(hub,pin_at-Vector3.UP*.040,pin_at+Vector3.UP*.033,.014,collar,14)
	Geo.tube(hub,pin_at+Vector3.UP*.033,pin_at+Vector3.UP*.042,.0125,bright,6)
	Geo.tube(hub,pin_at-Vector3.UP*.018,pin_at+Vector3.UP*.022,.019,black,16)
	Geo.tube(hub,at-Vector3.UP*.016,at+Vector3.UP*.016,.009,bright,6)
	Geo.tube(hub,at-Vector3.UP*.008,at+Vector3.UP*.008,.014,nut,16)
	Geo.tube(hub,pin_at-Vector3.UP*.025,pin_at-Vector3.UP*.016,.020,nut,16)
	# Rod length is normalized along its local Y until the arm is posed.
	for s in [-1,1]:
		Geo.tube(link,Vector3.UP*.402*s,Vector3.UP*.479*s,.009,black,10)
		Geo.tube(link,Vector3.UP*.386*s,Vector3.UP*.405*s,.0095,collar,6)

func rim(wheel: Node3D, side: float, width: float, radius: float) -> void:
	var axis := Vector3.RIGHT * side
	# A rolled magnesium bead and three ribs leave a genuine deep dish.
	for r in [.0715,.064]:
		var lip := TorusMesh.new()
		lip.inner_radius = r-.00195
		lip.outer_radius = r+.00195
		lip.rings = 36
		lip.ring_segments = 6
		var edge := Geo.mesh(wheel,lip,bright if r>.07 else collar,axis*width*1.005)
		edge.rotation.z=PI/2
	for i in 3:
		var a := TAU*i/3.0+.39
		var out := Vector3(0,cos(a),sin(a))
		var across := Vector3(0,-sin(a),cos(a))
		var rib := Loft.new()
		for v in [[.021,.62,.013],[.035,.65,.011],[.051,.81,.0075],[.062,.95,.0055]]:
			var p: Vector3 = axis*width*v[1] + out*v[0]
			rib.ring(p,across*v[2],Vector3.RIGHT*.004,.56)
		rib.solid(wheel,dish,10)
		var stud := axis*width*.71 + out*.031
		Geo.tube(wheel,stud,stud+axis*.006,.0102,black,14)
		Geo.tube(wheel,stud+axis*.006,stud+axis*.014,.0075,bright,6)
		Geo.tube(wheel,stud+axis*.014,stud+axis*.015,.0045,nut,12)
		var plug := axis*width*.999 + out*.060
		Geo.tube(wheel,plug-axis*.007,plug+axis*.002,.004,bright,8)
	var endcap := axis*(width*.71+.018)
	Geo.tube(wheel,endcap-axis*.003,endcap,.016,collar,12)
	Geo.tube(wheel,endcap,endcap+axis*.001,.011,nut,6)
	Geo.tube(wheel,endcap+axis*.001,endcap+axis*.002,.006,black,12)
	var indicator := axis*width*1.006 + Vector3(0,-.049,radius-.047)
	Geo.tube(wheel,indicator-axis*.002,indicator+axis*.0008,.0045,mark,14)
