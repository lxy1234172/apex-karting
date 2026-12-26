extends RefCounted

const Geo = preload("res://scripts/geometry.gd")
const Loft = preload("res://scripts/kart/skin.gd")

var liner := Geo.material(Color("#11171b"),.66)
var gasket := Geo.material(Color("#273138"),.43)
var shell := Geo.material(Color("#deded4"),.31,.14)
var metal := Geo.material(Color("#98a0a2"),.32,.56)
var visor := ShaderMaterial.new()
var profile := Loft.new()
var cap := Node3D.new()

func build(parent: Node3D, paint: StandardMaterial3D, accent: StandardMaterial3D,
		plate: String, typeface: Font) -> Node3D:
	cap.name = "Helmet"
	parent.add_child(cap)
	visor.shader = preload("res://assets/kart_visor.gdshader")
	visor.set_shader_parameter("coating",Color("#489b9d") if plate == "07" else Color("#467ba6"))
	# Height, half width, forward reach and rear overhang. The chin bar
	# projects past the narrow base and rolls back below the visor seal.
	for s in [[.007,.066,.083,.061],[.014,.092,.126,.086],[.030,.115,.155,.104],
			[.046,.128,.166,.119],[.065,.134,.165,.130],[.089,.139,.154,.139],
			[.107,.141,.149,.144],[.131,.142,.146,.148],[.159,.141,.142,.150],
			[.183,.138,.134,.148],[.202,.133,.126,.143],[.214,.128,.119,.138],
			[.230,.122,.111,.132],[.248,.107,.096,.119],[.265,.086,.074,.101],
			[.278,.060,.045,.076],[.286,.033,.018,.053],[.289,.008,-.008,.029]]:
		var c := Vector3(0,s[0],(s[3]-s[2])*.5)
		profile.ring(c,Vector3.RIGHT*s[1],Vector3.FORWARD*((s[2]+s[3])*.5),.90)
	profile.solid(cap,shell,64)
	profile.inlay(cap,liner,[Vector3(0,0,TAU),Vector3(1.6,0,TAU)],.0015,64)
	profile.inlay(cap,accent,[Vector3(1.61,0,TAU),Vector3(2.27,0,TAU)],.00155,64)
	# Forehead stripe, rear livery and swept side bands.
	profile.inlay(cap,paint,[Vector3(11.15,1.22,1.92),Vector3(14,1.23,1.91),
		Vector3(16,.69,2.45),Vector3(17,0,PI)],.0017,26)
	profile.inlay(cap,paint,[Vector3(1.75,-1.73,-1.41),Vector3(4,-1.99,-1.15),
		Vector3(9,-1.86,-1.28),Vector3(14,-1.91,-1.23),Vector3(16,-2.45,-.69),
		Vector3(17,-PI,0)],.0019,30)
	_pair(gasket,[Vector3(2.13,-1.04,-.98),Vector3(3.76,-1.40,-.31),Vector3(6,-1.46,.34),
		Vector3(8,-.93,.28),Vector3(10,-.60,-.29),Vector3(11.84,-.38,-.34)],.00215)
	_pair(paint,[Vector3(4.91,-1.35,-1.27),Vector3(7,-1.46,-.53),Vector3(9,-1.37,-.72),
		Vector3(12,-1.04,-.43),Vector3(14.26,-.67,-.57)],.00315)
	_pair(accent,[Vector3(6.1,-1.22,-1.13),Vector3(8.17,-1.41,-1.08),
		Vector3(10.04,-1.26,-1.07),Vector3(12.43,-.87,-.79)],.0042)
	_pair(liner,[Vector3(8.23,-.38,-.31),Vector3(10.8,-.40,.26),
		Vector3(12.85,-.17,.16),Vector3(15,.18,.27)],.00272)
	_pair(liner,[Vector3(11.72,.49,.56),Vector3(12.6,.49,.74),
		Vector3(13.52,.52,.76),Vector3(14.04,.60,.70)],.0025)
	# Shell rim and inset air passages below the chin.
	profile.inlay(cap,paint,[Vector3(1.82,.72,2.42),Vector3(3.85,.47,2.67),
		Vector3(5.37,.20,2.94)],.0027,36)
	_pair(liner,[Vector3(2.76,.38,.41),Vector3(3.33,.21,.61),
		Vector3(4.57,.32,.71),Vector3(4.82,.45,.58)],.0039)
	for slot in 2:
		var y := 2.9 + slot*.73
		profile.inlay(cap,liner,[Vector3(y,1.30,1.84),Vector3(y+.28,1.24,1.90),
			Vector3(y+.43,1.29,1.85)],.0044,24)
	# The smoked polycarbonate sits proud of the rubber gasket.
	profile.inlay(cap,liner,[Vector3(4.82,.58,2.56),Vector3(5.52,.18,2.96),
		Vector3(6.6,-.025,PI+.025),Vector3(8.55,-.027,PI+.027),
		Vector3(10,.33,2.81),Vector3(11,.67,2.47)],.00435,52)
	profile.inlay(cap,visor,[Vector3(5.3,.60,2.54),Vector3(5.9,.24,2.90),
		Vector3(6.87,.046,PI-.046),Vector3(8.40,.05,PI-.05),
		Vector3(9.81,.36,2.78),Vector3(10.37,.66,2.48)],.0061,52)
	profile.inlay(cap,gasket,[Vector3(10.16,.44,2.70),Vector3(10.82,.53,2.61),
		Vector3(11.37,.77,2.37)],.00685,44)
	for side: float in [-1,1]:
		var axis := Vector3.RIGHT*side
		var hinge := Vector3(.14*side,.149,-.016)
		Geo.tube(cap,hinge,hinge+axis*.009,.017,liner,24)
		Geo.tube(cap,hinge+axis*.009,hinge+axis*.012,.011,metal,20)
		Geo.tube(cap,hinge+axis*.012,hinge+axis*.013,.005,liner,6)
		var post := Vector3(.125*side,.128,-.087)
		Geo.tube(cap,post-axis*.003,post+axis*.003,.0055,metal,10)
		Geo.tube(cap,post+axis*.003,post+axis*.004,.0032,gasket,10)
	# Narrow extraction ledge above the number on the rear of the shell.
	var lip := Loft.new()
	for x in [-.113,-.094,-.058,0.0,.058,.094,.113]:
		var r := sqrt(1.0-pow(x/.14,2))
		lip.ring(Vector3(x,.185+.015*r,.139*r+.004),Vector3.UP*(.003+.005*r),Vector3.BACK*(.010+.011*r),.60)
	lip.solid(cap,gasket,16)
	lip.inlay(cap,paint,[Vector3(.25,1.0,1.6),Vector3(3,.62,2.12),Vector3(5.75,1.0,1.6)],.001,12)
	profile.inlay(cap,liner,[Vector3(5.17,-1.85,-1.29),Vector3(5.7,-1.97,-1.17),
		Vector3(8.36,-1.92,-1.22),Vector3(8.91,-1.83,-1.31)],.0045,24)
	var number := Geo.label(cap,plate,Vector3(0,.135,.156),.057,Color("#ece9d7"))
	number.font = typeface
	number.double_sided = false
	var brow := Geo.label(cap,"APEX",Vector3(0,.208,-.132),.014,Color("#e0e3dc"))
	brow.font = typeface
	brow.double_sided = false
	brow.rotation.y = PI
	return cap

func _pair(mat: Material, angles: Array[Vector3], gap: float) -> void:
	var other: Array[Vector3] = []
	for row in angles:
		other.append(Vector3(row.x,PI-row.z,PI-row.y))
	profile.inlay(cap,mat,angles,gap,22)
	profile.inlay(cap,mat,other,gap,22)
