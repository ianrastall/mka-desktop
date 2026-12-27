shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// The music on the ground along our way: see music_way.gd. A strip that lies on space-time and bends with it.
#include "ground.gdshaderinc"
uniform sampler2D path : filter_linear, repeat_disable;
uniform sampler2D fire_lines : filter_linear, repeat_disable;     // The bass,
uniform float fire_full = 1.5;   // and what its brightest stands for.
uniform sampler2D rise_lines : filter_linear, repeat_disable;     // What lifts the ground.
uniform float rise_full = 51.0;
uniform sampler2D near_lines : filter_nearest, repeat_disable;     // The squares: kind, strength, how much later than its row it strikes.
uniform sampler2D high_lines : filter_nearest, repeat_disable;
uniform vec3 kinds[5];
uniform vec3 line_color;
uniform vec3 glow_color;
uniform vec2 us;
uniform float now = 0.0;         // The beat we are at, from the first line of the textures on,
uniform float kept = 16.0;       // which hold so many.
uniform float beat_long = 0.5;
uniform float lanes = 32.0;
uniform float half_wide = 4000.0;
uniform float tall = 26.0;       // Units for each of the measure in which the lifting was written.
uniform float level = 1.0;
varying float beat;              // Which beat of the music a place holds.
varying float side;
varying float ahead;             // 0 at us, 1 at the end.

void vertex() {
	float n = float(textureSize(path, 0).x), u = (VERTEX.x * (n - 1.0) + 0.5) / n;
	vec4 p = texture(path, vec2(u, 0.25)), q = texture(path, vec2(u, 0.75));
	ahead = VERTEX.x;
	side = VERTEX.z;
	beat = q.z;
	vec2 e = p.xy + normalize(p.zw) * side * half_wide, steep;
	float y = slope_at(e, steep), down = 0.0;
	for (int i = 0; i < well_count; i++) down += well(us + e - wells[i].xy, wells[i].w).x * wells[i].z;
	y = mix(y - down, q.x, q.y);
	float lift = texture(rise_lines, vec2(side * 0.5 + 0.5, min(beat, now) / kept)).r * rise_full * smoothstep(2.0, 0.0, beat - now) * step(0.0, beat);
	y += lift * tall * smoothstep(0.02, 0.22, ahead) + 12.0;
	vec3 world = (MODEL_MATRIX * vec4(e.x, y, e.y, 1.0)).xyz;
	world = mix(world, CAMERA_POSITION_WORLD, 0.012);      // A little before the ground it lies on, seen from us in the same place.
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}
float line(float x, float cell, float wide) {
	float px = fwidth(x) / cell, d = abs(fract(x / cell - 0.5) - 0.5), w = wide / cell;
	float on = smoothstep(w * 0.5 + px * 0.75, w * 0.5 - px * 0.25, d) * min(1.0, (w + 0.25 * px) / max(px, w));
	return mix(on, w, smoothstep(0.35, 1.0, px));
}
vec3 squares(sampler2D lit) {
	vec2 q = vec2((side * 0.5 + 0.5) * lanes, beat * 4.0), id = floor(q), f = fract(q);
	if (q.x < 0.0 || q.x >= lanes || q.y < 0.0) return vec3(0.0);
	vec4 light = texelFetch(lit, ivec2(id), 0);
	if (light.g <= 0.0) return vec3(0.0);
	float since = (now - (id.y + light.b) * 0.25) * beat_long;
	if (since < 0.0) return vec3(0.0);
	vec2 px = max(vec2(fwidth(q.x), fwidth(q.y)), 1e-4), m = min(f, 1.0 - f), wide = vec2(0.09, 0.07), edge = smoothstep(wide, wide + px, m);
	float gap = mix(edge.x * edge.y, 0.66, smoothstep(0.3, 1.0, max(px.x, px.y)));
	float rim = 1.0 - smoothstep(0.0, 0.14, min(m.x, m.y) - 0.07);
	return mix(kinds[int(light.r + 0.5)], vec3(1.0), 0.35 * exp(-since * 9.0)) * light.g * light.g * gap * (0.75 + 1.3 * exp(-since * 7.0)) * (0.7 + 0.9 * rim);
}
void fragment() {
	float there = smoothstep(0.02, 0.30, ahead);            // It dims on its way to us.
	float to_come = beat > now ? exp(-(beat - now) * 0.9) * 0.35 : 1.0;
	float edge = smoothstep(1.0, 0.90, abs(side));
	float struck = beat > now ? 0.0 : exp(-(now - floor(beat + 0.02)) * beat_long * 5.0) * step(abs(beat - floor(beat + 0.5)), 0.06);
	float beats = line(beat, 1.0, 0.030), bars = line(beat, 4.0, 0.060);
	vec3 c = line_color * (beats * (0.6 + 2.2 * struck) + bars * 0.8) * edge * to_come;
	c += line_color * line(side, 0.25, 0.006) * edge * to_come * 0.35;
	float fire = beat > now || beat < 0.0 ? 0.0 : texture(fire_lines, vec2(side * 0.5 + 0.5, beat / kept)).r * fire_full;
	c += glow_color * min(pow(fire, 1.8) * 4.6, 3.4);
	c += (squares(near_lines) + squares(high_lines) * 1.2) * 1.5;
	ALBEDO = c * there * level * smoothstep(1.0, 0.86, ahead);
}
