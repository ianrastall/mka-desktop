shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
// Our tube: a hundred lanes in ten parts, each with a color of its own. The drums and the notes are built into it.
#include "res://tube_city/city.gdshaderinc"

uniform float first;       // Where the mesh begins, from us.
varying vec2 at;           // Lane, meters ahead
varying vec3 seen;

const int OWNER[10] = {1, 5, 9, 2, 7, 3, 0, 4, 8, 6};

void vertex() {
	float lane = VERTEX.x;
	float ahead = VERTEX.y + first;
	at = vec2(lane, ahead);
	VERTEX = vec3(radial(lane) * (BORE * blossom(ahead, lane) - struck(ahead, lane)) + bend_at(ahead) - eye, -ahead);
	seen = VERTEX;
}

// THE DRUMS. Every hit is built into the tube, at the place that is as far ahead of us when it is played as the eye needs.
vec3 drummed(float lane, float ahead, float near, float reach, float ds, float d, vec3 tint) {
	float off;
	int here = cell_at(ahead, off);
	vec4 z = entry(here, 0) - off;
	vec4 g = entry(here, 1);
	vec4 f = entry(here, 2);
	float warn = max(0.0, rate);
	float soft = max(ds, 3.0);
	float show = smoothstep(600.0, 1700.0, d) * (1.0 - smoothstep(9000.0, 17000.0, d));
	vec3 place = rate < 0.0 ? mix(vec3(1300.0, 1900.0, 2400.0), vec3(900.0, 1300.0, 1700.0), sat(-rate / 0.78)) : mix(vec3(1300.0, 1900.0, 2400.0), vec3(1900.0, 2800.0, 3300.0), rate);
	float speed = 972.0 * exp2(2.0 * rate);
	vec3 since = (place - ahead - z.xyw) / speed;
	vec3 on = smoothstep(vec3(-0.014), vec3(0.004), since);
	g.xyw *= on * (0.25 + 2.6 * exp(-max(since, vec3(0.0)) * 6.0)) + 0.10 * (1.0 - on);
	vec3 c = vec3(0.0);
	// Kick: a bar across the road and up both sides of it, with a little light spilling back.
	c += (1.0 - smoothstep(13.0, 22.0, reach)) * g.x * vec3(1.0, 0.86, 0.62) * (0.80 * stripe(z.x, 45.0 + 35.0 * warn, soft) + 0.16 * (1.0 - 0.85 * warn) * exp(-abs(z.x) * (z.x < 0.0 ? 0.030 : 0.012))) * smoothstep(300.0, 900.0, d);
	// Snare: a riveted hoop round the walls.
	float rivet = 0.35 + 0.65 * stripe(repeat_d(lane + 0.5, 2.0), 0.55, max(fwidth(lane), 0.05));
	c += (1.0 - near) * g.y * vec3(0.80, 0.93, 1.0) * (0.95 * rivet * stripe(z.y, 32.0 + 30.0 * warn, soft) + 0.14 * exp(-abs(z.y) * 0.025)) * show;
	// A fill: one plate for each hit, each a step further round. Dim glass as it comes; at its own hit it lights in its own color, then fades.
	float across = abs(repeat_d(lane - f.x, 100.0));
	float along = abs(z.z) - f.y;
	float late = (f.z - ahead - z.z) / speed;
	float lit = smoothstep(-0.014, 0.004, late);
	float power = lit * (0.34 * exp(-max(late, 0.0) * 0.9) + 0.66 * exp(-max(late, 0.0) * 3.6));
	float plate = (1.0 - smoothstep(4.0, 4.4, across)) * (1.0 - smoothstep(-soft, soft, along));
	float rimmed = max(smoothstep(3.3, 3.8, across), smoothstep(-10.0 - soft, -6.0, along));
	vec3 own = tint / max(max(tint.r, max(tint.g, tint.b)), 0.04);
	own = sat3(mix(vec3(dot(own, vec3(0.3, 0.6, 0.1))), own, 1.75));
	c += plate * g.z * (own * (0.10 + 0.26 * rimmed) * (1.0 - lit) + power * (own * (2.3 + 0.5 * rimmed) + 0.22 * rimmed)) * show;
	c += (1.0 - plate) * g.z * power * own * 0.42 * exp(-max(across - 4.0, 0.0) * 0.55 - max(along, 0.0) * 0.028) * show;
	// Crash: a wide white ring that trails light.
	c += g.w * vec3(1.0, 0.95, 0.86) * (0.80 * stripe(z.w, 50.0 + 45.0 * warn, soft) + (0.20 - 0.15 * warn) * exp(-abs(z.w) * (z.w < 0.0 ? 0.016 : 0.008))) * show * (0.45 + 0.55 * (1.0 - near));
	return c;
}

