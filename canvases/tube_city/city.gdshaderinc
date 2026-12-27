// Tube City: what its three shaders share. Adapted from Tube City - The White Line 0.8 by Ian Rastall (MIT), as the Rush video drew it.
// Units are meters. We are at the origin; "ahead" is how far down the tube a place lies from us. Colors are as the screen shows
// them and are made linear at the very end.

uniform sampler2D table : filter_nearest, repeat_disable;     // ride.gd, write_table()
uniform int cell;                 // The cell of the table that we are in,
uniform float in_cell;            // and how far into it.
uniform vec2 eye;                 // From the middle of the tube, bends counted.
uniform float lane_here;          // Which lane is under us.
uniform float bend_whole;         // How many long bends lie behind us, and how much of this one,
uniform float bend_part;
uniform float come;               // and how far we have come since the start of the tube.
uniform float slab_row;           // Counts for patterns that would lose their fineness on a long way.
uniform float slab_part;
uniform float tile_row;
uniform float count_whole;
uniform float count_part;
uniform float ripple_at;
uniform float smear;              // Half as many meters as go by while a picture is exposed.

uniform float phase;              // Beats
uniform float home;               // Which look; between two of them while it changes.
uniform vec3 tones[44];
uniform vec4 walls;
uniform float amb_;
uniform float lamp_;
uniform float ring_;
uniform float strip_;
uniform float air_;
uniform float alone;
uniform float border_;
uniform float rate;               // 0 at the first speed, 1 at four times that.
uniform float power_before;
uniform float power_wall;
uniform float power_road;
uniform float power_outer;
uniform float front;
uniform float opening_;
uniform float runner;
uniform float glow_;
uniform float hit;
uniform float flood;
uniform float flood_tone;
uniform vec4 shots[4];
uniform vec4 sweeps[2];
uniform vec4 notes[8];            // how far ahead, how far it moves the wall, which parts, light
uniform float grow;
uniform float crunch;
uniform float heat;
uniform vec3 mood;
uniform float fade;

const float PITCH = 0.06283185307;      // A lane, as an angle.
const float BORE = 800.0;
const float HALL = 4500.0;
const float CELL = 48.828125;
const int ACROSS = 4096;
const int ROWS = 14;
const float BEAT = 440.0;               // The length of the pattern in the wall. It has nothing to do with the music.

struct Gains { float amb; float lamp; float ring; float strip; float air; float border; vec3 fog; };

