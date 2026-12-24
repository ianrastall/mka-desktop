shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// The cosmic string, which shakes and lights where a note is being played.
uniform vec4 plucks[12];          // z, strength, seconds since, color 0 to 1
uniform int pluck_count = 0;
uniform float level = 1.0;
uniform float sheath = 0.0;
uniform vec2 sun;
uniform float start = 1e6;
uniform vec2 ends;                // Where it begins and ends, along z. It thins out to nothing there.
varying float lit;
varying float tone;
varying float haze;
varying float whole;
// The Sun's own well, as in land.gd.
float well(float q) {
	float edge = max(0.0, 1.0 - q / 49.0);
	return (q < 1.0 ? 1.0 - q * (2.0 / 3.0 - 0.2 * q) : 8.0 / 15.0 / sqrt(q)) * edge * edge;
}
float fall_(vec2 p) {
	float r = distance(p, sun), x = 1.0 - r / start;
	return -start * (0.03 * x + 0.07 * pow(max(x, 0.0), 3.0)) - 82.0 * well(r * r / 1600.0);
}
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; lit = 0.0; tone = 0.0;
	for (int i = 0; i < pluck_count; i++) {
		float d = w.z - plucks[i].x, k = plucks[i].y * exp(-d * d / 160.0); lit += k; tone = max(tone, k * plucks[i].w);
		w.y += k * 0.35 * sin(d * 0.9) * cos(plucks[i].z * 42.0);
	}
	whole = smoothstep(0.0, 10.0, w.z - ends.x) * smoothstep(0.0, 14.0, ends.y - w.z);
	w.y += fall_(w.xz);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	haze = exp(-pow(distance(w, CAMERA_POSITION_WORLD) / 150.0, 2.0));
}
void fragment() {
	float side = clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0);
	vec3 c = mix(vec3(0.5, 0.85, 1.0), mix(vec3(1.0, 0.55, 0.15), vec3(1.0, 0.95, 0.6), tone), clamp(lit, 0.0, 1.0));
	ALBEDO = c * (sheath > 0.5 ? pow(side, 3.0) * (0.10 + 0.35 * lit) : 0.9 + 1.8 * lit) * haze * whole * (0.5 + 0.5 * level);
}