// A MEASURE'S NOTES, built into the chamber ahead. While a measure plays, each note lights its own plate at its own place in the bar,
// high notes high up the wall. The plate goes on glowing until we reach it, so by the time we enter the chamber its whole measure is
// written around us.
vec3 written(float lane, float ahead, float near, float ds, float d) {
	float soft = max(ds, 4.0);
	float show = smoothstep(1300.0, 2700.0, d) * (1.0 - smoothstep(10000.0, 16000.0, d));
	vec3 c = vec3(0.0);
	if (show <= 0.0) {
		return c;
	}
	float off;
	int here = cell_at(ahead, off);
	float speed = 972.0 * exp2(2.0 * rate);
	for (int k = 0; k < 4; ++k) {
		vec4 b = entry(here, 6 + 2 * k);
		if (b.x <= 0.0) {
			continue;
		}
		vec4 a = entry(here, 5 + 2 * k);
		float z = a.x - off;
		float along = abs(z) - a.y;
		float way = repeat_d(lane - a.z, 100.0);
		float across = b.w > 0.5 ? abs(abs(way) - b.z) : abs(repeat_d(way - b.z, 100.0));
		float late = (a.w - ahead - z) / speed;
		float on = smoothstep(-0.012, 0.004, late);
		float inside = (1.0 - smoothstep(2.85, 3.25, across)) * (1.0 - smoothstep(-soft, soft, along));
		float edge = inside * max(smoothstep(2.2, 2.65, across), smoothstep(-26.0 - soft, -14.0, along));
		float power = on * (1.15 * exp(-max(late, 0.0) * 5.0) + 0.50 * exp(-max(late, 0.0) * 0.30));
		vec3 own = tone_(int(b.y));
		own /= max(max(own.r, max(own.g, own.b)), 0.05);
		own = sat3(mix(vec3(dot(own, vec3(0.3, 0.6, 0.1))), own, 1.5));
		c += b.x * (inside * power * (own * 1.25 + vec3(0.30 * exp(-max(late, 0.0) * 6.0))) + edge * own * (0.05 * (1.0 - on) + 0.75 * power)
				+ (1.0 - inside) * power * own * 0.30 * exp(-max(across - 3.1, 0.0) * 0.75 - max(along, 0.0) * 0.014));
	}
	return c * show * (1.0 - 0.35 * near);
}

