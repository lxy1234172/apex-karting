shader_type spatial;

// Tyre space is fixed to the spinning rim, with the axle along X.
// Suppress subpixel wear marks before they can alias at racing speeds.
varying vec3 local_point;
varying float sidewall;

void vertex() {
	local_point = VERTEX;
	sidewall = abs(NORMAL.x);
}

float wave(float phase) {
	return sin(phase) * (1.0 - smoothstep(0.75, 2.75, fwidth(phase)));
}

void fragment() {
	float radius = length(local_point.yz);
	float angle = atan(local_point.z, local_point.y);
	float grain = wave(local_point.x * 1130.0 + 0.42 * sin(12.0 * angle));
	float striation = wave(local_point.x * 211.0 + 0.27 * sin(7.0 * angle));
	float mould = wave(radius * 1520.0);
	float rim = smoothstep(0.070, 0.086, radius);
	float wall = smoothstep(0.36, 0.86, sidewall);
	vec3 face = vec3(0.122, 0.128, 0.129) + grain * 0.009 + striation * 0.007;
	vec3 edge = vec3(0.088, 0.095, 0.098) + mould * 0.007;
	ALBEDO = mix(face, edge, wall) * (0.71 + 0.29 * rim);
	ROUGHNESS = mix(0.89, 0.68, wall) + grain * 0.029;
	SPECULAR = 0.26;
}
