extends RefCounted

# A Web export has no access to the host's installed fonts. Include only the
# glyphs used by this game. Keep the original system faces on desktop.
static func face(families: PackedStringArray, weight := 500, narrow := false, italic := false) -> Font:
	if OS.has_feature("web"):
		var face_web := FontVariation.new()
		face_web.base_font = preload("res://assets/fonts/KartUI.ttf")
		face_web.variation_opentype = {0x77676874: float(weight)} # wght
		if narrow and not italic:
			face_web.variation_transform = Transform2D(Vector2(.83, 0), Vector2.DOWN, Vector2.ZERO)
		return face_web
	var native := SystemFont.new()
	native.font_names = families
	native.font_weight = weight
	native.font_italic = italic
	return native
