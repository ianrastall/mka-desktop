shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// The cosmic string, which shakes and lights where a note is being played.
uniform vec4 plucks[12];          // z, strength, seconds since, color 0 to 1
uniform int pluck_count = 0;
uniform float level = 1.0;
uniform float sheath = 0.0;
varying float lit;
varying float tone;
varying float haze;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; lit = 0.0; tone = 0.0;
	for (int i = 0; i < pluck_count; i++) {
		float d = w.z - plucks[i].x, k = plucks[i].y * exp(-d * d / 160.0); lit += k; tone = max(tone, k * plucks[i].w);
		VERTEX.y += k * 0.5 * sin(d * 0.9) * cos(plucks[i].z * 42.0);
	}
	haze = exp(-pow(distance(w, CAMERA_POSITION_WORLD) / 150.0, 2.0));
}
void fragment() {
	float side = clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0);
	vec3 c = mix(vec3(0.5, 0.85, 1.0), mix(vec3(1.0, 0.55, 0.15), vec3(1.0, 0.95, 0.6), tone), clamp(lit, 0.0, 1.0));
	ALBEDO = c * (sheath > 0.5 ? pow(side, 3.0) * (0.10 + 0.35 * lit) : 0.9 + 1.8 * lit) * haze * (0.5 + 0.5 * level);
}
