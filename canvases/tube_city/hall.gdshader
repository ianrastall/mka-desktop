shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
// The great tube round ours, seen where ours stands open. What sounds high in the music lights it.
#include "res://tube_city/city.gdshaderinc"

uniform float first;       // Where the mesh begins, from us.
varying vec2 at;           // Meters round it, meters ahead
varying vec3 seen;

void vertex() {
	float lane = VERTEX.x;
	float ahead = VERTEX.y + first;
	at = vec2(lane * HALL * PITCH, ahead);
	VERTEX = vec3(HALL * radial(lane) + bend_at(ahead) - eye, -ahead);
	seen = VERTEX;
}

void fragment() {
	float d = length(seen);
	float away = smoothstep(500.0, 2400.0, d);
	float sweep = away * swept(at.x / (HALL * PITCH));
	Gains g = gains_at(power_outer + 0.9 * sweep + 0.5 * wake_at(d, away) * (0.3 + power_outer));
	vec2 v = at;
	float aa = max(0.04, fwidth(v.x) + max(fwidth(v.y), smear)) * 0.4;
	vec3 brass = vec3(0.76, 0.47, 0.205);
	vec3 glow = vec3(1.0, 0.76, 0.39);
	vec3 col = vec3(0.13, 0.101, 0.093);
	float x = abs(repeat_d(v.x, 141.37167));
	vec4 mk;
	vec4 mg;
	marks_at(v.y, mk, mg);
	float y = abs(mk.x);
	float fixed_ = v.y + ripple_at;
	float stone = stripe(repeat_d(v.x + fract(floor(fixed_ / 6.0) * 0.5) * 12.0, 12.0), 0.16, aa) + stripe(repeat_d(fixed_, 6.0), 0.14, aa);
	col *= 1.0 - 0.35 * stone;
	col += vec3(0.15, 0.103, 0.056) * exp(-x * 0.07 - y * 0.07);
	col *= 1.0 - 0.68 * stripe(x, 3.0, aa);
	col += brass * 0.65 * stripe(x - 3.0, 0.5, aa);
	col += brass * 0.46 * stripe(y, 1.2, aa);
	float lights = stripe(x - 10.0, 2.0, aa) * stripe(y, 9.0, aa);
	col += glow * (lights * 1.9 + 0.5 * exp(-abs(x - 10.0) * 0.2 - y * 0.09));
	float band = abs(mk.w);
	col *= 1.0 - 0.7 * stripe(band, 40.0, aa);
	col += vec3(0.26, 0.55, 0.8) * stripe(band - 32.0, 3.0, aa);
	col += glow * stripe(band - 12.0, 7.0, aa) * stripe(x, 40.0, aa);
	float count = count_part + v.y / BEAT;
	float panel = noise2(vec2(floor(v.x / 282.743), mod(floor(count) + count_whole, 4096.0)));
	float wash = exp(-max(0.0, mg.y - abs(mk.y)) * 0.0011);
	col += (vec3(0.085, 0.135, 0.19) * (0.55 + 0.45 * panel) + vec3(0.10, 0.19, 0.27) * wash) * (1.0 - 0.6 * stripe(x, 9.0, aa)) * (1.0 - 0.6 * stripe(y, 7.0, aa));
	col += vec3(1.0, 0.74, 0.40) * 0.9 * stripe(x - 60.0, 5.0, aa) * stripe(repeat_d(count * BEAT, 0.25 * BEAT), 16.0, aa);
	col += glow * max(0.0, g.ring - 1.0) * (1.1 * stripe(y, 7.0, aa + 3.0) + 0.25 * exp(-y * 0.02));
	col = mix(col * mix(0.35, 1.0, g.amb), g.fog, smoothstep(1900.0, 21700.0, d) * 0.45);
	col += edge_at(d) * (vec3(0.95, 0.62, 0.28) * 0.75 + col * 1.6);
	col += shot_at(d) * 0.22 * (0.30 + 2.2 * col) + sweep * 0.05 * vec3(0.45, 0.75, 1.0);
	ALBEDO = finish(col);
}
