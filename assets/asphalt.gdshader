shader_type spatial;

uniform float wetness : hint_range(0.0, 1.0) = 0.0;
varying vec3 world_position;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float grain(vec2 p) {
	vec2 cell = floor(p);
	vec2 t = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	float a = mix(hash(cell), hash(cell + vec2(1, 0)), t.x);
	float b = mix(hash(cell + vec2(0, 1)), hash(cell + vec2(1, 1)), t.x);
	return (mix(a, b, t.y) - 0.5) * (1.0 - smoothstep(0.35, 1.25, length(fwidth(p))));
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_position.xz;
	float aggregate = grain(p * 89.0) * 0.044 + grain(mat2(vec2(9, -7), vec2(7, 9)) * p) * 0.025;
	float variation = sin(p.x * 0.41 + sin(p.y * 0.62)) * sin(p.y * 0.37);
	float groove = exp(-pow((abs(UV.x - 0.5) - 0.20) * 9.5, 2.0));
	float puddle = smoothstep(0.56, 0.95, sin(p.x * 0.36 + p.y * 0.17) * sin(p.y * 0.39 + sin(p.x * 0.2)));
	float damp = wetness * mix(0.68, 1.0, puddle);
	vec3 asphalt = vec3(0.121, 0.126, 0.125) + aggregate + variation * 0.012;
	ALBEDO = (asphalt - groove * 0.024) * (1.0 - damp * 0.49);
	ROUGHNESS = mix(0.91, 0.25, damp);
	SPECULAR = mix(0.27, 0.61, damp);
}
