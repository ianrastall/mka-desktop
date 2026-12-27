shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled, shadows_disabled;
// Rings of steel lattice where a chamber begins. They stand outside the lanes. Drawn from far to near, so that members thin out
// with distance instead of crawling.
#include "res://tube_city/city.gdshaderinc"

uniform vec4 rings[12];    // Far to near: how far ahead, whether a great one, whether it is there
varying vec2 at;           // Lane, share of the height
varying vec3 seen;
varying flat vec2 kind;    // Whether it is of the great tube, whether a great one

void vertex() {
	// VERTEX.z says which: the ring, and for each its six sides.
	int k = int(VERTEX.z + 0.5);
	vec4 ring = rings[k / 6];
	int face = k % 6;
	bool wide = face < 3;
	float deep = wide ? 150.0 : 175.0;
	face = face % 3;                                   // 0 the far lattice, 1 what joins them, 2 the near one
	float ahead = ring.x + (face == 0 ? deep : 0.0);
	float lane = VERTEX.x;
	float outer = wide ? HALL : BORE * (blossom(ahead, lane) + 0.27) - struck(ahead, lane);
	float tall = wide ? (ring.y > 0.5 ? 980.0 : 520.0) : BORE * 0.25;
	float r = face == 1 ? outer - tall : outer - tall * VERTEX.y;
	vec2 xy = r * radial(lane) + bend_at(ahead) - eye;
	at = vec2(lane, VERTEX.y);
	kind = vec2(float(wide), ring.y);
	VERTEX = ring.z > 0.5 ? vec3(xy, -(ahead + (face == 1 ? deep * VERTEX.y : 0.0))) : vec3(0.0);
	seen = VERTEX;
}

void fragment() {
	float d = length(seen);
	bool wide = kind.x > 0.5;
	float away = smoothstep(500.0, 2400.0, d);
	float lit_here = smoothstep(front * 0.86 - 120.0, front + 1.0, d);
	float P = mix(power_before, power_wall, lit_here);
	float sweep = away * swept(at.x);
	float wake = wake_at(d, away);
	Gains g = gains_at(wide ? power_outer + 0.9 * sweep + 0.5 * wake * (0.3 + power_outer) : P + 0.75 * sweep + wake * (0.35 + 0.65 * P));
	float s = (at.x + 0.5) * (wide ? 1.0 : 0.8);
	float h = at.y;
	vec2 aa = max(vec2(fwidth(s), fwidth(h)) * 0.75, vec2(0.0005));
	float zig = abs(fract(s) * 2.0 - 1.0);
	float diagonal = stripe(h - (0.07 + 0.86 * zig), (wide ? 0.052 : 0.046) * 1.25, aa.x * 2.0 + aa.y);
	float chords = max(stripe(h - 0.05, 0.055, aa.y), stripe(h - 0.95, 0.055, aa.y));
	float posts = stripe(repeat_d(s, 1.0), 0.035, aa.x);
	float body = max(chords, max(diagonal, 0.85 * posts));
	vec3 steel = (wide ? vec3(0.055, 0.062, 0.075) : vec3(0.115, 0.12, 0.13)) * (0.5 + 0.9 * g.amb) * (0.5 + 0.5 * chords + 0.45 * stripe(fract(h * 9.0) - 0.5, 0.08, aa.y * 9.0));
	vec3 lamp_color = mix(vec3(1.0, 0.78, 0.45), tone_(int(mod(abs(floor((at.x + 0.5) / 10.0)), 9.0))), 0.35);
	// Lamps at each node chase one way round the ring, four steps to a beat.
	float node = floor(s + 0.5);
	float chase = fract((node - 4.0 * phase) / 8.0);
	float lamp_dot = stripe(repeat_d(s, 1.0), wide ? 0.045 : 0.06, aa.x) * stripe(h - 0.95, 0.045, aa.y) * (1.0 + 2.5 * hit);
	float on = 0.35 + 1.6 * exp(-(1.0 - chase) * 3.5);
	vec3 col = steel + lamp_color * (lamp_dot * on * 2.2 + stripe(h - 0.985, 0.012, aa.y) * (0.30 + 0.35 * kind.y)) * (0.10 + 0.90 * g.lamp);
	col = mix(col, g.fog, wide ? smoothstep(5000.0, 23000.0, d) * 0.8 : smoothstep(3000.0, 19300.0, d));
	col += edge_at(d) * vec3(0.9, 0.66, 0.36) + shot_at(d) * 0.75 + 0.10 * sweep * vec3(0.45, 0.75, 1.0);
	ALBEDO = finish(col);
	ALPHA = sat(body + lamp_dot) * (1.0 - smoothstep(17000.0, 23000.0, d)) * smoothstep(20.0, 160.0, d);
}
