extends RefCounted

# Parts common to both solid-axle karts, followed by the external hardware
# unique to the air-cooled four-stroke and the water-cooled two-stroke.
const Geo = preload("res://scripts/geometry.gd")
const Loft = preload("res://scripts/kart/skin.gd")
const Physics = preload("res://scripts/kart_physics.gd")
const AXLE := Vector3(0,Physics.RADIUS,Physics.REAR)
var body: Node3D
var casting := Geo.material(Color("#636865"),.47,.40)
var fastener := Geo.material(Color("#aaa994"),.31,.68)
var steel := Geo.material(Color("#858a8b"),.36,.58)
var hose := Geo.material(Color("#1a2022"),.76)
var brass := Geo.material(Color("#a87741"),.34,.54)
var graphite := Geo.material(Color("#30373b"),.53,.28)
var heat := Geo.material(Color("#72533f"),.44,.59)
var porcelain := Geo.material(Color("#cecec1"),.47)

func build(parent: Node3D, club: bool, frame: Material, colour: Material) -> void:
	body = parent
	_mounts(frame)
	_chain_cover(colour)
	_crankcase(club)
	if club:
		_air_cooled(colour)
	else:
		_two_stroke()

func _nut(p: Vector3, axis: Vector3, radius: float) -> void:
	Geo.tube(body,p-axis*radius*.35,p+axis*radius*.20,radius*1.22,graphite,12)
	Geo.tube(body,p+axis*radius*.20,p+axis*radius*.74,radius,fastener,6)
	Geo.tube(body,p+axis*radius*.74,p+axis*radius*.84,radius*.46,hose,6)

func _mounts(frame: Material) -> void:
	# The seat stays, axle carriers, chain guard and engine base all land
	# on the two rails. Leave the axle itself and the sprocket free to spin.
	for side: float in [-1,1]:
		Geo.tube(body,Vector3(side*.249,.092,.030),Vector3(side*.273,.092,.583),.014,frame)
		Geo.tube(body,Vector3(side*.165,.108,.275),Vector3(side*.255,.092,.324),.010,frame)
		var axis := Vector3.RIGHT*side
		var c := AXLE + axis*.368
		Geo.box(body,Vector3(.038,.055,.168),casting,c-Vector3.UP*.037)
		Geo.tube(body,c-axis*.021,c+axis*.021,.048,graphite,24)
		Geo.tube(body,c-axis*.029,c+axis*.029,.040,steel,24)
		Geo.tube(body,c-axis*.032,c+axis*.032,.032,hose,22)
		Geo.tube(body,c-axis*.043,c+axis*.043,.028,brass,18)
		for sign_z in [-1,1]:
			_nut(c+Vector3(0,-.009,sign_z*.064),Vector3.UP,.008)
		Geo.tube(body,c-Vector3.UP*.047,Vector3(.420*side,.090,.316),.013,frame)
		Geo.tube(body,c-Vector3.UP*.047,Vector3(.377*side,.090,.606),.013,frame)
	Geo.box(body,Vector3(.230,.021,.219),graphite,Vector3(.346,.107,.229))
	Geo.box(body,Vector3(.220,.019,.207),casting,Vector3(.346,.127,.229))
	for x in [.248,.444]:
		for z in [.147,.309]:
			_nut(Vector3(x,.137,z),Vector3.UP,.0078)

func _chain_cover(colour: Material) -> void:
	var cover := Loft.new()
	for s in [[.161,.209,.006],[.186,.238,.017],[.235,.244,.020],[.403,.242,.021],
			[.465,.236,.021],[.507,.222,.019],[.538,.194,.014],[.549,.171,.008]]:
		cover.ring(Vector3(.482,s[1],s[0]),Vector3.RIGHT*s[2],Vector3.UP*.009,.54)
	cover.solid(body,graphite,14)
	cover.inlay(body,colour,[Vector3(1.1,1.05,1.68),Vector3(4.8,1.31,1.83)],.0010,8)
	for z in [.225,.423]:
		var a := Vector3(.471,.240,z)
		Geo.tube(body,a,Vector3(.442,.159,z),.006,steel)
		_nut(a+Vector3.UP*.012,Vector3.UP,.0055)

func _crankcase(club: bool) -> void:
	var centre := Vector3(.354,.207,.343) if club else Vector3(.347,.165,.365)
	var size := .044 if club else .032
	Geo.tube(body,centre-Vector3.BACK*.017,centre+Vector3.BACK*.010,size,casting,22)
	Geo.tube(body,centre+Vector3.BACK*.010,centre+Vector3.BACK*.014,size*.75,graphite,20)
	Geo.tube(body,centre+Vector3.BACK*.014,centre+Vector3.BACK*.016,size*.52,steel,16)
	_nut(centre+Vector3.BACK*.017,Vector3.BACK,.011)
	for i in 4:
		var a := i*PI*.5+PI/4
		_nut(centre+Vector3(cos(a)*size*.84,sin(a)*size*.84,.011),Vector3.BACK,.005)
	var drain := centre+Vector3(-.057,-.007,-.015)
	Geo.tube(body,drain,drain+Vector3.BACK*.022,.013,casting,14)
	Geo.tube(body,drain+Vector3.BACK*.021,drain+Vector3.BACK*.028,.012,brass,6)

