shader_type spatial;

uniform vec4 tint : source_color;
uniform float opacity = 0.0;

void fragment() {
	// Use the same screen-space mask for every part of the kart.
	vec2 pixel = floor(FRAGCOORD.xy);
	float threshold = fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715))));
	if (threshold >= opacity) {
		discard;
	}
	ALBEDO = tint.rgb * 0.60;
	EMISSION = tint.rgb * 0.15;
	ROUGHNESS = 0.82;
}
