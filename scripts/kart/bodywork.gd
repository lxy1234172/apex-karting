extends RefCounted

# The two chassis share frame hardpoints, number-plate widths and steering
# clearance. The sport nose has taller corner shoulders than the rental shell.
const Geo = preload("res://scripts/geometry.gd")
const Loft = preload("res://scripts/kart/skin.gd")
const INK := Color("#121e26")
var body: Node3D
var paint: StandardMaterial3D
var dark := Geo.material(Color("#172732"),.39,.16)
var skirt := Geo.material(Color("#191f22"),.74)
var recess := Geo.material(Color("#101518"),.89)
var border := Geo.material(Color("#41494a"),.52)
var foil := Geo.material(Color("#e8e6d8"),.40)
var bolt := Geo.material(Color("#9ca6a6"),.34,.52)
var pin: StandardMaterial3D
var shadow: StandardMaterial3D
var plate: String
var club: bool
var typeface: Font

func build(parent: Node3D, basic: bool, number: String, team: StandardMaterial3D, secondary: StandardMaterial3D, font: Font) -> void:
	body = parent
	club = basic
	paint = team
	plate = number
	typeface = font
	shadow = secondary
	pin = Geo.material(Color("#d6ed66") if club else Color("#ffbe43"),.48)
	_bumper()
	_nose()
	_rear()
	for side: float in [-1,1]:
		_pod(side)

func _lettering(text: String, at: Vector3, size: float, tint: Color, face: Basis) -> void:
	var letter := Geo.label(body,text,at,size,tint)
	letter.font = typeface
	letter.basis = face
	letter.double_sided = false
	letter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# Mirrored cuts use the same section indices and offsets on both cheeks.
func _across(profile: Loft, middle: int, mat: Material, keys: Array[Vector3], gap: float) -> void:
	var left: Array[Vector3] = []
	var right: Array[Vector3] = []
	for k in keys:
		left.push_front(Vector3(middle-k.x,k.y,k.z))
		right.append(Vector3(middle+k.x,k.y,k.z))
	profile.inlay(body,mat,left,gap,20)
	profile.inlay(body,mat,right,gap,20)

func _bumper() -> void:
	# Width station, leading and trailing edges, base, shoulder height.
	var rows := [[0,-.988,-.768,.078,.193],[.114,-.987,-.770,.078,.186],
		[.189,-.979,-.780,.077,.181],[.265,-.975,-.793,.073,.197],
		[.334,-.965,-.800,.071,.227],[.401,-.942,-.796,.074,.247],
		[.449,-.916,-.785,.082,.234],[.476,-.888,-.792,.099,.207],
		[.486,-.862,-.809,.123,.181],[.489,-.844,-.823,.142,.159]]
	var bumper := Loft.new()
	var middle := rows.size()-1
	for i in range(-middle,middle+1):
		var s: Array = rows[absi(i)]
		var top: float = s[4] - (.019 if club and absi(i)>3 else 0.0)
		var centre := Vector3(signf(i)*s[0], (s[3]+top)*.5, (s[1]+s[2])*.5)
		bumper.ring(centre,Vector3.UP*((top-s[3])*.5),Vector3.BACK*((s[2]-s[1])*.5),.53)
	bumper.solid(body,paint,52)
	# Scuff strip wrapping the lower moulding and the rear return.
	var lip := -1.87 if club else -2.09
	bumper.inlay(body,skirt,[Vector3(.08,-4.22,lip),Vector3(3,-4.30,lip),
		Vector3(9,-4.31,lip-.08),Vector3(15,-4.30,lip),Vector3(17.92,-4.22,lip)],.0023,32)
	_across(bumper,middle,dark,[Vector3(.84,-1.97,-1.93),Vector3(2.98,-1.94,-1.46),
		Vector3(4.67,-1.64,-.45),Vector3(5.35,-1.53,-.23),Vector3(7.65,-1.57,-.60),
		Vector3(8.46,-1.40,-.93)], .0024)
	_across(bumper,middle,foil,[Vector3(1.20,-1.74,-1.67),Vector3(2.95,-1.34,-1.03),
		Vector3(4.18,-.74,-.21),Vector3(5.48,-.17,.30),Vector3(7.4,-.53,-.42)], .00345)
	_across(bumper,middle,pin,[Vector3(2.91,-1.65,-1.61),Vector3(4.32,-1.39,-1.22),
		Vector3(5.5,-.98,-.82),Vector3(7.49,-1.09,-1.04)], .0037)
	# Inboard scoops with a raised surround visible from the driver's seat.
	_across(bumper,middle,shadow,[Vector3(2.19,.57,.64),Vector3(3.23,.26,1.96),
		Vector3(4.91,.14,2.57),Vector3(6.25,.26,2.44),Vector3(7.61,.57,1.59)],.00165)
	_across(bumper,middle,dark,[Vector3(2.77,.71,.78),Vector3(3.47,.46,1.71),
		Vector3(4.75,.28,2.34),Vector3(6.31,.41,2.19),Vector3(7.56,.82,1.58)],.00268)
	_across(bumper,middle,foil,[Vector3(3.17,.60,.67),Vector3(4.69,.37,.53),
		Vector3(6.65,.58,.65)],.00352)
	_across(bumper,middle,recess,[Vector3(3.95,1.47,1.54),Vector3(4.85,1.1,2.04),
		Vector3(6.04,1.21,1.93),Vector3(6.87,1.56,1.63)],.00364)
	if club:
		_across(bumper,middle,skirt,[Vector3(5.86,-2.37,-2.29),Vector3(7.25,-2.78,-1.38),
			Vector3(8.94,-2.89,1.38)],.0043)
	_lettering("A P E X",Vector3(0,.141,-.991),.048,INK,Basis(Vector3.UP,PI))
	for side: float in [-1,1]:
		var cap := Vector3(side*.488,.151,-.837)
		if club:
			Geo.tube(body,cap-Vector3.RIGHT*side*.014,cap+Vector3.RIGHT*side*.002,.026,skirt,20)
			Geo.tube(body,cap+Vector3.RIGHT*side*.002,cap+Vector3.RIGHT*side*.003,.008,bolt,6)
		var a := Vector3(side*.326,.131,-.779)
		Geo.tube(body,a,Vector3(side*.30,.094,-.696),.014,bolt)
		Geo.tube(body,a,Vector3(side*.323,.151,-.814),.020,skirt)
		Geo.tube(body,Vector3(side*.254,.12,-.760),Vector3(side*.355,.12,-.766),.012,bolt)

