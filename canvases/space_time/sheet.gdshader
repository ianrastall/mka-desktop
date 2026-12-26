shader_type spatial;
render_mode unshaded, cull_disabled, blend_premul_alpha, depth_draw_always, shadows_disabled, fog_disabled;
// Space-time, pressed down by everything that has mass.
#include "beats.gdshaderinc"
#include "ground.gdshaderinc"
uniform float solid = 0.5;       // How much of the floor there is: stars and worlds show through the rest. The lines stay whole.
                                 // The mesh goes from the middle outwards and writes its depth, so that only its nearest fold is seen.
uniform vec2 smear = vec2(0.0);  // How far we move while one picture is taken.
uniform vec3 line_now;           // The color of this part of the song,
uniform vec3 line_before;        // of the one before,
uniform float spread = 1e9;      // and how far from us it has come.
uniform float level = 1.0;
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);
uniform vec4 ripple;             // Where we landed, seconds since, how strong
varying vec2 at;
varying vec3 normal;
varying float high;
varying float pit;               // How deep in a well a place is: 0 outside, about 1 at the bottom.
varying float deep;

void vertex() {
	vec2 e = VERTEX.xz;
	at = e + us;
	vec2 steep;
	float y = slope_at(e, steep);
	pit = 0.0;
	deep = 0.0;
	for (int i = 0; i < well_count; i++) {
		vec3 w = well(at - wells[i].xy, wells[i].w) * wells[i].z;
		y -= w.x;
		deep += w.x;
		if (wells[i].w > 0.0) pit = max(pit, w.x / max(wells[i].z, 1.0));
		steep -= w.yz;
	}
	VERTEX.y = y;
	high = y;
	normal = normalize(vec3(-steep.x, 1.0, -steep.y));
}
float lines(vec2 p, float cell, float wide) {
	vec2 px = max(fwidth(p), smear) / cell, d = abs(fract(p / cell - 0.5) - 0.5), w = vec2(wide / cell);
	vec2 on = smoothstep(w * 0.5 + px * 0.75, w * 0.5 - px * 0.25, d) * min(vec2(1.0), (w + 0.25 * px) / max(px, w));
	on = mix(on, w * 1.0, smoothstep(0.35, 1.0, px));
	return max(on.x, on.y);
}
void fragment() {
	vec3 n = normalize(normal);
	float far = length(at - us);
	vec3 mine = mix(line_before, line_now, smoothstep(spread, spread - 2700.0, far));
	float away = exp(-far / 42000.0);
	float grid = lines(at, 120.0, 1.8) * 0.60 * exp(-far / 5000.0) + lines(at, 960.0, 9.0) * 0.55 * exp(-far / 21000.0) * smoothstep(40.0, 600.0, far) + lines(at, 7680.0, 42.0) * 0.8 * smoothstep(300.0, 3000.0, far);
	float day = max(dot(n, normalize(to_sun)), 0.0);
	vec3 c = vec3(0.010, 0.013, 0.020) + vec3(0.030, 0.032, 0.040) * day * day;
	float floor_ = solid * smoothstep(45000.0, 5000.0, far);      // Far off only its lines are left, or its edge would cut through the sky.
	c *= (0.35 + 0.65 * away) * floor_ / solid;
	c += mine * grid * away * 0.42 * level;
	// Lines of the same depth, as on a map. They stand still, so they come towards us.
	float step_ = 520.0, px = max(fwidth(deep) / step_, 1e-4), off = abs(fract(deep / step_ - 0.5) - 0.5), wide = max(0.035, px * 1.2);
	float contour = smoothstep(wide * 0.5 + px * 0.7, wide * 0.5 - px * 0.2, off) * min(1.0, 0.035 / wide + 0.12) * smoothstep(1.4, 0.5, px);
	c += mine * 0.20 * smoothstep(0.03, 0.12, pit) * contour * away * level;
	float ring = distance(at, ripple.xy) - ripple.z * 7500.0;      // Where we landed, a wave runs out.
	c += mine * grid * 3.0 * exp(-ring * ring / 250000.0) * ripple.w * exp(-ripple.z * 1.6) * smoothstep(300.0, 2700.0, far);
	// The beats, in the lines near our way: the kick in the great ones before us, the snare and the rest in the fine ones, further out.
	vec2 w = on_way(at);
	vec3 lit = vec3(0.0);
	if (struck > 0.0 && w.x > 0.0 && w.x < reach) {
		vec3 hit = beats_at(w);
		float side = abs(w.y), great = lines(at, 960.0, 20.0), fine = lines(at, 120.0, 3.0);
		lit = mine * great * hit.r * 3.4 * exp(-side * side / 1.6e7);
		lit += mix(mine, vec3(1.0), 0.45) * (great * 0.9 + fine * 0.7) * hit.g * 1.5 * exp(-side * side / 5.0e7);
		lit += mix(mine, vec3(1.0), 0.25) * fine * hit.b * 0.8 * exp(-side * side / 1.0e7);
	}
	ALBEDO = c * solid + lit * struck * level;
	ALPHA = floor_;
}
