extends RefCounted

# Gearing and rear brake leverage are percentages of the original hardware.
# Caster is the inclination of the steering axis from vertical, in degrees.
const LIMITS := {
	"gearing": Vector2i(92, 108),
	"brake": Vector2i(50, 110),
	"caster": Vector2i(8, 16),
}
const STEPS := {"gearing": 1, "brake": 5, "caster": 1}
const PRESETS := {
	"标准": {"gearing": 100, "brake": 100, "caster": 12},
	"短道": {"gearing": 106, "brake": 80, "caster": 15},
	"高速": {"gearing": 95, "brake": 95, "caster": 10},
	"雨地": {"gearing": 97, "brake": 50, "caster": 14},
}

var gearing: int
var brake: int
var caster: int
var brake_assist := true

func _init(saved: Variant = null) -> void:
	var data: Dictionary = saved if saved is Dictionary else {}
	if data.get("brake_assist") is bool:
		brake_assist = data.brake_assist
	for field: String in LIMITS:
		var value: Variant = data.get(field)
		var limits: Vector2i = LIMITS[field]
		if value is int:
			set(field, snappedi(clampi(value, limits.x, limits.y), STEPS[field]))
		else:
			set(field, PRESETS["标准"][field])

func _mechanical_settings() -> Dictionary:
	return {"gearing": gearing, "brake": brake, "caster": caster}

func values() -> Dictionary:
	var data := _mechanical_settings()
	data["brake_assist"] = brake_assist
	return data

func label() -> String:
	var match_name: Variant = PRESETS.find_key(_mechanical_settings())
	return match_name if match_name != null else "自定义"