func _nose() -> void:
	# The centre of the number panel stays planar over the three middle
	# stations, before curving down over the steering-column bracket.
	var nose := Loft.new()
	for row in [[-.936,.176,.105,.028],[-.903,.208,.161,.036],[-.853,.258,.159,.042],
			[-.795,.295,.139,.050],[-.728,.332,.119,.051],[-.667,.366,.107,.051],
			[-.595,.406,.102,.052],[-.543,.429,.110,.057],[-.480,.445,.119,.057],
			[-.416,.445,.120,.055],[-.379,.421,.107,.049],[-.349,.384,.087,.036],
			[-.337,.362,.058,.023],[-.334,.350,.031,.009]]:
		var centre := Vector3(0,row[1]-row[3],row[0])
		nose.ring(centre,Vector3.RIGHT*row[2],Vector3.UP*row[3],.50)
	nose.solid(body,paint,64)
	nose.inlay(body,dark,[Vector3(.35,1.34,1.80),Vector3(2,.85,2.29),Vector3(5,.61,2.53),
		Vector3(7,.63,2.51),Vector3(8,.92,2.22),Vector3(10.5,1.50,1.64)],.00150,32)
	nose.inlay(body,foil,[Vector3(1.36,1.32,1.82),Vector3(2.4,1.08,2.06),
		Vector3(4,.90,2.24),Vector3(6.42,.81,2.33),Vector3(6.80,1.18,1.96)],.00269,32)
	for side: float in [-1,1]:
		var stripe: Array[Vector3] = []
		var lower: Array[Vector3] = []
		for k: Vector3 in [Vector3(1,.31,.50),Vector3(2,.57,.79), Vector3(4,.51,.61),
				Vector3(6,.18,.35),Vector3(7.5,.30,.51),Vector3(8.6,.66,.91),Vector3(10.7,.41,.48)]:
			stripe.append(Vector3(k.x,k.y,k.z) if side > 0 else Vector3(k.x,PI-k.z,PI-k.y))
			lower.append(Vector3(k.x,k.y-.94,k.y-.15) if side > 0 else Vector3(k.x,PI-k.y+.15,PI-k.y+.94))
		nose.inlay(body,pin,stripe,.00167)
		nose.inlay(body,shadow,lower,.00155)
		Geo.tube(body,Vector3(side*.079,.187,-.747),Vector3(side*.063,.307,-.525),.009,bolt)
		Geo.tube(body,Vector3(side*.151,.178,-.836),Vector3(side*.151,.187,-.739),.008,skirt)
	var normal := Vector3(0,1,-.554).normalized()
	_lettering(plate,Vector3(0,.3525,-.700),.132,INK,Basis(Vector3.LEFT,normal.cross(Vector3.LEFT),normal))
	# Air slot, top cowl and recessed quarter-turn fasteners.
	nose.inlay(body,recess,[Vector3(7.28,1.18,1.96),Vector3(7.48,1.03,2.11),
		Vector3(7.94,1.10,2.04),Vector3(8.15,1.36,1.78)],.00278,24)
	nose.inlay(body,dark,[Vector3(10.34,1.35,1.79),Vector3(10.85,.81,2.33),
		Vector3(12.6,.53,2.61)],.0023,24)
	for side: float in [-1,1]:
		var at := nose.point(9.5,.66 if side > 0 else PI-.66,.001)
		Geo.tube(body,at,at+Vector3.UP*.004,.0075,skirt,14)
		Geo.tube(body,at+Vector3.UP*.004,at+Vector3.UP*.006,.0046,bolt,6)