// The patterns in the wall: how far it is to the edge of a piece, and a number for the piece.
vec2 pieces(int kind, vec2 c) {
	vec2 w = vec2(0.0);
	float e;
	if (kind == 0) {                                       // Shards
		vec2 cell_ = floor(c);
		float f1 = 9.0;
		float f2 = 9.0;
		float shard = 0.0;
		for (int y = -1; y <= 1; ++y) {
			for (int x = -1; x <= 1; ++x) {
				vec2 g = cell_ + vec2(float(x), float(y));
				w = mod(g + 1024.0, 1024.0);
				vec2 p = g + 0.12 + 0.76 * vec2(noise2(w), noise2(w + 37.0)) - c;
				float q = dot(p, p);
				if (q < f1) {
					f2 = f1;
					f1 = q;
					shard = noise2(w + 71.0);
				} else if (q < f2) {
					f2 = q;
				}
			}
		}
		return vec2(sqrt(f2) - sqrt(f1), shard);
	} else if (kind == 1) {                                // Honeycomb
		vec2 k = vec2(1.0, 1.7320508);
		vec2 a = (fract(c / k + 0.5) - 0.5) * k;
		vec2 b = (fract(c / k) - 0.5) * k;
		vec2 g = dot(a, a) < dot(b, b) ? a : b;
		w = c - g;
		g = abs(g);
		e = 0.5 - max(dot(g, vec2(0.5, 0.8660254)), g.x);
		w = round(w * vec2(2.0, 1.1547005));
	} else if (kind == 2) {                                // Plates and channels, like a street plan
		vec2 q = floor(c);
		float s = noise2(mod(q + 1024.0, 1024.0));
		vec2 f = fract(c);
		vec2 z = s > 0.72 ? vec2(2.0, 2.0) : s > 0.45 ? vec2(1.0, 2.0) : s > 0.2 ? vec2(2.0, 1.0) : vec2(1.0, 1.0);
		w = q * 4.0 + floor(f * z);
		f = fract(f * z);
		f = min(f, 1.0 - f) / z;
		e = min(f.x, f.y);
	} else if (kind == 3) {                                // Long blades
		vec2 q = vec2(c.x + 0.5 * c.y, c.x - 0.5 * c.y);
		w = floor(q) + 300.0;
		q = fract(q);
		q = min(q, 1.0 - q);
		e = min(q.x, q.y) * 0.8;
	} else if (kind == 4) {                                // Waves: lines of equal height
		float a = c.x * 0.31415927 * 2.0;
		float v = 1.15 * c.y + 0.55 * sin(a * 2.0 + 0.9 * c.y) + 0.42 * sin(a * 3.0 - 1.3 * c.y) + 0.3 * sin(a * 5.0 + 0.37 * c.y);
		w = vec2(floor(v), 3.0);
		v = fract(v);
		e = min(v, 1.0 - v) * 0.75;
	} else {                                               // Scales: circles laid over each other
		vec2 g = vec2(c.x, c.y * 1.4);
		float row = floor(g.y);
		float best = 9.0;
		for (int k = 0; k < 2; ++k) {
			float y = row - float(k);
			float half_ = 0.5 * mod(abs(y), 2.0);
			float x = floor(g.x + half_) - half_ + 0.5;
			float r = length(vec2(g.x - x, (g.y - y) * 0.62));
			if (best > 8.0 && r < 0.70) {
				best = 0.70 - r;
				w = vec2(x * 2.0 + 40.0, y + 40.0);
			}
		}
		e = best > 8.0 ? 0.02 : best * 0.8;
	}
	return vec2(e, noise2(mod(w + 2048.0, 1024.0) + 7.0));
}

