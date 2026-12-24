shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// The sheet of space-time and every light on it. land.gd has the same sums for its shape.

const int WELLS = 40;
const int ORBITS = 6;
const int LIGHTS = 40;
const int BARS = 32;
const int ZONES = 5;
const int HITS = 8;
const int TONES = 6;

uniform vec4 wells[WELLS];
uniform int well_count = 0;
uniform vec4 bowls[3];
uniform int bowl_count = 0;
uniform vec4 ripple;               // x, z, seconds since landing, strength
uniform vec4 lights[LIGHTS];       // x, z, radius, strength
uniform vec3 light_colors[LIGHTS];
uniform int light_count = 0;
uniform vec4 bars[BARS];           // x, z, direction x, direction z
uniform vec4 bar_colors[BARS];     // color, half length
uniform int bar_count = 0;
uniform vec4 wave;                 // x, z, distance of the ring of light, strength
uniform float zone_from[ZONES];    // Where each section of the song begins on the sheet.
uniform float zone_way = 1.0;      // -1 on the way back out, where they follow each other the other way.
uniform vec2 smear = vec2(0.0);    // How far the sheet moves while a frame is exposed, at great speed.
uniform vec4 zone_colors[ZONES];   // color, brightness
uniform vec4 bowl_color;
uniform vec2 sun;
uniform float start = 1e6;         // How far from the Sun the ride sets out.
uniform vec4 orbits[ORBITS];       // color, distance from the Sun on the sheet
uniform int orbit_count = 0;
uniform float level = 1.0;
uniform vec4 hits[HITS];           // The last drum hits: kind (0 kick, 1 snare, 2 fill, 3 crash), seconds since, strength, a number of its own
uniform int hit_count = 0;
uniform vec4 tones[TONES];         // The last notes: how deep in a well they light it, strength, a number of its own
uniform vec3 tone_colors[TONES];
uniform int tone_count = 0;
uniform vec4 cues;                 // How strongly each sounds now: kick, snare, low notes, high notes
uniform float voice = 0.0;
uniform float cell = 1.6;
uniform float reach = 200.0;

varying vec3 at;
varying float deep;

