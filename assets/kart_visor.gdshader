shader_type spatial;
render_mode specular_schlick_ggx;

// A smoked, coated shell. The horizon band follows the reflected view
// direction as the driver looks into the corner.
uniform vec3 coating : source_color = vec3(0.24,0.45,0.58);

void fragment() {
	vec3 bounce = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
	float edge = pow(1.0 - clamp(dot(NORMAL,VIEW),0.0,1.0),2.4);
	float skyline = smoothstep(-0.06,0.14,bounce.y);
	float upper = (bounce.y - 0.38) * 3.8;
	float edge_band = (bounce.y - 0.085) * 32.0;
	float sky_lobe = exp(-upper * upper);
	float line = exp(-edge_band * edge_band);
	vec3 ink = vec3(0.043,0.066,0.093);
	vec3 film = mix(ink,coating,0.17 + 0.38*skyline + edge*0.25);
	ALBEDO = film * 0.63;
	EMISSION = film * 0.19 + coating * sky_lobe * 0.36 + vec3(0.57,0.72,0.87) * (line*.14 + edge*.11);
	ROUGHNESS = 0.19;
	METALLIC = 0.28;
	SPECULAR = 0.63;
}
