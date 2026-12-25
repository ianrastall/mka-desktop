shader_type spatial;
render_mode unshaded, cull_disabled, blend_premul_alpha, depth_draw_always, shadows_disabled, fog_disabled;
// Space-time as a theremin. It scrolls towards us, a line for every beat. A row of it takes its shape and its lights at its own moment, when it is
// `ahead` of us, and brings them along: the bass has pressed it down where its pitch is, a gliding or a held tone has lifted it, squares have lit up.
// VERTEX.x is across, VERTEX.z how far before us. The mesh begins near us and writes its depth, so that only the nearest fold is seen.
// Everything is counted in beats, from the first line of the textures on, which hold `kept` beats.
uniform sampler2D shape : filter_linear, repeat_disable;        // How deep, how high, and the shining line.
uniform sampler2D near_lights : filter_nearest, repeat_disable; // A line for each sixteenth, a place for each lane: kind, strength, how much later than its row it strikes, or earlier.
uniform sampler2D high_lights : filter_nearest, repeat_disable;
uniform vec3 kinds[5];           // The color of each kind.
uniform float now = 0.0;
uniform float kept = 13.0;
uniform float beat_long = 0.5;   // Seconds.
uniform float ahead = 320.0;     // Where a row's moment comes.
uniform float ahead_high = 520.0;// The same for the high notes: they are further out.
uniform float long_ = 64.0;      // From one beat's line to the next.
uniform float lane = 12.0;
uniform float lanes = 32.0;
uniform float sharp = 1.6;       // How narrow the shining line is.
uniform float shine = 3.4;
uniform float heard = 1.0;       // How loud it is now.
uniform float level = 1.0;
uniform vec3 line_color = vec3(0.16, 0.42, 0.72);
uniform vec3 bass_color = vec3(0.28, 0.36, 1.0);
uniform vec3 glide_color = vec3(1.0, 0.62, 0.20);
varying vec2 at;                 // Across, and along: at.y counts from us.
varying float rise;

vec4 shape_at(vec2 p) {
	float t = min(now + (p.y - ahead) / long_, now);      // What is further off than its moment moves with the sound of now, and flattens out.
	vec2 uv = vec2(p.x / (lane * lanes) + 0.5, t / kept);
	if (uv.y < 0.0) return vec4(0.0);                       // Beyond the lanes it goes on as at their edge.
	return texture(shape, uv) * smoothstep(110.0, 0.0, p.y - ahead);
}
void vertex() {
	at = vec2(VERTEX.x, VERTEX.z);
	vec4 s = shape_at(at);
	float calm = smoothstep(10.0, 120.0, at.y);              // Right under us it lies flat, or it would come up into our eyes.
	rise = (s.g - s.r) * calm;
	VERTEX = vec3(VERTEX.x, rise, -VERTEX.z);
}
float line(float x, float cell, float wide) {
	float px = fwidth(x) / cell, d = abs(fract(x / cell - 0.5) - 0.5), w = wide / cell;
	float on = smoothstep(w * 0.5 + px * 0.75, w * 0.5 - px * 0.25, d) * min(1.0, (w + 0.25 * px) / max(px, w));
	return mix(on, w, smoothstep(0.35, 1.0, px));
}
vec3 squares(sampler2D lit, float front, float gone_at) {
	vec2 q = vec2(at.x / lane + lanes * 0.5, (now + (at.y - front) / long_) * 4.0), id = floor(q), f = fract(q);
	if (q.x < 0.0 || q.x >= lanes || q.y < 0.0) return vec3(0.0);
	vec4 light = texelFetch(lit, ivec2(id), 0);
	if (light.g <= 0.0) return vec3(0.0);
	float since = (now - (id.y + light.b) * 0.25) * beat_long;        // Seconds since it struck.
	if (since < 0.0) return vec3(0.0);
	vec2 px = max(vec2(fwidth(q.x), fwidth(q.y)), 1e-4), m = min(f, 1.0 - f), wide = vec2(0.09, 0.10), edge = smoothstep(wide, wide + px, m);
	float gap = mix(edge.x * edge.y, 0.66, smoothstep(0.3, 1.0, max(px.x, px.y)));
	float rim = 1.0 - smoothstep(0.0, 0.14, min(m.x, m.y) - 0.09);
	float bright = 0.75 + 1.1 * exp(-since * 7.0);                  // It strikes, holds, and dims on the way to us.
	bright *= smoothstep(gone_at, front * 0.7, at.y);
	return mix(kinds[int(light.r + 0.5)], vec3(1.0), 0.35 * exp(-since * 9.0)) * light.g * light.g * gap * bright * (0.75 + 0.95 * rim);
}
void fragment() {
	float far = length(at), away = exp(-far / 900.0);
	float along = at.y - ahead + now * long_;                        // It scrolls: this counts from the first line on.
	vec4 s = shape_at(at);
	float near = smoothstep(20.0, 190.0, at.y);
	float beats = line(along, long_, 0.9), bars = line(along, long_ * 4.0, 2.2), side = line(at.x, lane * 4.0, 0.8), fine = max(line(at.x, lane, 0.35), line(along, long_ * 0.25, 0.35));
	float grid = beats * 0.75 + bars * 1.0 + side * 0.55 + fine * 0.30 * exp(-far / 260.0);
	float bent = clamp(abs(rise) / 22.0, 0.0, 1.0);
	vec3 mine = mix(line_color, rise > 0.0 ? glide_color : bass_color, bent * 0.75);
	vec3 c = mine * grid * away * (0.14 + 0.50 * heard + 1.5 * bent) * mix(0.30, 1.0, near);
	c += mix(glide_color, vec3(1.0), 0.25 * s.b * step(2.0, sharp)) * min(pow(max(s.b, 0.0), sharp) * shine, 3.4) * smoothstep(20.0, 150.0, at.y);
	c += squares(near_lights, ahead, 40.0) + squares(high_lights, ahead_high, 160.0) * 1.3;
	float floor_ = 0.62 * exp(-far / 700.0) * min(level * 1.5, 1.0);
	ALBEDO = c * level + vec3(0.006, 0.009, 0.016) * floor_;
	ALPHA = floor_;
}
