shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// The sheet of space-time and every light on it. land.gd has the same sums for its shape.

const int WELLS = 40;
const int ORBITS = 6;
const int LIGHTS = 40;
const int BARS = 32;
const int ZONES = 5;

uniform vec4 wells[WELLS];
uniform int well_count = 0;
uniform vec4 bowls[2];
uniform int bowl_count = 0;
uniform vec4 ramps[4];
uniform int ramp_count = 0;
uniform vec4 ripple;               // x, z, seconds since landing, strength
uniform vec4 lights[LIGHTS];       // cell x, cell z, half width in cells, strength
uniform vec3 light_colors[LIGHTS];
uniform int light_count = 0;
uniform vec4 bars[BARS];           // x, z, direction x, direction z
uniform vec4 bar_colors[BARS];     // color, half length
uniform int bar_count = 0;
uniform vec4 wave;                 // x, z, distance of the ring of light, strength
uniform float zone_from[ZONES];    // Where each section of the song begins on the sheet.
uniform vec4 zone_colors[ZONES];   // color, brightness
uniform vec4 bowl_color;
uniform vec2 sun;
uniform float start = 1e6;         // How far from the Sun the ride sets out.
uniform vec4 orbits[ORBITS];       // color, distance from the Sun on the sheet
uniform int orbit_count = 0;
uniform float level = 1.0;
uniform float cell = 1.6;
uniform float reach = 200.0;

varying vec3 at;
varying float deep;

// The sums of land.gd: the potential of a ball, the Sun's own well, and what stands out from it.
float well(float q) {
	if (q > 49.0) return 0.0;
	float edge = 1.0 - q / 49.0;
	return (q < 1.0 ? 1.0 - q / 3.0 : 0.6666667 * inversesqrt(q)) * edge * edge;
}
float fall_(vec2 p) {
	float r = distance(p, sun), x = 1.0 - r / start;
	return -start * (0.03 * x + 0.07 * pow(max(x, 0.0), 3.0)) - 82.0 * well(r * r / 1600.0);
}
float relief(vec2 p) {
	float y = 0.9 * sin(p.y * 0.061) * cos(p.x * 0.043 + 0.4);
	for (int i = 0; i < well_count; i++) {
		vec2 d = wells[i].xy - p;
		if (abs(d.x) < 7.0 * wells[i].w) y -= wells[i].z * well(dot(d, d) / (wells[i].w * wells[i].w));
	}
	for (int i = 0; i < bowl_count; i++) {
		vec2 d = bowls[i].xy - p;
		y -= bowls[i].z * well(dot(d, d) / (bowls[i].w * bowls[i].w));
	}
	for (int i = 0; i < ramp_count; i++) {
		float z = p.y - ramps[i].y, side = (p.x - ramps[i].x) / 16.0;
		y += ramps[i].z * exp(-side * side) * exp(-z * z / (z < 0.0 ? ramps[i].w * ramps[i].w : 14.0));
	}
	return y;
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w.y = relief(w.xz);
	deep = -w.y;
	w.y += fall_(w.xz);
	float r = distance(w.xz, ripple.xy), front = ripple.z * 34.0;
	w.y += ripple.w * 1.5 * exp(-ripple.z * 1.5) * sin((r - front) * 0.34) * smoothstep(2.0, 10.0, front - r) * exp(-r * 0.018);
	at = w;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}

// How much of a pixel is covered by lines a given width apart and wide, sharp up close and even far away.
float lines(float x, float every, float wide) {
	float u = x / every, px = max(fwidth(u), 1e-5), w = wide / every;
	float drawn = max(w, px * 1.1), d = abs(fract(u - 0.5) - 0.5);
	float on = smoothstep(drawn * 0.5 + px * 0.75, drawn * 0.5 - px * 0.25, d) * min(1.0, w / drawn + 0.35);
	return mix(on, min(1.0, w * 1.5), smoothstep(0.25, 0.7, px));
}

void fragment() {
	vec2 p = at.xz;
	float away = distance(at, CAMERA_POSITION_WORLD), haze = exp(-pow(away / reach, 2.0) * 2.6);
	vec4 zone = zone_colors[0];
	for (int i = 1; i < ZONES; i++) if (floor(p.y / cell) * cell >= zone_from[i]) zone = zone_colors[i];
	for (int i = 0; i < bowl_count; i++) {
		float d = distance(p, bowls[i].xy) / bowls[i].w;
		zone = mix(zone, bowl_color, 1.0 - smoothstep(2.4, 3.1, d));
	}
	// Deep places shift towards red, as light climbing out of a well does.
	float fall = clamp(deep / 11.0, 0.0, 1.0);
	vec3 base = mix(zone.rgb, vec3(1.0, 0.36, 0.09), fall * 0.85) * zone.a * level;
	float fine = max(lines(p.x, cell, 0.045), lines(p.y, cell, 0.045));
	float bold = max(lines(p.x, cell * 8.0, 0.11), lines(p.y, cell * 8.0, 0.11));
	vec3 light = base * (fine * (0.6 + fall * 1.1) + bold * 1.1) + base * 0.012;
	// The way of each planet round the Sun.
	float out_from = distance(p, sun), step_ = fwidth(out_from), thick = max(0.22, step_ * 1.1);
	for (int i = 0; i < orbit_count; i++) {
		float d = abs(out_from - orbits[i].w);
		light += orbits[i].rgb * (smoothstep(thick * 0.5 + step_ * 0.75, thick * 0.5 - step_ * 0.25, d) * min(1.0, 0.22 / thick + 0.25) * 0.8 + exp(-d * 1.3) * 0.10) * level;
	}
	// Lit cells: notes ahead.
	vec2 mine = floor(p / cell), inside = fract(p / cell);
	float edge = min(min(inside.x, 1.0 - inside.x), min(inside.y, 1.0 - inside.y));
	for (int i = 0; i < light_count; i++) {
		vec2 d = abs(mine - lights[i].xy);
		float far = max(d.x, d.y);
		if (far <= lights[i].z) {
			float in_cell = smoothstep(0.02, 0.10, edge);
			light += light_colors[i] * lights[i].w * (1.0 - 0.28 * far) * (0.95 * in_cell + 1.4 * fine);
		} else if (far < lights[i].z + 7.0) {
			light += light_colors[i] * lights[i].w * exp(-(far - lights[i].z) * 0.75) * fine * 0.8;
		}
	}
	// Drums: bars across the way, passed on the beat.
	for (int i = 0; i < bar_count; i++) {
		vec2 d = p - bars[i].xy;
		float along = dot(d, bars[i].zw), across = abs(dot(d, vec2(bars[i].w, -bars[i].z)));
		float px = fwidth(along), w = max(0.13, px * 0.8), end = bar_colors[i].a;
		if (across < end && abs(along) < 4.0) {
			float on = smoothstep(w + px, w, abs(along)) * min(1.0, 0.13 / w + 0.25) + exp(-abs(along) * 2.6) * 0.09;
			light += bar_colors[i].rgb * on * smoothstep(end, end * 0.55, across);
		}
	}
	// The light of a big moment closes in on the place where it lands.
	float ring = distance(p, wave.xy) - wave.z;
	light += (zone.rgb * 0.6 + vec3(0.6)) * wave.w * exp(-ring * ring / 40.0) * (fine * 2.2 + bold * 2.0 + 0.10);
	ALBEDO = light * haze;
	ALPHA = clamp(mix(0.80, 1.0, smoothstep(60.0, 140.0, away)), 0.0, 1.0) * smoothstep(0.3, 1.2, away) * smoothstep(reach * 1.25, reach * 0.8, away);
}
