shader_type sky;

uniform vec3 zenith : source_color = vec3(0.2, 0.44, 0.73);
uniform vec3 horizon : source_color = vec3(0.86, 0.91, 0.95);
uniform float coverage : hint_range(0.0, 1.0) = 0.3;
uniform float weather : hint_range(0.0, 1.0) = 0.0;
uniform float offset = 0.0;

float hash(vec2 p) {
	vec3 a = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash(cell), hash(cell+vec2(1,0)), f.x),
	           mix(hash(cell+vec2(0,1)), hash(cell+vec2(1,1)), f.x), f.y);
}

void sky() {
	vec3 dir = EYEDIR;
	float altitude = max(dir.y, 0.0);
	vec3 sky_color = mix(horizon, zenith, pow(altitude, 0.43));
	vec2 uv = dir.xz / (altitude + 0.115) * 1.4 + offset;
	mat2 warp = mat2(vec2(1.66,1.20),vec2(-1.20,1.66));
	float n = 0.53*noise(uv);
	uv = warp*uv;
	n += 0.27*noise(uv);
	uv = warp*uv;
	n += 0.14*noise(uv);
	n += 0.06*noise(warp*uv);
	float threshold = 0.79 - 0.48 * coverage;
	float clouds = smoothstep(threshold-0.075,threshold+0.085,n) * smoothstep(0.005,0.21,altitude);
	vec3 white = mix(vec3(1.0,0.982,0.934), vec3(0.65,0.71,0.76), weather);
	vec3 vapour = mix(white, horizon * (0.92-0.23*weather), smoothstep(threshold,threshold+0.31,n));
	sky_color = mix(sky_color, vapour, clouds * 0.90);
	if (LIGHT0_ENABLED) {
		float sun = max(dot(LIGHT0_DIRECTION, dir), 0.0);
		float glow = pow(sun, 22.0)*0.16 + pow(sun, 390.0)*0.38 + smoothstep(0.99974,0.99989,sun)*0.78;
		sky_color += vec3(1.0,0.85,0.62) * glow * (1.0 - weather) * (1.0 - clouds*0.8);
	}
	COLOR = mix(sky_color, horizon * vec3(0.47,0.48,0.43), smoothstep(0.0, 0.34, -dir.y));
}