func _pod_stripe(pod: Loft, side: float, mat: Material, keys: Array[Vector3], offset: float) -> void:
	var angles: Array[Vector3] = []
	for k in keys:
		angles.append(k if side > 0 else Vector3(k.x,PI-k.z,PI-k.y))
	pod.inlay(body,mat,angles,offset,18)

func _pod(side: float) -> void:
	# Recessed leading edge, almost flat race-number face and a short
	# trailing return. Leave the front tyre clear at full steering lock.
	var pod := Loft.new()
	for s in [[-.383,.507,.527,.112,.143],[-.358,.448,.582,.087,.181],
			[-.304,.425,.631,.071,.220],[-.255,.417,.652,.069,.244],
			[-.190,.412,.666,.066,.249],[-.096,.414,.668,.066,.241],
			[.011,.420,.668,.066,.238],[.108,.417,.668,.066,.248],
			[.180,.423,.668,.068,.257],[.225,.431,.664,.072,.253],
			[.266,.452,.638,.088,.223],[.280,.493,.594,.112,.190],[.285,.528,.569,.135,.163]]:
		var p := Vector3(side*(s[1]+s[2])*.5,(s[3]+s[4])*.5,s[0])
		pod.ring(p,Vector3.RIGHT*((s[2]-s[1])*.5),Vector3.UP*((s[4]-s[3])*.5),.44)
	pod.solid(body,paint,56)
	_pod_stripe(pod,side,skirt,[Vector3(.35,-1.99,-.24),Vector3(2,-2.02,-.46),
		Vector3(7,-2.22,-.70),Vector3(10,-2.48,-.77),Vector3(11.7,-2.37,-.55)],.00185)
	_pod_stripe(pod,side,dark,[Vector3(1.15,-.86,-.75),Vector3(3.50,-.59,-.18),
		Vector3(4.32,-.56,.48),Vector3(6.52,-.46,.66),Vector3(8.12,-.36,.51),
		Vector3(10.34,.20,.57),Vector3(11.15,.50,.53)],.00245)
	_pod_stripe(pod,side,foil,[Vector3(2.60,-.57,-.54),Vector3(3.5,-.10,.04),
		Vector3(4.33,.48,.72),Vector3(5.41,.61,.89),Vector3(7.46,.58,.78),
		Vector3(8.43,.43,.52)],.00347)
	_pod_stripe(pod,side,pin,[Vector3(1.42,-.53,-.47),Vector3(2.76,-.28,-.10),
		Vector3(3.88,.46,.65),Vector3(4.64,.87,.95),Vector3(5.29,.92,.95)],.0025)
	_pod_stripe(pod,side,foil,[Vector3(7.0,-.38,.27),Vector3(7.36,-.58,.46),
		Vector3(8.90,-.54,.48),Vector3(9.40,-.28,.29)], .0043)
	_pod_stripe(pod,side,shadow,[Vector3(2.15,.42,.53),Vector3(3.23,.99,1.18),
		Vector3(4.39,1.22,1.45),Vector3(8.17,1.01,1.42),Vector3(9.87,.67,.79)],.00193)
	# Grille vanes are set into the top shoulder of the sidepod.
	for i in 4:
		var z := 3.0 + i*.29
		_pod_stripe(pod,side,recess,[Vector3(z,1.20,1.28),Vector3(z+.20,1.33,1.81),
			Vector3(z+.30,1.70,1.77)],.00315)
	var face := Basis(Vector3.UP,side*PI*.5)
	var y := .165
	_lettering("APEX",Vector3(side*.673,y,-.044),.070,Color("#f1eedb"),face)
	_lettering(plate,Vector3(side*.675,.166,.163),.080,INK,face)
	for z in [-.247,.213]:
		var pos := Vector3(side*.438,.169,z)
		Geo.tube(body,pos,Vector3(side*.378,.082,z),.013,bolt)
		var at := Vector3(side*.507,.239,z)
		Geo.tube(body,at-Vector3.UP*.015,at+Vector3.UP*.011,.008,skirt,16)
		Geo.tube(body,at+Vector3.UP*.011,at+Vector3.UP*.013,.0055,bolt,6)

