shader_type spatial;

// All solid parts of an assembly share a draw. Their paint and metal
// properties travel with each vertex, including on the layered livery.
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = UV.x;
	METALLIC = UV.y;
}
