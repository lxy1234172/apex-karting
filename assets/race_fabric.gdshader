shader_type spatial;

uniform vec4 dye : source_color;
uniform bool use_vertex_colour = false;
varying vec2 weave;

void vertex() {
	// Use physical thread spacing even on sleeves stretched between elbow and wrist.
	vec3 metres = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	weave = vec2(dot(metres, vec3(0.83, 0.19, 0.55)), dot(metres, vec3(-0.24, 0.96, 0.17))) * 615.0;
}

void fragment() {
	float visible = 1.0 - smoothstep(0.20, 0.52, length(fwidth(weave)));
	vec2 yarn = cos(weave * 6.2831853) * visible;
	float ridge = (yarn.x + yarn.y) * 0.5;
	float nap = pow(1.0 - clamp(dot(normalize(NORMAL),VIEW),0.0,1.0),3.0);
	ALBEDO = (use_vertex_colour ? COLOR.rgb : dye.rgb) * (0.965 + 0.055 * ridge) + vec3(0.036,0.041,0.048) * nap;
	ROUGHNESS = 0.91 - 0.07 * ridge;
	SPECULAR = 0.22;
}
