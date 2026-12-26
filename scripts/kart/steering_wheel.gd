extends RefCounted

const Geo = preload("res://scripts/geometry.gd")
const Loft = preload("res://scripts/kart/skin.gd")
const Gloves = preload("res://scripts/kart/gloves.gd")
const SEGMENTS := 112
const RIM := Gloves.RIM_RADIUS

var leather := Geo.material(Color("#191d21"),.76)
var binding := Geo.material(Color("#0b1014"),.54)
var rim_seam := Geo.material(Color("#8b9391"),.7)
var alloy := Geo.material(Color("#737f85"),.32,.58)
var dark := Geo.material(Color("#2a353b"),.38,.48)
var bright := Geo.material(Color("#b7c3c3"),.23,.72)
var bezel := Geo.material(Color("#181c20"),.51,.21)
var paint: StandardMaterial3D
var ivory := Geo.material(Color("#e1e3d7"),.68)
var screen := Geo.material(Color("#0c191e"))
var green := Geo.material(Color("#83ec87"))
var yellow := Geo.material(Color("#ffbf42"))
var red := Geo.material(Color("#ff583b"))
var dim := Geo.material(Color("#293739"))
var speed_digits: Label3D
var rev_digits: Label3D
var lights: Array[MeshInstance3D] = []
var typeface: Font

func build(wheel: Node3D, dye: StandardMaterial3D, font: Font) -> void:
	paint = dye
	typeface = font
	wheel.name = "SteeringWheel"
	_rim(wheel)
	_spokes(wheel)
	_logger(wheel)

func update(speed_mps: float, rpm: float, limit: float) -> void:
	var speed := str(roundi(speed_mps * 3.6))
	if speed_digits.text != speed:
		speed_digits.text = speed
	var revs := str(roundi(rpm / 10.0) * 10)
	if rev_digits.text != revs:
		rev_digits.text = revs
	for i in lights.size():
		var lit := rpm / limit >= .35 + i * .087
		var active := green if i < 4 else (yellow if i < 6 else red)
		var material := active if lit else dim
		if lights[i].material_override != material:
			lights[i].material_override = material

func _rim_centre(a: float) -> Vector3:
	var y := RIM * sin(a)
	# Blend into the bottom flat over a short fillet.
	if y < -.092:
		y = -.108 + pow(maxf(0.0,y+.124),2.0) / .064
	return Vector3(RIM * cos(a),y,0)

func _rim(wheel: Node3D) -> void:
	var rim := Loft.new()
	var step := TAU / SEGMENTS
	for i in range(SEGMENTS + 1):
		var a := (i % SEGMENTS) * step
		var p := _rim_centre(a)
		var tangent := (_rim_centre(a+step) - _rim_centre(a-step)).normalized()
		var out := Vector3(tangent.y, -tangent.x, 0)
		var grip := pow(absf(cos(a)), 7.0)
		var stop := smoothstep(.038,.064,p.y) * (1.0-smoothstep(.064,.083,p.y))
		var width := .0148 + .0027*grip + .0036*stop
		rim.ring(p - out * stop * .0033, out * width, Vector3.FORWARD * (.0157 + grip*.0033), .90)
	rim.solid(wheel,leather,20,false)
	# Continuous leather binding with a tactile 12 o'clock marker.
	for stripe in [[26.0,26.6,ivory],[26.75,29.25,paint],[29.4,30.0,ivory],
			[8.6,9.7,binding],[46.3,47.4,binding],[64.0,65.1,binding],[102.9,104.0,binding]]:
		rim.inlay(wheel,stripe[2],[Vector3(stripe[0],0,TAU),Vector3(stripe[1],0,TAU)],.00096,24)
	for span in [Vector2i(10,26),Vector2i(30,46),Vector2i(65,103)]:
		var seam := PackedVector3Array()
		for j in range(span.x,span.y+1):
			seam.append(rim.point(j,-2.43,.00026))
		Loft.cord(wheel,seam,.00081,binding,6)
		for j in range(span.x, span.y):
			var a := rim.point(j+.10,-2.60,.00084)
			var b := rim.point(j+.69,-2.26,.00084)
			Geo.tube(wheel,a,b,.00077,rim_seam,5)
			Geo.tube(wheel,b,rim.point(j+.96,-2.60,.00084),.00065,paint,5)
	for j in [68,100]:
		rim.inlay(wheel,paint,[Vector3(j-.36,0,TAU),Vector3(j+.36,0,TAU)],.00085,20)

