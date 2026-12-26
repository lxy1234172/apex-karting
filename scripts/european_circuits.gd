extends RefCounted

# Hand-built, clockwise centre lines in a local metre grid. Each bend ends
# with an explicit tangent to keep the adjacent straight or reverse bend smooth.
# The published lap length is applied to the entire closed path, including
# the start straight. These are driving approximations, not survey data.
var _path := PackedVector2Array()
var _at: Vector2
var _direction: Vector2

func _start(x: float, y: float, degrees: float) -> void:
	_path.clear()
	_at = Vector2(x, y)
	_direction = Vector2.from_angle(deg_to_rad(degrees))

func _straight(x: float, y: float) -> void:
	var end := Vector2(x, y)
	var count := ceili(_at.distance_to(end))
	for i in count:
		_path.append(_at.lerp(end, float(i) / count))
	_direction = _at.direction_to(end)
	_at = end

func _bend(x: float, y: float, degrees: float, entry: float, exit: float) -> void:
	var end := Vector2(x, y)
	var direction := Vector2.from_angle(deg_to_rad(degrees))
	var a := _at + _direction * entry
	var b := end - direction * exit
	var count := ceili((entry + a.distance_to(b) + exit) / 0.95)
	for i in count:
		_path.append(_at.bezier_interpolate(a, b, end, float(i) / count))
	_at = end
	_direction = direction

func _finish(metres: float) -> PackedVector2Array:
	_straight(_path[0].x, _path[0].y)
	var distance := 0.0
	for i in _path.size():
		distance += _path[i].distance_to(_path[(i + 1) % _path.size()])
	var scale := metres / distance
	for i in _path.size():
		_path[i] *= scale
	return _path

# South Garda Karting, post-extension layout. The small central hairpin
# and the adjacent return lanes are opened slightly for the kart barriers.
func lonato() -> PackedVector2Array:
	_start(29, 56, 180)
	_straight(-26, 56)
	_bend(-51, 31, -90, 14, 14)
	_straight(-51, -10)
	_bend(-64, -23, 180, 7.2, 7.2)
	_bend(-72, -20.5, 146, 3, 3)
	_straight(-99, -2.3)
	_bend(-106, 11, 90, 5, 5)
	_straight(-106, 20)
	_bend(-95, 31, 0, 6.1, 6.1)
	_bend(-84, 20, -90, 6.1, 6.1)
	_straight(-84, 11)
	_bend(-76, 3, 0, 4.42, 4.42)
	_bend(-68, 11, 90, 4.42, 4.42)
	_straight(-68, 35)
	_bend(-82, 49, 180, 7.75, 7.75)
	_straight(-97, 49)
	_bend(-123, 23, -90, 14.35, 14.35)
	_straight(-123, 8)
	_bend(-109, -16, -34, 10, 10)
	_straight(-66.5, -44.7)
	_bend(-35, -23, 90, 14.5, 17)
	_straight(-35, 26)
	_bend(-23, 38, 0, 6.6, 6.6)
	_bend(-7, 17, -122, 13, 10.5)
	_straight(-17, 1)
	_bend(-7, -17, 0, 8.6, 9.5)
	_straight(5, -17)
	_bend(28, -29, -53, 10, 9)
	_bend(42, -39, -30, 5, 6)
	_bend(55, -50, -40, 6, 6)
	_bend(73, -57, 0, 6, 7)
	_straight(104.5, -57)
	_bend(119, -42.5, 90, 8, 8)
	_bend(104.5, -28, 180, 8, 8)
	_straight(63, -28)
	_bend(40, -15, 126, 10, 9)
	_straight(14.5, 20.1)
	_bend(21, 33, 0, 6.8, 6.8)
	_straight(31, 33)
	_bend(39, 28, -61, 3.5, 3.4)
	_straight(53.5, 1.9)
	_bend(74, -10, 0, 7.5, 8.5)
	_straight(108, -10)
	_bend(126, 8, 90, 10, 10)
	_bend(120, 28, 130, 8, 7)
	_straight(105, 46)
	_bend(84, 56, 180, 7, 9)
	return _finish(1200.0)

# Karting Genk, international Pro course. The fast right-left off the
# long pit straight leads to the outer loop and the two infield switchbacks.
func genk() -> PackedVector2Array:
	_start(0, -94, 0)
	_straight(74, -94)
	_bend(113, -72, 63, 17, 16)
	_bend(121, -49, 74, 8, 9)
	_bend(139, -26, 29, 11, 10)
	_straight(169, -9.4)
	_bend(183, 15, 90, 9, 10)
	_bend(178, 35, 117, 8, 8)
	_straight(153, 84)
	_bend(126, 102, 180, 11, 12)
	_bend(91, 89, -142, 14, 11)
	_bend(86, 56, -58, 12, 13)
	_straight(115, 9.6)
	_bend(109, -8, -160, 7.1, 7.3)
	_straight(78, -19.3)
	_bend(61, -2, 66, 10.8, 10.8)
	_straight(74, 27.2)
	_bend(63, 44, 180, 7.9, 8)
	_straight(-65, 44)
	_bend(-95, 26, -115, 13, 12)
	_bend(-79, 1, 0, 12.5, 12)
	_straight(-43, 1)
	_bend(-19, 12, 44, 10, 9)
	_bend(10, 9, -56, 9, 10)
	_bend(5, -24, -135, 11, 11)
	_straight(-25, -54)
	_bend(-56, -51, 127, 10.5, 12)
	_straight(-76, -28.5)
	_bend(-101, -16, 180, 8, 12)
	_straight(-140, -16)
	_bend(-170, -46, -90, 16.6, 16.6)
	_straight(-170, -71)
	_bend(-147, -94, 0, 12.7, 12.7)
	return _finish(1360.0)
