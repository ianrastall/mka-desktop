// The lit squares: the sound, on the way before us. A row lights up well ahead of us, at the moment it is heard, and we ride
// towards it; it goes out before we reach it. Further off, what is to come glows faintly. For the sheet and the rings of Saturn.
uniform sampler2D sound : filter_nearest, repeat_disable;   // A column for each lane, a line for each row: first the PAST rows already heard, then those to come.
uniform vec2 us;                 // Where we are, on the sheet,
uniform vec2 way;                // which way we go,
uniform float bend = 0.0;        // and how our way bends: one over the radius, positive to the left.
uniform float slot = 0.0;        // The moment, counted in rows.
uniform float lane = 90.0;       // How wide a square is,
uniform float row = 95.0;        // and how long. Rows times the rows a second is how fast they come.
uniform float reach = 4200.0;    // Where they have faded.
uniform float ahead = 1400.0;    // How far before us a row lights up.
uniform vec3 color_low;
uniform vec3 color_high;
uniform float over = 14.0;       // How high we are over them. Right under us they would fill half the picture and flash by.
uniform float squares = 1.0;     // How bright they are.
const float ROWS = 64.0;
const float PAST = 26.0;

// Along the way we go and across it, for a place on the sheet. It follows the bend.
vec2 on_way(vec2 at) {
	vec2 e = at - us;
	float a = dot(e, way), c = dot(e, vec2(way.y, -way.x)), k = bend;
	float ka = k * a, kc = 1.0 - k * c;
	float across = (2.0 * c - k * (a * a + c * c)) / (1.0 + sqrt(ka * ka + kc * kc));
	float along = abs(ka) < 0.001 ? a : atan(ka, kc) / k;
	return vec2(along, across);
}
vec3 lights(vec2 at) {
	vec2 w = on_way(at);
	if (w.x < -row || w.x > reach * 1.2) return vec3(0.0);
	vec2 q = vec2(slot + (w.x - ahead) / row, w.y / lane + 8.0), id = floor(q), f = fract(q);
	vec2 px = max(vec2(length(vec2(dFdx(w.x), dFdy(w.x))) / row, length(vec2(dFdx(w.y), dFdy(w.y))) / lane), 1e-4);
	float back = id.x - floor(slot) + PAST;
	if (back < 0.0 || back >= ROWS) return vec3(0.0);
	bool inside = id.y >= 0.0 && id.y < 16.0;
	float big = texelFetch(sound, ivec2(16, int(back)), 0).r * smoothstep(34.0, 20.0, abs(q.y - 8.0));
	float v = max(inside ? texelFetch(sound, ivec2(int(id.y), int(back)), 0).r : 0.0, big);
	if (v < 0.02) return vec3(0.0);
	// All that is lit before us beats with what sounds now in its lane, so that a hit is seen at once and not only far off.
	int here = inside ? int(id.y) : 16;
	float beat = mix(texelFetch(sound, ivec2(here, int(PAST) - 1), 0).r, texelFetch(sound, ivec2(here, int(PAST)), 0).r, smoothstep(0.0, 0.35, fract(slot)));
	vec2 m = min(f, 1.0 - f);
	vec2 edge = smoothstep(vec2(0.05), vec2(0.05) + px, m);
	float gap = mix(edge.x * edge.y, 0.81, smoothstep(0.25, 0.8, max(px.x, px.y)));
	float rim = 1.0 - smoothstep(0.05, 0.16, min(m.x, m.y));
	float to_come = id.x - slot;             // In rows: 0 when we hear it, less than that afterwards.
	float lit = to_come > 0.0 ? 0.05 + 0.10 * exp(-to_come / 10.0) : 0.0;
	lit = mix(lit, 0.85 + 1.35 * exp(min(to_come, 0.0) / 3.0), smoothstep(0.9, 0.0, to_come));
	lit *= to_come > 0.0 ? 1.0 : 0.28 + 2.0 * beat * beat;
	// Right under us they would fill half the picture and flash by, so they are gone before that.
	float low = smoothstep(0.07, 0.30, w.x / ahead) * smoothstep(1.4, 4.0, w.x / max(over, 1.0));
	float fade = lit * exp(-pow(max(w.x, 0.0) / reach, 2.0) * 2.0) * mix(low, smoothstep(0.15, 0.55, w.x / ahead), smoothstep(300.0, 1200.0, over));
	vec3 c = mix(color_low, color_high, smoothstep(0.1, 0.75, abs(floor(q.y) - 7.5) / 8.0));
	return (c * (0.35 + 0.55 * rim) + c * c * v * v * 0.9) * v * v * gap * fade * squares;
}