vec2 radial(float lane) { return vec2(sin(lane * PITCH), -cos(lane * PITCH)); }
float stripe(float x, float w, float aa) { return (1.0 - smoothstep(w - aa, w + aa, abs(x))) * min(1.0, w / aa); }
float repeat_d(float x, float period) { return (fract(x / period + 0.5) - 0.5) * period; }
float sat(float x) { return clamp(x, 0.0, 1.0); }
vec3 sat3(vec3 x) { return clamp(x, vec3(0.0), vec3(1.0)); }
float noise2(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

vec3 tone_(int k) {
	k = clamp(k, 0, 10);
	int a = clamp(int(home), 0, 3);
	return mix(tones[a * 11 + k], tones[min(a + 1, 3) * 11 + k], sat(home - float(a)));
}

// ---------------------------------------------------------------- the table

vec4 entry(int at, int row) { return texelFetch(table, ivec2(at & (ACROSS - 1), (at >> 12) * ROWS + row), 0); }

// Which cell a place lies in, and how far it is from the middle of that.
int cell_at(float ahead, out float off) {
	float q = (ahead + in_cell) / CELL;
	float whole = floor(q);
	off = (q - whole - 0.5) * CELL;
	return clamp(cell + int(whole), 0, (textureSize(table, 0).y / ROWS) * ACROSS - 1);
}

// Meters to the nearest beat, hoop, eighth and truss; then the number of the eighth, and half the way between the hoops here.
void marks_at(float ahead, out vec4 mk, out vec4 mg) {
	float off;
	int at = cell_at(ahead, off);
	mk = entry(at, 3) - off;
	mg = entry(at, 4);
}

float chamber_at(float ahead) {
	float off;
	int at = cell_at(ahead, off);
	return mix(entry(at, 13).x, entry(at + 1, 13).x, off / CELL + 0.5);
}

// ---------------------------------------------------------------- the shape

// One long bend after another, each leaning a new way, straight where they meet. tube_city.gd has the same.
vec2 bend_at(float ahead) {
	float s = bend_part + ahead / 90000.0;
	float k = bend_whole + floor(s);
	float h = sin(3.14159265 * fract(s));
	vec2 a = vec2(cos(k * 1.7 + 0.6), 0.62 * sin(k * 1.7 + 0.6));
	float g = sat((come + ahead - 41000.0) / 26000.0);
	return a / length(a) * 1700.0 * h * h * h * h * g * g * (3.0 - 2.0 * g);
}

// Which parts of the tube a note takes: 0 to 9 one of them, -1 all, -2 the even ones, -3 the odd ones, more than 9 a pair.
float taken(float lane, float which) {
	float l = (lane - 4.5) / 10.0;
	float d;
	if (which > 9.5) {
		float side = floor(which * 0.1) - 1.0;
		float own = which - 10.0 * (side + 1.0);
		d = abs(abs((fract((l - own - 0.5) * 0.1 + 0.5) - 0.5) * 10.0) - side);
	} else if (which < -2.5) {
		d = abs(fract((l - 1.5) * 0.5 + 0.5) - 0.5) * 2.0;
	} else if (which < -1.5) {
		d = abs(fract((l - 0.5) * 0.5 + 0.5) - 0.5) * 2.0;
	} else if (which < -0.5) {
		return 1.0;
	} else {
		d = abs(fract((l - which - 0.5) * 0.1 + 0.5) - 0.5) * 10.0;
	}
	return 1.0 - smoothstep(0.42, 0.52, d);
}

// A chamber is a true circle, simply a far bigger one. It stays tangent to our road, so the space opens up and away from us.
float blossom(float ahead, float lane) {
	float g = chamber_at(ahead);
	float c = cos((lane - lane_here) * PITCH);
	return grow + sqrt(max(0.0, (1.0 + g) * (1.0 + g) - g * g * (1.0 - c * c))) - g * c;
}

// The band is the one thing that moves the tube itself. Every note breaks ahead of us and tears past.
float struck(float ahead, float lane) {
	float push = 0.0;
	for (int i = 0; i < 8; ++i) {
		if (notes[i].y != 0.0) {
			float x = (notes[i].x - ahead) / (170.0 + 0.10 * notes[i].x);
			push += notes[i].y * taken(lane, notes[i].z) * (x > 0.0 ? exp(-2.0 * x * x) : exp(0.62 * x) * cos(1.9 * x));
		}
	}
	float mine = abs(fract((lane - lane_here) * 0.01 + 0.5) - 0.5) * 100.0;
	push *= mix(0.22, 1.0, smoothstep(5.0, 10.0, mine)) * smoothstep(250.0, 1100.0, ahead);
	// Loud enough to break the wall into slabs. They jump and drop back.
	vec3 q = fract(vec3(floor((lane + 0.5) / 2.5), floor((ahead + slab_part) / 200.0) + slab_row, 7.0) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return push + crunch * (fract((q.x + q.y) * q.z) - 0.35) * smoothstep(8.0, 13.0, mine) * smoothstep(120.0, 500.0, ahead);
}

// ---------------------------------------------------------------- the light

Gains gains_at(float P) {
	Gains g;
	g.amb = amb_ * P;
	g.lamp = lamp_ * mix(0.18, 1.0, min(P, 1.4)) * min(1.0, P * 4.0);
	g.ring = ring_ * P;
	g.strip = strip_ * mix(0.22, 1.0, min(P, 1.3));
	g.air = air_ * max(P, 0.5 * power_outer);
	g.border = border_ * min(P, 1.2);
	g.fog = mix(vec3(0.15, 0.19, 0.25), vec3(0.15, 0.26, 0.40), sat(0.25 + 0.5 * power_outer)) * g.air;
	return g;
}

// Sweeps: how much of the passing light falls on this part of the tube.
float swept(float lane) {
	float k = 0.0;
	for (int i = 0; i < 2; ++i) {
		float a = (fract((lane - lane_here - sweeps[i].x) / 100.0 + 0.5) - 0.5) * 100.0 / sweeps[i].z;
		k += sweeps[i].y * exp(-a * a * (a < 0.0 ? 0.55 : 2.2));
	}
	return k;
}

// Every big moment lights the stretch that its ring has just passed.
float wake_at(float d, float away) {
	float wake = 0.0;
	for (int i = 0; i < 4; ++i) {
		wake += shots[i].y * 0.24 * smoothstep(0.75, 1.0, d / max(shots[i].x, 1.0)) * exp(-max(d - shots[i].x, 0.0) / 1500.0) * away;
	}
	return wake;
}

vec3 shot_at(float d) {
	vec3 shot = vec3(0.0);
	for (int i = 0; i < 4; ++i) {
		shot += shots[i].y * exp(-abs(d - shots[i].x) / shots[i].z) * vec3(1.0, 0.80, 0.52);
	}
	return shot * smoothstep(90.0, 600.0, d);
}

// The leading edge of a burst, racing towards us.
float edge_at(float d) { return glow_ * exp(-abs(d - front) / (140.0 + 0.11 * front)); }

// The tint belongs to the section of the song, not to single hits.
vec3 graded(vec3 c) {
	float k = 0.40 * sat(dot(mood, vec3(0.2126, 0.7152, 0.0722)));
	return mix(c, dot(c, vec3(0.30, 0.55, 0.15)) * mood, k);
}

vec3 to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, vec3(lessThan(c, vec3(0.04045))));
}

vec3 finish(vec3 c) { return to_linear(sat3(graded(c)) * fade); }
