shader_type spatial;

uniform vec3 grass_low : source_color;
uniform vec3 grass_high : source_color;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
varying vec3 world_position;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(125.1, 317.7))) * 23758.5453);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_position.xz;
	float broad = sin(p.x * 0.066 + sin(p.y * 0.11)) * cos(p.y * 0.082 - sin(p.x * 0.09));
	float field = sin(p.x * 0.31 + p.y * 0.21) * sin(p.y * 0.37 - p.x * 0.14);
	float grain = hash(floor(p * 12.0)) - 0.5;
	float detail = 1.0 - smoothstep(0.5, 1.6, length(fwidth(p*12.0)));
	float mown = smoothstep(-0.4, 0.4, sin(dot(p, vec2(0.54, 0.77)))) - 0.5;
	vec3 blades = mix(grass_low, grass_high, clamp(0.47 + broad * 0.34 + field * 0.12 + mown * 0.085, 0.0, 1.0));
	ALBEDO = blades * (0.95 + grain * 0.22 * detail) * (1.0 - wetness * 0.23);
	ROUGHNESS = 0.99 - 0.19 * wetness;
	SPECULAR = 0.14;
}