func _air_cooled(colour: Material) -> void:
	var rocker := Loft.new()
	for v in [[.327,.060,.057],[.337,.069,.060],[.354,.067,.059],[.370,.056,.048],[.375,.041,.033]]:
		rocker.ring(Vector3(.346,v[0],.268),Vector3.RIGHT*v[1],Vector3.FORWARD*v[2],.55)
	rocker.solid(body,casting,24)
	rocker.inlay(body,steel,[Vector3(1.3,0,TAU),Vector3(2.04,0,TAU)],.0013,28)
	for x in [.305,.387]:
		for z in [.240,.298]:
			_nut(Vector3(x,.371,z),Vector3.UP,.006)
	for x in [.328,.340,.352,.364]:
		Geo.box(body,Vector3(.005,.006,.055),steel,Vector3(x,.376,.268))
	var plug := Vector3(.289,.346,.265)
	var lead := Vector3(.251,.374,.262)
	Geo.tube(body,plug,lead,.008,porcelain)
	Geo.tube(body,plug.lerp(lead,.67),lead,.010,hose)
	Loft.cord(body,[lead,Vector3(.241,.370,.228),Vector3(.239,.345,.177),Vector3(.255,.286,.170)],.005,hose)
	# Ventilated muffler shield, stainless end caps, clamps and exhaust tip.
	var muffler := Vector3(.343,.315,.386)
	var axis := Vector3.RIGHT
	Geo.tube(body,Vector3(.346,.289,.316),muffler,.021,heat,16)
	Geo.tube(body,muffler-axis*.073,muffler+axis*.073,.046,graphite,24)
	for side: float in [-1,1]:
		var end := muffler+axis*side*.074
		Geo.tube(body,end-axis*.003,end+axis*.003,.041,steel,20)
		Geo.tube(body,end-axis*side*.019,end-axis*side*.010,.050,fastener,22)
	for i in 7:
		var a := -.25+i*.355
		var rail := muffler+Vector3(0,.048*cos(a),.048*sin(a))
		Geo.box(body,Vector3(.105,.004,.011),casting,rail).rotation.x = a
	var tail := muffler + Vector3(.039,-.011,.045)
	Geo.tube(body,tail-Vector3.BACK*.021,tail+Vector3.BACK*.033,.0128,steel,18)
	Geo.tube(body,tail+Vector3.BACK*.033,tail+Vector3.BACK*.034,.0098,hose,16)
	var filter := Loft.new()
	for v in [[.237,.042,.033],[.256,.057,.048],[.312,.057,.048],[.326,.051,.042],[.332,.033,.031]]:
		filter.ring(Vector3(.345,v[0],.148),Vector3.RIGHT*v[1],Vector3.FORWARD*v[2],.52)
	filter.solid(body,hose,20)
	filter.inlay(body,colour,[Vector3(1.83,0,TAU),Vector3(2.29,0,TAU)],.0018,24)
	_nut(Vector3(.345,.332,.148),Vector3.UP,.008)
	Geo.tube(body,Vector3(.344,.256,.175),Vector3(.346,.277,.241),.023,steel,16)

func _two_stroke() -> void:
	# Water lines run behind the seat to the left radiator. The upper line
	# is clipped to the stays to keep it above the rotating brake disc.
	var feed := PackedVector3Array([Vector3(-.295,.380,.174),Vector3(-.248,.374,.216),
		Vector3(-.240,.336,.284),Vector3(-.185,.323,.335),Vector3(-.106,.317,.352),
		Vector3(.127,.305,.355),Vector3(.205,.313,.33),Vector3(.251,.337,.294),Vector3(.289,.336,.274)])
	Loft.cord(body,feed,.0108,hose,12)
	for i in [1,3,6,7]:
		var a := feed[i].lerp(feed[i+1],.23)
		var b := feed[i].lerp(feed[i+1],.43)
		Geo.tube(body,a,b,.0122,steel,14)
	var return_line := PackedVector3Array([Vector3(-.286,.147,.195),Vector3(-.252,.159,.243),
		Vector3(-.239,.189,.284),Vector3(-.186,.191,.312),Vector3(.153,.194,.322),
		Vector3(.231,.213,.297),Vector3(.302,.239,.268)])
	Loft.cord(body,return_line,.009,hose,10)
	var plug := Vector3(.342,.364,.261)
	Geo.tube(body,plug,Vector3(.339,.388,.255),.0115,hose,14)
	Geo.tube(body,Vector3(.345,.346,.265),Vector3(.344,.356,.263),.013,brass,6)
	# Curved header flange and welds along the expansion chamber cones.
	Geo.tube(body,Vector3(.366,.278,.329),Vector3(.372,.274,.346),.033,heat,24)
	for x in [.318,.371]:
		_nut(Vector3(x,.325,.334),Vector3.BACK,.0065)
	for v in [[.327,.578,.051],[.220,.591,.056],[.075,.594,.054],[-.031,.597,.050],
			[-.118,.601,.034],[-.228,.602,.031],[-.299,.604,.030]]:
		var p := Vector3(v[0],.177,v[1])
		Geo.tube(body,p-Vector3.RIGHT*.0025,p+Vector3.RIGHT*.0025,v[2],heat,24)
	for x in [-.247,.157]:
		var y := .146 if x < 0 else .121
		var p := Vector3(x,y,.597)
		Geo.tube(body,p-Vector3.UP*.042,p+Vector3.UP*.008,.018,graphite,10)
		Geo.tube(body,p-Vector3.UP*.041,Vector3(x,.093,.510),.010,steel,10)
	# Twin intake trumpets and the seam around the moulded silencer box.
	for x in [.287,.356]:
		var a := Vector3(x,.225,-.106)
		Geo.tube(body,a,a+Vector3.UP*.056,.020,hose,16)
		Geo.tube(body,a+Vector3.UP*.053,a+Vector3.UP*.062,.023,graphite,18)
		Geo.tube(body,a+Vector3.UP*.062,a+Vector3.UP*.063,.017,hose,16)
