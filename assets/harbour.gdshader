shader_type spatial;
render_mode cull_disabled;

uniform float elapsed = 0.0;
uniform float overcast = 0.0;
uniform vec2 breeze = vec2(0.0);
varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_position.xz + elapsed * (vec2(0.19,0.10) + breeze * 0.026);
	float ripple = sin(p.x*1.33 + 0.61*sin(p.y*2.6 + elapsed));
	ripple += 0.7*sin(p.y*2.45 + 0.53*sin(1.9*p.x - elapsed*1.5));
	ripple += 0.36*cos(5.7*p.y+2.3*p.x + elapsed*0.76);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW),0.0,1.0), 4.0);
	vec3 water = mix(vec3(0.027,0.235,0.28), vec3(0.20,0.58,0.64), fresnel);
	float fleck = smoothstep(1.18,2.06,ripple);
	vec3 foam = vec3(0.48,0.70,0.70) * fleck * (1.0 - overcast * 0.68);
	ALBEDO = water * (0.96 + ripple * 0.075) * (1.0 - overcast * 0.20);
	EMISSION = water * 0.16 + foam * 0.62;
	ROUGHNESS = 0.28 + 0.045*ripple;
	SPECULAR = 0.48;
}