func _rear() -> void:
	# Two swept beams and moulded ribs. The gear, brake and exhaust are
	# visible through the open centre of the rear impact protector.
	var spans := [[0,.716],[.155,.716],[.255,.714],[.405,.711],[.548,.702],
		[.626,.694],[.678,.681],[.703,.659],[.705,.635]]
	for top in [false,true]:
		var rail := Loft.new()
		for i in range(-8,9):
			var s: Array = spans[absi(i)]
			var lift := .016 * smoothstep(2,6,absi(i))
			var h := .231 + lift if top else .108 - .46 * lift
			var r := .027 if top else .022
			rail.ring(Vector3(s[0]*signf(i),h,s[1]),Vector3.UP*r,Vector3.BACK*.033,.49)
		rail.solid(body,skirt,32)
		if top:
			_across(rail,8,paint,[Vector3(.90,1.93,2.23),Vector3(2,1.09,2.20),
				Vector3(5,.91,1.73),Vector3(7,.91,1.14)],.00198)
			_across(rail,8,foil,[Vector3(2.80,1.92,2.03),Vector3(4,1.77,1.97),
				Vector3(6.4,1.25,1.33)],.00286)
		else:
			rail.inlay(body,border,[Vector3(.2,1.35,1.68),Vector3(15.8,1.35,1.68)],.0015,10)
	for side: float in [-1,1]:
		for k in [1,3,5,6]:
			var p: Array = spans[k]
			var x: float = p[0]
			var z: float = p[1]
			var rr := Loft.new()
			for t in [0.0,.19,.50,.86,1.0]:
				var centre := Vector3(side*(x+.044*(t-.5)),.108+.131*t,z-.004)
				rr.ring(centre,Vector3.RIGHT*(.021+absf(.5-t)*.037),Vector3.FORWARD*.022,.50)
			rr.solid(body,skirt,16)
		var mount := Vector3(side*.400,.157,.711)
		Geo.tube(body,mount,Vector3(side*.372,.092,.561),.019,border,12)
		Geo.tube(body,mount-Vector3.BACK*.04,mount+Vector3.BACK*.024,.024,skirt)
		Geo.tube(body,mount+Vector3.BACK*.023,mount+Vector3.BACK*.029,.011,bolt,6)
		Geo.tube(body,Vector3(side*.639,.173,.686),Vector3(side*.469,.125,.582),.016,border)
	var licence := Loft.new()
	for a in [[.697,.106,.062],[.727,.133,.079],[.752,.125,.074],[.762,.116,.065]]:
		licence.ring(Vector3(0,.185,a[0]),Vector3.RIGHT*a[1],Vector3.UP*a[2],.31)
	licence.solid(body,dark,36)
	licence.inlay(body,paint,[Vector3(1,0,TAU),Vector3(2.21,0,TAU)],.0016,40)
	var board := Loft.new()
	board.ring(Vector3(0,.185,.762),Vector3.RIGHT*.113,Vector3.UP*.062,.32)
	board.ring(Vector3(0,.185,.765),Vector3.RIGHT*.110,Vector3.UP*.059,.32)
	board.solid(body,foil,32)
	_lettering(plate,Vector3(0,.184,.767),.102,INK,Basis.IDENTITY)
	for x in [-.094,.094]:
		var a := Vector3(x,.186,.765)
		Geo.tube(body,a,a+Vector3.BACK*.003,.0053,bolt,8)
