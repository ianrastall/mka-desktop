shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;
// A world as a dark ball drawn in lines: a grid of latitude and longitude, and what it is known by.
// It is lit from the Sun's side.

uniform int kind = 0;        // See KINDS in space_time.gd.
uniform vec3 color : source_color = vec3(1.0);
uniform vec3 second : source_color = vec3(1.0);
uniform vec3 to_sun = vec3(0.0, 0.0, 1.0);
uniform float turned = 0.0;  // How far it has turned, in radians.
uniform float voice = 0.0;
uniform float level = 1.0;
uniform float clear = 210.0;   // How far it can be seen.
uniform sampler2D coast : filter_linear_mipmap, repeat_enable, hint_default_black;

varying vec3 n;
varying vec3 out_there;
varying float haze;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float hash3(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }

// A line where x is 0, x being an angle.
float line(float x, float wide) {
	float px = clamp(fwidth(x), 1e-5, 0.3), w = max(wide, px * 1.2);
	return smoothstep(w * 0.5 + px * 0.7, w * 0.5 - px * 0.2, abs(x)) * min(1.0, wide / w + 0.3);
}
float grid(float x, float every, float wide) {
	float u = x / every, px = clamp(fwidth(u), 1e-5, 0.4), w = max(wide / every, px * 1.2);
	return smoothstep(w * 0.5 + px * 0.7, w * 0.5 - px * 0.2, abs(fract(u - 0.5) - 0.5)) * min(1.0, wide / every / w + 0.3);
}
float ring(vec2 p, vec2 middle, vec2 size, float wide) {
	vec2 d = p - middle; d.x = mod(d.x + PI, TAU) - PI;
	d.x *= cos(middle.y);
	return line((length(d / size) - 1.0) * min(size.x, size.y), wide);
}
float inside(vec2 p, vec2 middle, vec2 size) {
	vec2 d = p - middle; d.x = mod(d.x + PI, TAU) - PI;
	d.x *= cos(middle.y);
	return smoothstep(1.05, 0.9, length(d / size));
}
// Rings of craters scattered over a ball.
float craters(vec3 p, float n_) {
	vec3 q = p * n_, c = floor(q); float on = 0.0;
	for (int i = 0; i < 8; i++) {
		vec3 k = c + vec3(float(i & 1), float((i >> 1) & 1), float(i >> 2)) + step(fract(q), vec3(0.5)) * -1.0;
		if (hash3(k) < 0.55) continue;
		vec3 o = normalize(k + 0.5 + 0.35 * (vec3(hash3(k + 3.1), hash3(k + 5.7), hash3(k + 9.2)) - 0.5));
		float r = (0.12 + 0.26 * hash3(k + 1.3)) / n_ * 1.6;
		on = max(on, line(distance(p, o) - r, 0.018));
	}
	return on;
}
void vertex() {
	n = normalize(VERTEX);
	out_there = normalize((MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz);
	haze = exp(-pow(distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD) / clear, 2.0));
}
void fragment() {
	vec3 p = normalize(n);
	float lat = asin(clamp(p.y, -1.0, 1.0)), lon = atan(p.x, p.z) - turned;
	vec2 at = vec2(lon, lat);
	vec3 spun = vec3(sin(lon) * cos(lat), p.y, cos(lon) * cos(lat));
	float deg = PI / 180.0;
	// atan jumps once round the ball, and a line there would be a seam.
	float seam = step(fwidth(lon), 1.0);
	float mesh = max(grid(lon, 15.0 * deg, 0.012 / max(0.2, cos(lat))) * step(abs(lat), 82.0 * deg) * seam, grid(lat, 15.0 * deg, 0.012));
	vec3 light = color * mesh * 0.55 + color * 0.035;
	if (kind == 1) {               // Jupiter: the dark belts at their true latitudes, and the Great Red Spot.
		float w = lat + 0.012 * sin(lon * 9.0) + 0.007 * sin(lon * 23.0 + lat * 40.0);
		float belt = smoothstep(0.0, 0.02, w - 7.0 * deg) * smoothstep(0.0, 0.02, 18.0 * deg - w)
				+ smoothstep(0.0, 0.02, w + 20.0 * deg) * smoothstep(0.0, 0.02, -7.0 * deg - w)
				+ 0.6 * smoothstep(0.0, 0.02, w - 24.0 * deg) * smoothstep(0.0, 0.02, 31.0 * deg - w)
				+ 0.6 * smoothstep(0.0, 0.02, w + 33.0 * deg) * smoothstep(0.0, 0.02, -27.0 * deg - w)
				+ 0.5 * smoothstep(45.0 * deg, 60.0 * deg, abs(w));
		float edges = line(w - 7.0 * deg, 0.02) + line(w - 18.0 * deg, 0.02) + line(w + 7.0 * deg, 0.02) + line(w + 20.0 * deg, 0.02)
				+ 0.6 * (line(w - 24.0 * deg, 0.014) + line(w - 31.0 * deg, 0.014) + line(w + 27.0 * deg, 0.014) + line(w + 33.0 * deg, 0.014));
		vec2 spot = vec2(1.2, -22.5 * deg);
		float in_spot = inside(at, spot, vec2(0.155, 0.10));
		light = color * mesh * 0.30 + mix(color * 0.13, second * 0.26, clamp(belt, 0.0, 1.0)) + mix(color, second, 0.5) * edges * 0.8 * (1.0 - in_spot);
		light = mix(light, vec3(1.0, 0.16, 0.06) * 0.42, in_spot);
		light += vec3(1.0, 0.35, 0.2) * (ring(at, spot, vec2(0.155, 0.10), 0.022) + 0.7 * ring(at, spot, vec2(0.10, 0.062), 0.014));
	} else if (kind == 2) {        // Saturn: soft bands, and the hexagon round its north pole.
		float bands = 0.5 + 0.5 * sin(lat * 26.0 + 1.5 * sin(lat * 7.0));
		light = color * mesh * 0.38 + mix(color, second, bands) * (0.12 + 0.10 * bands) + color * grid(lat, 10.0 * deg, 0.014) * 0.5;
		float a = mod(lon, PI / 3.0) - PI / 6.0;
		light += color * line((90.0 * deg - lat) - 12.5 * deg * cos(PI / 6.0) / cos(a), 0.022) * 1.2;
	} else if (kind == 3) {        // Uranus: nearly plain, brighter towards the pole.
		light = color * (mesh * 0.5 + 0.10 + 0.10 * smoothstep(0.5, 1.2, lat)) + second * line(lat - 45.0 * deg, 0.016) * 0.7;
	} else if (kind == 4) {        // Neptune: a dark spot with white clouds along it.
		vec2 spot = vec2(0.6, -20.0 * deg);
		float cloud = line(lat + 31.0 * deg + 0.03 * sin(lon * 3.0), 0.03) * smoothstep(0.2, 0.7, sin(lon * 2.0 + 0.4)) + line(lat - 27.0 * deg - 0.02 * sin(lon * 5.0), 0.02) * smoothstep(0.4, 0.8, sin(lon * 3.0));
		light = color * (mesh * 0.5 + 0.14 + 0.05 * sin(lat * 14.0)) * (1.0 - 0.75 * inside(at, spot, vec2(0.26, 0.12)));
		light += color * ring(at, spot, vec2(0.26, 0.12), 0.02) + second * cloud * 0.9;
	} else if (kind == 5) {        // Earth: its coasts, from a map of the distance to them.
		vec2 uv = vec2(fract(lon / TAU + 0.5), 0.5 - lat / PI);
		vec2 dx = dFdx(at) / vec2(TAU, -PI), dy = dFdy(at) / vec2(TAU, -PI);
		dx.x -= round(dx.x); dy.x -= round(dy.x);
		float far = (textureGrad(coast, uv, dx, dy).r - 0.5) * 0.5;     // Radians, positive on land.
		float land = smoothstep(-0.005, 0.005, far);
		light = mix(color * (mesh * 0.55 + 0.07), second * (mesh * 0.45 + 0.13), land) + mix(second, vec3(1.0), 0.35) * line(far, 0.011) * 1.1;
		light = mix(light, vec3(0.75, 0.88, 1.0) * (0.35 + mesh * 0.4), max(smoothstep(-66.0 * deg, -70.0 * deg, lat) * land, smoothstep(80.0 * deg, 83.0 * deg, lat)));
	} else if (kind == 6) {        // Mars: polar caps, the Tharsis volcanoes and Valles Marineris.
		light = color * (mesh * 0.55 + 0.09);
		light += color * (ring(at, vec2(-133.8, 18.65) * deg, vec2(0.10), 0.02) + ring(at, vec2(-133.8, 18.65) * deg, vec2(0.045), 0.014)
				+ ring(at, vec2(-104.5, 11.8) * deg, vec2(0.055), 0.016) + ring(at, vec2(-112.6, 1.5) * deg, vec2(0.055), 0.016) + ring(at, vec2(-120.5, -8.35) * deg, vec2(0.055), 0.016)
				+ ring(at, vec2(70.0, -42.4) * deg, vec2(0.32, 0.24), 0.02)) * 1.2;
		float gorge = lat + (9.5 + 4.0 * smoothstep(-90.0, -45.0, lon / deg)) * deg - 0.02 * sin(lon * 17.0);
		light += mix(color, vec3(1.0, 0.8, 0.5), 0.4) * line(gorge, 0.035) * smoothstep(-95.0, -90.0, lon / deg) * smoothstep(-38.0, -46.0, lon / deg) * 1.3;
		light = mix(light, second * (0.45 + 0.4 * mesh), max(smoothstep(78.0, 81.0, lat / deg + 1.5 * sin(lon * 5.0)), smoothstep(82.0, 84.0, -lat / deg + sin(lon * 4.0))));
	} else if (kind == 7) {        // Venus: clouds that lie across it as a wide Y.
		float y = abs(lat) - 0.55 * abs(mod(lon + PI, TAU) - PI);
		light = color * (mesh * 0.35 + 0.16) + second * grid(y, 14.0 * deg, 0.02) * 0.55;
	} else if (kind == 8) {        // Mercury: craters, and the great basin of Caloris.
		light = color * (mesh * 0.4 + 0.05) + color * craters(spun, 4.0) * 0.9;
		light += second * (ring(at, vec2(170.0, 30.5) * deg, vec2(0.31), 0.022) + ring(at, vec2(170.0, 30.5) * deg, vec2(0.24), 0.014));
	} else if (kind == 9) {        // Pluto: the bright heart.
		vec2 h = (at - vec2(175.0, 14.0) * deg); h.x = mod(h.x + PI, TAU) - PI; h /= 0.42;
		h.y -= 0.42 * abs(h.x) * (1.6 - abs(h.x)) - 0.25;
		float heart = length(h * vec2(0.95, 1.1)) - 0.85;
		light = color * (mesh * 0.45 + 0.05) + color * craters(spun, 5.0) * 0.5 * smoothstep(0.0, 0.1, heart);
		light += second * (line(heart * 0.4, 0.022) + 0.28 * smoothstep(0.03, -0.03, heart));
	} else if (kind == 10) {       // Europa and others: long cracks across the ice.
		light = color * (mesh * 0.35 + 0.08);
		for (int i = 0; i < 9; i++) {
			vec3 a = normalize(vec3(hash(vec2(float(i), 1.0)), hash(vec2(float(i), 2.0)), hash(vec2(float(i), 3.0))) - 0.5);
			light += mix(color, vec3(1.0, 0.45, 0.25), 0.35) * line(dot(spun, a) - 0.25 * (hash(vec2(float(i), 4.0)) - 0.5) + 0.02 * sin(spun.x * 11.0 + float(i)), 0.016) * 0.75;
		}
	} else if (kind == 11) {       // Io: its volcanoes.
		light = color * (mesh * 0.45 + 0.11);
		vec3 q = spun * 3.4, c = floor(q);
		vec3 o = normalize(c + 0.5);
		float d = distance(spun, o);
		light += vec3(1.0, 0.3, 0.05) * (smoothstep(0.06, 0.03, d) + line(d - 0.10, 0.018)) * step(0.45, hash3(c));
	} else if (kind == 12) {       // Titan: only its haze.
		light = color * (mesh * 0.3 + 0.17);
	} else if (kind == 13) {       // The Moon: the seas on its near side.
		float seas = max(max(inside(at, vec2(-15.6, 32.8) * deg, vec2(0.33)), inside(at, vec2(17.5, 28.0) * deg, vec2(0.2))), max(inside(at, vec2(31.4, 8.5) * deg, vec2(0.25)), inside(at, vec2(-57.4, 18.4) * deg, vec2(0.55, 0.6))));
		light = color * (mesh * 0.4 + 0.10 * (1.0 - 0.8 * seas)) + color * craters(spun, 4.5) * 0.8 * (1.0 - seas);
		light += color * (ring(at, vec2(-15.6, 32.8) * deg, vec2(0.33), 0.016) + ring(at, vec2(17.5, 28.0) * deg, vec2(0.2), 0.016) + ring(at, vec2(31.4, 8.5) * deg, vec2(0.25), 0.016) + ring(at, vec2(59.1, 17.0) * deg, vec2(0.13), 0.016)) * 0.8;
	} else {                       // Any other small world: craters.
		light = color * (mesh * 0.5 + 0.06) + mix(color, second, 0.5) * craters(spun, 4.0) * 0.7;
	}
	float day = dot(normalize(out_there), normalize(to_sun));
	float edge = pow(clamp(1.0 - abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 3.0);
	light *= mix(0.34, 1.05, smoothstep(-0.25, 0.35, day));
	light += color * edge * mix(0.16, 0.85, smoothstep(-0.6, 0.5, day));
	ALBEDO = light * haze * (0.34 + 0.62 * level + voice * 0.7);
}
