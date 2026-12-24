shader_type spatial;
// A man who stands on a moon, far off, smiles and waves. Drawn as a flat figure that turns to us round his own height.
// UV runs from his feet (1) to over his raised hand (0); he is 1 tall without it.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float time = 0.0;
uniform float level = 1.0;
uniform float from_side = 0.0;        // Where the light comes from: -1 from his right, 1 from his left, as we see him.

float bone(vec2 p, vec2 a, vec2 b, float r, float s) {      // From a to b, r thick at the one end and s at the other.
	vec2 q = p - a, w = b - a;
	float h = clamp(dot(q, w) / dot(w, w), 0.0, 1.0);
	return length(q - w * h) - mix(r, s, h);
}
float egg(vec2 p, vec2 r) {
	float k = length(p / r);
	return k * (k - 1.0) / max(length(p / (r * r)), 1e-4);
}
float inside(float d, float px) {
	return clamp(0.5 - d / px, 0.0, 1.0);
}
void fragment() {
	vec2 p = vec2((UV.x - 0.5) * 1.3, (1.0 - UV.y) * 1.3 - 0.02);
	float px = max(fwidth(p.x), fwidth(p.y)) * 1.1;
	float lean = 0.006 * sin(time * 0.9);                   // He shifts his weight a little.
	p.x -= lean * p.y;
	float legs = min(bone(p, vec2(-0.045, 0.49), vec2(-0.062, 0.27), 0.052, 0.038), bone(p, vec2(-0.062, 0.27), vec2(-0.072, 0.05), 0.037, 0.026));
	legs = min(legs, min(bone(p, vec2(0.045, 0.49), vec2(0.058, 0.27), 0.052, 0.038), bone(p, vec2(0.058, 0.27), vec2(0.076, 0.05), 0.037, 0.026)));
	float shoes = min(bone(p, vec2(-0.072, 0.022), vec2(-0.105, 0.016), 0.024, 0.017), bone(p, vec2(0.076, 0.022), vec2(0.112, 0.016), 0.024, 0.017));
	float shirt = min(bone(p, vec2(0.0, 0.52), vec2(0.0, 0.72), 0.080, 0.092), bone(p, vec2(-0.075, 0.775), vec2(0.075, 0.775), 0.040, 0.040));
	float swing = 0.10 + 0.38 * sin(time * 6.2);            // The forearm goes to and fro, from the elbow.
	vec2 elbow = vec2(0.215, 0.80), hand = elbow + 0.165 * vec2(sin(swing), cos(swing));
	vec2 rest = vec2(-0.155, 0.615), low = vec2(-0.150, 0.455);
	shirt = min(shirt, min(bone(p, vec2(0.095, 0.775), mix(vec2(0.095, 0.775), elbow, 0.55), 0.036, 0.032), bone(p, vec2(-0.095, 0.775), mix(vec2(-0.095, 0.775), rest, 0.55), 0.036, 0.032)));
	float skin = min(min(bone(p, vec2(0.095, 0.775), elbow, 0.026, 0.024), bone(p, elbow, hand, 0.024, 0.018)), min(bone(p, vec2(-0.095, 0.775), rest, 0.026, 0.024), bone(p, rest, low, 0.024, 0.018)));
	vec2 out_way = normalize(hand - elbow);
	skin = min(skin, min(bone(p, hand, hand + out_way * 0.045, 0.024, 0.020), bone(p, low, low + vec2(0.004, -0.045), 0.022, 0.016)));
	skin = min(skin, bone(p, vec2(0.0, 0.78), vec2(0.0, 0.86), 0.030, 0.028));
	vec2 face = p - vec2(0.0, 0.915);
	float head = egg(face, vec2(0.056, 0.076));
	float hair = max(egg(face - vec2(0.0, 0.012), vec2(0.062, 0.078)), 0.022 - face.y + 0.35 * abs(face.x));
	vec3 c = vec3(0.10, 0.13, 0.20);                        // Jeans.
	float deep = legs;
	c = mix(c, vec3(0.05, 0.045, 0.04), inside(shoes, px));
	c = mix(c, vec3(0.62, 0.42, 0.32), inside(min(skin, head), px));
	c = mix(c, vec3(0.36, 0.37, 0.38), inside(shirt, px));
	c = mix(c, vec3(0.62, 0.42, 0.32), inside(min(head, bone(p, vec2(0.0, 0.80), vec2(0.0, 0.86), 0.028, 0.028)), px));
	c = mix(c, vec3(0.06, 0.045, 0.035), inside(hair, px));
	c = mix(c, vec3(0.05), inside(min(length(face - vec2(-0.021, 0.006)), length(face - vec2(0.021, 0.006))) - 0.0065, px));
	float smile = max(abs(length(face - vec2(0.0, -0.012)) - 0.026) - 0.006, face.y + 0.024);
	c = mix(c, vec3(0.80, 0.76, 0.72), inside(smile, px));
	float d = min(min(min(legs, shoes), min(shirt, skin)), min(head, hair));
	// The Sun lights him from one side, as it does the ground.
	float lit = mix(1.0, clamp(0.55 + p.x * from_side * 7.0, 0.12, 1.0), min(abs(from_side) * 1.3, 1.0));
	ALBEDO = c * lit * level;
	ALPHA = inside(d, px);
}