void fragment() {
	float d = length(seen);
	float lane_ = at.x;
	float ahead = at.y;
	float u = lane_ * 2.0 + 0.5;                    // Two tiles to a lane.
	float dx = max(fwidth(u) * 0.54, 0.00001);
	float raw = max(fwidth(ahead) * 0.54, 0.00001);
	float ds = max(raw, smear);                     // What passes while a picture is exposed is smeared along the way, and only along it.
	vec4 mk;
	vec4 mg;
	marks_at(ahead, mk, mg);

	// Ten parts of ten lanes.
	float sector = mod(floor((lane_ - 4.5 + 100.0) / 10.0), 10.0);
	bool shut = abs(sector - 4.0) < 0.5;                   // The video kept this one closed and in the color of the next. So do we.
	sector -= shut ? 1.0 : 0.0;
	float reach = abs(repeat_d(lane_ - lane_here, 100.0));
	float near = 1.0 - smoothstep(5.0, 9.5, reach);        // The light travels with us, so each part we come to takes over.
	float arch = abs(mk.y);                                // The start of a chamber and its middle: hoops
	float eighth = abs(mk.z);                              // Eighth notes: gaps in the strips and seams of the tiles
	float edge = 0.5 - abs(repeat_d(u, 1.0));

	// The light on the wall.
	float away = smoothstep(500.0, 2400.0, d);             // 0 beside us, 1 well down the tube, where things happen
	float lit_here = smoothstep(front * 0.86 - 120.0, front + 1.0, d);
	float wake = wake_at(d, away);
	float sweep = away * swept(lane_);
	// What the notes light: a patch of wall well ahead of us with a hot middle. It stays where it was lit and we fly towards it.
	float played = 0.0;
	float crest = 0.0;
	for (int i = 0; i < 8; ++i) {
		if (notes[i].w > 0.0) {
			float x = abs(d - notes[i].x) / ((120.0 + 0.11 * notes[i].x) * (notes[i].z < -0.5 ? 1.7 : 1.0));
			float w = taken(lane_, notes[i].z) * notes[i].w;
			played += w * (1.0 - smoothstep(0.62, 1.12, x));
			crest += min(w, 0.62) * exp(-x * x * 3.0);
		}
	}
	float clear = smoothstep(900.0, 2000.0, d);
	played = 2.1 * (1.0 - exp(-played * 1.1)) * clear;
	crest = min(crest, 0.8) * clear;
	float before = mix(power_before, power_wall, lit_here);
	float nation = smoothstep(0.10, 0.40, max(before, sweep) + played);
	float opening = opening_ * lit_here;
	Gains g = gains_at(mix(before, mix(power_before, power_road, lit_here), near) + 0.75 * sweep * (1.0 - 0.6 * near)
			+ wake * (0.35 + 0.65 * mix(power_wall, power_road, near)) + played * (1.0 - 0.45 * near));

	// The wall stops at every truss, so the steel stands outside the lanes. The part we ride stays bridged.
	float collar = abs(-mk.w - 87.0) - 118.0;
	if (collar < 0.0 && reach > 12.0 + 1.5 * stripe(eighth, 40.0, 1.0)) {
		discard;
	}
	// Every other part stands open between its hoops, onto the larger tube.
	float o = opening * smoothstep(13.0, 15.5, reach) * (1.0 - mod(sector, 2.0));
	float gap = min((3.7 * o - abs(repeat_d(lane_ - 9.5, 10.0))) * 50.0, arch - (mg.y - (mg.y - 62.0) * o));
	if (o > 0.002 && gap > 0.0 && abs(repeat_d(u + 0.5, 5.0)) > 0.07) {
		discard;
	}
	float frame = max(o * exp(-max(0.0, -gap) * 0.10), 0.8 * smoothstep(11.0, 13.0, reach) * exp(-max(0.0, collar) * 0.09));

	// Its color.
	bool forge = lane_ >= 74.5 && lane_ < 84.5;
	vec3 tint = mix(tone_(0), tone_(4), forge ? nation : 0.0);
	float paint = mix(0.18, 1.0, forge ? nation : 0.0);
	tint = mix(tint, tone_(OWNER[int(sector)]) * (abs(sector - 6.0) < 0.5 ? vec3(0.62, 0.86, 1.12) : vec3(1.0)), nation);
	paint = mix(paint, 1.0, nation);
	tint = mix(tint, tone_(int(flood_tone + 0.5)), flood * away);
	paint = mix(paint, 1.0, flood * away);

	// Glazed tiles in running bond.
	float m = ahead * 1.591549 + tile_row;
	float row = mod(floor(m), 1024.0);
	float block = u * 20.0 + fract(row * 0.5);
	float ax = 20.0 * dx;
	float ay = 1.591549 * ds;
	float gx = repeat_d(block, 1.0);
	float gy = repeat_d(m, 1.0);
	float tx = stripe(gx, 0.009, ax);
	float ty = stripe(gy, 0.016, ay);
	float bond = 0.5 * (tx + stripe(repeat_d(block + 0.5, 1.0), 0.009, ax));
	float grout = mix(max(tx, ty), 0.032 + 0.968 * bond, 0.84);
	float fine = (1.0 - smoothstep(0.24, 0.96, max(ax, ay))) * 0.23;
	float grain = (noise2(vec2(row, floor(block))) - 0.5) * fine;
	float lip = (stripe(gx + 0.018, 0.009, ax) - stripe(gx - 0.018, 0.009, ax) + stripe(gy + 0.037, 0.015, ay) - stripe(gy - 0.037, 0.015, ay)) * fine;
	float ripples = ahead + ripple_at;
	float ripple = (sin(37.0 * u * 25.13274 + 2.0 * sin(12.0 * ripples)) + sin(25.0 * ripples + sin(46.0 * u * 25.13274))) * 0.5 * fine;
	float glaze = 0.86 + grain * 0.093 + 0.014 * ripple + lip * 0.27;
	vec3 porcelain = mix(vec3(0.84, 0.92, 1.0), tint, 0.25 + 0.70 * paint) * glaze;
	float trim = stripe(edge, 0.029, dx);
	porcelain = mix(porcelain, tint * (0.36 + 0.31 * paint), trim);
	porcelain *= 1.0 - 0.66 * grout;
	porcelain += 0.085 * lip;

	// Warm pools of lamplight, and long highlights in the glaze.
	float warn = max(0.0, rate);
	float rail = repeat_d(u + 0.5, 5.0);
	float lamp = -mk.x;                                    // Beats: lamps
	float count = count_part + ahead / BEAT;
	float slab = eighth > 1500.0 ? floor((count + count_whole) * 2.0) : mg.x - (mk.z > 0.0 ? 1.0 : 0.0);
	float exposure = smoothstep(40.0, 400.0, d);
	float detail = smoothstep(15.0, 200.0, d);
	float soft = max(ds, 5.0);
	float seam = (1.0 - 0.8 * warn) * stripe(eighth, 2.6, soft);
	float tone = noise2(vec2(mod(slab + 4096.0, 2048.0), floor((u + 0.5) / 5.0))) - 0.5;
	porcelain *= 1.0 + detail * (0.11 * tone - 0.42 * seam + 0.12 * stripe(eighth - 6.0, 1.5, soft));
	float pool = exposure * exp(-abs(rail) * 0.96 - abs(lamp) * 0.013);
	float shine = abs(rail + 0.12 * grain + 0.042 * ripple);
	vec3 gold = vec3(1.0, 0.708, 0.365);
	vec3 light_ = vec3(0.71, 0.67, 0.635) * g.amb + vec3(0.48, 0.386, 0.252) * pool * g.lamp;
	float slow = (come + ahead) * 0.00034;                 // Slow pools of light that wind round the tube.
	float winding = 0.5 + 0.5 * cos(floor(u + 0.5) * 0.2513274 + slow + 1.6 * sin(slow * 0.44));
	light_ += g.amb * vec3(0.06, 0.10, 0.14) * pow(winding, 4.0) + g.amb * 0.035 * cos(slow * 0.37 + u * 0.1256637);
	light_ *= 1.0 - 0.29 * detail * exp(-arch * 0.054);
	vec3 col = porcelain * light_;
	float sheen = exposure * (0.32 * exp(-shine * 4.1) + 0.52 * exp(-shine * 23.0));
	float flare = exp(-abs(lamp + 13.0 + 8.0 * grain + 3.0 * ripple) * 0.132);
	float lit = 1.0 - 0.92 * (1.0 - 0.75 * warn) * stripe(eighth, 36.0, max(ds, 10.0));
	float gap_sheen = mix(1.0, lit, 0.85 * exp(-abs(rail) * 2.0));
	float glint = abs(repeat_d(u + 0.5, 1.0) + 0.06 * grain + 0.02 * ripple);
	float spec = exp(-glint * 14.0) * (0.11 + 0.036 * cos((come + ahead) * 0.003 + u));
	col += vec3(1.0, 0.88, 0.64) * (spec * g.amb + gap_sheen * sheen * (0.42 * g.strip + flare * 2.2 * g.lamp) + 0.085 * pool * g.lamp) * (1.0 - grout);
	col += g.strip * gold * stripe(edge - 0.038, 0.004, dx) * 0.40;
	// Bronze hoops with rivets, lit from inside.
	float rib = detail * stripe(arch, 7.0, max(ds, 4.0));
	col = mix(col, vec3(0.155, 0.113, 0.087) + gold * (0.43 * stripe(arch - 0.57, 0.085, ds) + 0.47 * stripe(repeat_d(u * 25.13274, 2.1), 0.11, dx * 25.13) * stripe(arch, 0.17, ds)), rib);
	col += g.ring * vec3(1.0, 0.80, 0.50) * exposure * (1.25 * stripe(arch, 2.6, max(ds, 3.0)) + 0.20 * exp(-arch * 0.045));
	float strip = stripe(rail, 0.075, dx) * mix(0.45, 1.0, detail);
	col = mix(col, vec3(0.17, 0.127, 0.08) + gold * 0.54 * stripe(abs(rail) - 0.059, 0.009, dx), strip);
	col += g.lamp * vec3(1.0, 0.81, 0.5) * exposure * (stripe(rail, 0.045, dx) * stripe(lamp, 23.0, ds) * 2.1 + 1.15 * exp(-abs(rail) * 6.0 - abs(lamp) * 0.045));
	// Paired rails under glass between the lanes. The strips every fifth of them carry the gaps right round the tube.
	float rail_edge = abs(edge - 0.105);
	col = mix(col, tint * 0.34, stripe(rail_edge, 0.021, dx));
	col += g.strip * mix(tint, vec3(0.67, 0.94, 1.0), 0.48) * lit * (stripe(rail_edge, 0.005, dx) * 0.86 + 1.05 * exposure * stripe(abs(rail) - 0.2, 0.055, dx));
	float sleeper = stripe(edge - 0.17, 0.015, dx) * smoothstep(3.0, 11.0, ahead) * (1.0 - smoothstep(850.0, 2600.0, ahead)) * (1.0 - smoothstep(0.6, 1.2, 2.0 * reach));
	col = mix(col, vec3(0.94, 0.78, 0.47), 0.56 * sleeper * max(stripe(mk.x, 25.0, max(19.0, ds)), stripe(-mk.w - 68.0, 17.0, max(14.0, ds))));

	// Borders glow along the way. Outside our own part the lights may be out.
	float rim = abs(repeat_d(lane_ - 4.5, 10.0)) * BORE * PITCH;
	col += g.border * vec3(1.0, 0.93, 0.80) * (0.95 * stripe(rim, 2.2, max(dx * 25.0, 0.4)) + 0.30 * exp(-rim * 0.07)) * smoothstep(4.0, 60.0, d);
	float off = mix(1.0, 0.05, alone * (1.0 - near) * (1.0 - sat(played * 1.5)));
	off = max(off, alone * (1.0 - near) * 0.4 * exp(-rim * 0.035) * sat(g.border * 2.0));
	col *= off;

	// The glaze splits along its pattern, and the heat behind it shows through.
	float hot_here = heat * (0.25 + 0.75 * away);
	if (hot_here + played > 0.01) {
		int a = clamp(int(home), 0, 3);
		vec2 piece = pieces(int(walls[fract(home) > 0.5 ? min(a + 1, 3) : a] + 0.5), vec2(u * 0.20, mod(count + count_whole, 512.0) * 2.2));
		float soft_ = clamp(ds * 0.005, 0.004, 0.30);
		float split = (1.0 - smoothstep(0.018, 0.03 + soft_, piece.x)) * min(1.0, 0.05 / soft_ + 0.25) + 0.30 * exp(-piece.x * 11.0);
		col *= 1.0 + (piece.y - 0.5) * min(1.2, 0.9 * hot_here + 0.5 * played);
		float hot = hot_here * (1.0 - 0.55 * near) + 1.1 * min(played, 1.2);
		col += hot * split * mix(vec3(0.16, 0.50, 1.0), vec3(0.82, 0.95, 1.0), sat(0.6 * played + 0.5 * split)) * exposure;
	}
	col += crest * 0.6 * (tint * 1.7 + vec3(0.34, 0.30, 0.26)) * (0.35 + 0.65 * (1.0 - near)) * exposure;
	col += frame * vec3(1.0, 0.86, 0.62) * 0.9 * g.amb * exposure;
	// Lights that run towards us on the beat, on the left rails and the right ones in turn.
	float side = mod(abs(floor((u + 0.5) / 5.0)), 2.0);
	float tail = fract((3.0 * phase - 3.0 + 6.0 * side + (ahead - 12.0) / BEAT) / 12.0) * 12.0;
	col += runner * (1.0 + 0.6 * hit) * (0.35 + 0.65 * near) * mix(tint, vec3(1.0, 0.95, 0.85), 0.55) * exposure * exp(-tail * 2.6) * (1.9 * stripe(rail, 0.09, dx) + 0.55 * exp(-abs(rail) * 3.2));
	col += drummed(lane_, ahead, near, reach, ds, d, tint) + written(lane_, ahead, near, ds, d);

	col = mix(col, g.fog, smoothstep(620.0, 19300.0, d));
	col += edge_at(d) * (vec3(0.95, 0.62, 0.28) * 0.75 + col * 1.6);
	col += shot_at(d) * 0.85 * (0.30 + 2.2 * col) + sweep * 0.035 * vec3(0.45, 0.75, 1.0);
	ALBEDO = finish(col);
}