func _spokes(wheel: Node3D) -> void:
	for tip in [Vector3(-.137,.012,0), Vector3(.137,.012,0), Vector3(0,-.108,0)]:
		var along: Vector3 = tip.normalized()
		var across := Vector3(-along.y,along.x,0)
		var reach: float = tip.length()
		# Pairs of machined rails separate to form open spokes. Each has a
		# bevelled edge, a recessed face and a return into the rim.
		for side in [-1.0,1.0]:
			var rail := Loft.new()
			for row in [[.019,.009,.011],[.036,.011,.012],[.047,.013,.009],
					[reach*.62,.016,.0075],[reach*.82,.017,.008],[reach*.91,.014,.013],[reach,.012,.017]]:
				var p: Vector3 = along * row[0] + across * (side * row[1]) + Vector3.FORWARD * .003
				rail.ring(p,across*row[2],Vector3.BACK*.0052,.38)
			rail.solid(wheel,alloy,16)
			rail.inlay(wheel,dark,[Vector3(.2,.71,2.42),Vector3(2,.59,2.54),Vector3(4.68,.82,2.31),
				Vector3(5.35,1.04,2.09)],.00057,10)
		var anchor := along*(reach-.022) - Vector3.BACK*.002
		var bridge := Geo.box(wheel,Vector3(.023,.039,.008),dark,anchor)
		bridge.rotation.z=atan2(along.y,along.x)
		_bolt(wheel,anchor+Vector3.BACK*.0042,.0038)
	# Anodized boss, central locking nut, washer and socket-head bolts.
	Geo.tube(wheel,Vector3(0,0,-.040),Vector3(0,0,.006),.0355,dark,36)
	Geo.tube(wheel,Vector3(0,0,.006),Vector3(0,0,.009),.0328,paint,36)
	Geo.tube(wheel,Vector3(0,0,.009),Vector3(0,0,.012),.029,bezel,36)
	Geo.tube(wheel,Vector3(0,0,.012),Vector3(0,0,.014),.015,bright,32)
	Geo.tube(wheel,Vector3(0,0,.014),Vector3(0,0,.020),.012,dark,6)
	Geo.tube(wheel,Vector3(0,0,.020),Vector3(0,0,.021),.0065,binding,16)
	for i in 6:
		var a := (i+.5)*PI/3
		_bolt(wheel,Vector3(.023*cos(a),.023*sin(a),.012),.00345)

func _bolt(wheel: Node3D, at: Vector3, radius: float) -> void:
	var axis := Vector3.BACK*radius
	Geo.tube(wheel,at,at+axis*.63,radius,bright,12)
	Geo.tube(wheel,at+axis*.63,at+axis*.78,radius*.57,binding,6)

func _text(parent: Node3D, text: String, where: Vector3, height: float, color: Color) -> Label3D:
	var label := Geo.label(parent,text,where,height,color)
	label.font = typeface
	label.double_sided = false
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return label

func _logger(wheel: Node3D) -> void:
	var centre := Vector3(0,.061,.012)
	var case := Loft.new()
	for s in [[-.022,.058,.027],[-.015,.070,.032],[-.007,.077,.039],
			[.010,.077,.039],[.017,.072,.035],[.020,.068,.032]]:
		case.ring(centre+Vector3.BACK*s[0],Vector3.RIGHT*s[1],Vector3.UP*s[2],.27)
	case.solid(wheel,bezel,48)
	case.inlay(wheel,dark,[Vector3(2.97,0,TAU),Vector3(4,0,TAU)],.0007,48)
	# Sealed rear cover and a strain-relieved lead, visible from the nose.
	var back := centre + Vector3.FORWARD * .022
	Geo.box(wheel,Vector3(.079,.039,.004),binding,back)
	for i in 5:
		Geo.box(wheel,Vector3(.065,.0029,.003),dark,back + Vector3(0,(i-2)*.0061,-.003))
	for side in [-1.0,1.0]:
		for row in [-1.0,1.0]:
			var p := back + Vector3(side * .048,row * .016,0)
			Geo.tube(wheel,p,p+Vector3.FORWARD*.0018,.0024,alloy,10)
	var port := back + Vector3(-.029,-.013,-.005)
	Geo.tube(wheel,port,port+Vector3.FORWARD*.009,.0068,dark,12)
	Loft.cord(wheel,[port,port+Vector3.FORWARD*.012,Vector3(-.027,.044,-.039),
		Vector3(-.017,.023,-.049),Vector3(0,.009,-.052)],.0031,binding)
	screen.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	Geo.box(wheel,Vector3(.114,.047,.002),screen,centre+Vector3(0,-.003,.021))
	var ink := Color("#edf7de")
	speed_digits = _text(wheel,"0",centre+Vector3(-.027,.002,.0228),.035,ink)
	_text(wheel,"KM/H",centre+Vector3(-.027,-.018,.0228),.0082,Color("#aabbb4"))
	rev_digits = _text(wheel,"0000",centre+Vector3(.029,-.008,.0228),.0158,ink)
	_text(wheel,"RPM",centre+Vector3(.029,.009,.0228),.0096,Color("#d4f06c"))
	Geo.box(wheel,Vector3(.0009,.035,.0006),alloy,centre+Vector3(.001,-.003,.0222))
	for side in [-1.0,1.0]:
		var at := centre + Vector3(side * .064,-.003,.020)
		Geo.tube(wheel,at,at+Vector3.BACK*.003,.0057,binding,18)
		Geo.tube(wheel,at+Vector3.BACK*.003,at+Vector3.BACK*.004,.0037,paint,14)
		for y in [-.023,.021]:
			_bolt(wheel,centre+Vector3(side*.063,y,.018),.0023)
	for mat in [green,yellow,red,dim]:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var rev_bar := Node3D.new()
	rev_bar.name = "RevLights"
	rev_bar.position = centre + Vector3(0,.027,.021)
	wheel.add_child(rev_bar)
	for i in 8:
		var light := Geo.box(rev_bar,Vector3(.0109,.0045,.0018),dim,Vector3((i-3.5)*.0131,0,0))
		light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lights.append(light)