// The sums of land.gd: the potential of a ball, the Sun's own well, and what stands out from it.
float well(float q) {
	if (q > 49.0) return 0.0;
	float edge = 1.0 - q / 49.0;
	return (q < 1.0 ? 1.0 - q * (0.6666667 - 0.2 * q) : 0.5333333 * inversesqrt(q)) * edge * edge;
}
float fall_(vec2 p) {
	float r = distance(p, sun), x = 1.0 - r / start;
	return -start * (0.03 * x + 0.07 * pow(max(x, 0.0), 3.0)) - 82.0 * well(r * r / 1600.0);
}
float relief(vec2 p) {
	float y = 0.0;
	for (int i = 0; i < well_count; i++) {
		vec2 d = wells[i].xy - p;
		if (abs(d.x) < 7.0 * wells[i].w) y -= wells[i].z * well(dot(d, d) / (wells[i].w * wells[i].w));
	}
	for (int i = 0; i < bowl_count; i++) {
		vec2 d = bowls[i].xy - p;
		y -= bowls[i].z * well(dot(d, d) / (bowls[i].w * bowls[i].w));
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
float lines(float x, float every, float wide, float moved) {
	float u = x / every, px = max(max(fwidth(u), moved / every), 1e-5), w = wide / every;
	float drawn = max(w, px * 1.1), d = abs(fract(u - 0.5) - 0.5);
	float on = smoothstep(drawn * 0.5 + px * 0.75, drawn * 0.5 - px * 0.25, d) * min(1.0, w / drawn + 0.35);
	return mix(on, min(1.0, w * 1.5), smoothstep(0.25, 0.7, px));
}

float chance(vec2 id, float seed) {
	vec3 q = fract(vec3(id.xyx) * 0.1031 + seed * 0.137);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// A lit panel: the inside of a square, a little smaller than it. Far away it fades into its mean.
float panel(vec2 p, float size, float rim) {
	vec2 f = fract(p / size), px = max(fwidth(p / size), vec2(1e-4));
	vec2 in_ = smoothstep(vec2(rim) - px * 0.5, vec2(rim) + px * 0.5, min(f, 1.0 - f));
	return mix(in_.x * in_.y, 0.6, smoothstep(0.3, 0.9, max(px.x, px.y)));
}

// The panels answer the drums and the notes, each kind in its own way and with its own panels.
vec3 panels(vec2 p, vec2 me, vec3 base, float away) {
	vec3 light = vec3(0.0);
	float one = panel(p, cell, 0.09), two = panel(p, cell * 2.0, 0.06), four = panel(p, cell * 4.0, 0.04);
	vec2 id1 = floor(p / cell), id2 = floor(p / (cell * 2.0)), id4 = floor(p / (cell * 4.0));
	float from4 = distance((id4 + 0.5) * cell * 4.0, me);
	for (int i = 0; i < hit_count; i++) {
		float age = hits[i].y, strong = hits[i].z, seed = hits[i].w, rise = smoothstep(0.0, 0.10, age);
		if (hits[i].x < 0.5) {              // A kick: large panels, in a ring that runs outward from under us.
			float d = (from4 - 8.0 - age * 62.0) / 13.0;
			light += base * four * step(0.70, chance(id4, seed)) * exp(-d * d - age * 1.7) * rise * strong * 0.6;
		} else if (hits[i].x < 1.5) {       // A snare: panels strewn all over, gone at once.
			light += vec3(1.0, 0.32, 0.62) * two * step(0.93, chance(id2, seed)) * exp(-age * 4.0) * rise * strong * 0.95;
		} else if (hits[i].x < 2.5) {       // A fill: the smallest, here and there, each hit in a color of its own.
			vec3 hue = 0.55 + 0.45 * cos(6.2832 * (seed * 0.071 + vec3(0.0, 0.33, 0.67)));
			light += hue * one * step(0.955, chance(id1, seed)) * exp(-age * 5.0) * rise * strong * 1.2;
		} else {                            // A crash: a wide front that leaves panels glowing behind it.
			float d = from4 - age * 80.0;
			light += vec3(1.0, 0.92, 0.78) * four * step(0.74, chance(id4, seed)) * smoothstep(4.0, -4.0, d) * exp(-age * 1.6 + d * 0.012) * rise * strong * 0.55;
		}
	}
	for (int i = 0; i < tone_count; i++) {  // A note: one level all round the walls of a well, low notes at the bottom and high ones at the rim.
		float d = (deep - tones[i].x) / 1.5;
		light += tone_colors[i] * two * step(0.45, chance(id2, tones[i].z)) * exp(-d * d) * tones[i].y * 0.9 * smoothstep(2.0, 6.0, deep);
	}
	// The voice: a few that stay the same all through, and swell while someone sings.
	light += mix(vec3(1.0, 0.80, 0.5), base, 0.3) * one * step(0.965, chance(id1, 7.0)) * voice * 0.8;
	return light * mix(0.06, 1.0, smoothstep(5.0, 28.0, away));      // They fade before they reach us, and none fills the picture.
}

void fragment() {
	vec2 p = at.xz;
	float away = distance(at, CAMERA_POSITION_WORLD), haze = exp(-pow(away / reach, 2.0) * 2.6);
	vec4 zone = zone_colors[0];
	for (int i = 1; i < ZONES; i++) if (floor(p.y / cell) * cell * zone_way >= zone_from[i]) zone = zone_colors[i];
	for (int i = 0; i < bowl_count; i++) {
		float d = distance(p, bowls[i].xy) / bowls[i].w;
		zone = mix(zone, bowl_color, 1.0 - smoothstep(2.4, 3.1, d));
	}
	// Deep places shift towards red, as light climbing out of a well does.
	float fall = smoothstep(4.0, 52.0, deep);
	vec3 base = mix(zone.rgb, vec3(1.0, 0.36, 0.09), fall * 0.85) * zone.a * level;
	float fine = max(lines(p.x, cell, 0.045, smear.x), lines(p.y, cell, 0.045, smear.y));
	float bold = max(lines(p.x, cell * 8.0, 0.11, smear.x), lines(p.y, cell * 8.0, 0.11, smear.y));
	vec3 light = base * (fine * (0.6 + fall * 1.1) + bold * 1.1) + base * 0.012;
	// The way of each planet round the Sun.
	float out_from = distance(p, sun), step_ = max(fwidth(out_from), 0.004), thick = max(0.22, step_ * 1.1);
	for (int i = 0; i < orbit_count; i++) {
		float d = abs(out_from - orbits[i].w);
		light += orbits[i].rgb * (smoothstep(thick * 0.5 + step_ * 0.75, thick * 0.5 - step_ * 0.25, d) * min(1.0, 0.22 / thick + 0.25) * 0.8 + exp(-d * 1.3) * 0.10) * level;
	}
	// Comets over the sheet shine on its lines.
	for (int i = 0; i < light_count; i++) {
		vec2 d = (p - lights[i].xy) / lights[i].z;
		float near = max(0.0, 1.0 - dot(d, d));
		light += light_colors[i] * lights[i].w * near * near * (fine * 1.5 + bold + 0.16);
	}
	light += panels(p, CAMERA_POSITION_WORLD.xz, base, away) * min(1.0, level + 0.35);
	// Studs where the bold lines cross. Each belongs to one of four cues and lights up for it alone.
	vec2 cross_ = (fract(p / (cell * 4.0) + 0.5) - 0.5) * cell * 4.0, stud = round(p / (cell * 4.0));
	float dot_ = length(cross_), dpx = max(fwidth(dot_), 1e-4), own = chance(stud, 3.0) * 4.0;
	float cue = own < 1.0 ? cues.x : own < 2.0 ? cues.y : own < 3.0 ? cues.z : cues.w;
	vec3 stud_color = own < 1.0 ? vec3(0.35, 0.65, 1.0) : own < 2.0 ? vec3(1.0, 0.35, 0.65) : own < 3.0 ? vec3(1.0, 0.55, 0.15) : vec3(0.35, 1.0, 0.8);
	float big_ = 0.16 + 0.22 * cue;
	light += stud_color * (smoothstep(big_ + dpx, big_ - dpx * 0.3, dot_) * min(1.0, big_ / dpx) * (0.18 + 1.8 * cue) + exp(-dot_ * 3.0) * cue * 0.35) * level;
	// Drums: bars across the way, passed on the beat.
	for (int i = 0; i < bar_count; i++) {
		vec2 d = p - bars[i].xy;
		float along = dot(d, bars[i].zw), across = abs(dot(d, vec2(bars[i].w, -bars[i].z)));
		float px = max(fwidth(along), 1e-4), w = max(0.13, px * 0.8), end = bar_colors[i].a;
		if (across < end && abs(along) < 4.0) {
			float on = smoothstep(w + px, w, abs(along)) * min(1.0, 0.13 / w + 0.25) + exp(-abs(along) * 2.6) * 0.09;
			on *= mix(0.15, 1.0, smoothstep(3.0, 18.0, away));       // Less glare as it passes under us.
			light += bar_colors[i].rgb * on * smoothstep(end, end * 0.55, across);
		}
	}
	// The light of a big moment closes in on the place where it lands.
	float ring = distance(p, wave.xy) - wave.z;
	light += (zone.rgb * 0.6 + vec3(0.6)) * wave.w * exp(-ring * ring / 40.0) * (fine * 2.2 + bold * 2.0 + 0.10);
	ALBEDO = light * haze;
	ALPHA = clamp(mix(0.80, 1.0, smoothstep(60.0, 140.0, away)), 0.0, 1.0) * smoothstep(0.3, 1.2, away) * smoothstep(reach * 1.25, reach * 0.8, away);
}
