shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// The Van Allen belts: two shells of the Earth's magnetic field where particles from the Sun are held.
// In the inner one protons drift west, in the outer one electrons drift east.
uniform float now = 0.0;
uniform float voice = 0.0;
uniform float level = 1.0;
varying float shell;
varying float haze;
void vertex() {
	shell = COLOR.r;
	float d = distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
	haze = exp(-pow(d / 170.0, 2.0)) * smoothstep(2.0, 14.0, d);
}
void fragment() {
	bool outer = shell > 0.5;
	float u = UV.x * (outer ? 36.0 : 24.0), px = clamp(fwidth(u), 1e-5, 0.4), wide = max(0.03, px * 1.2);
	float on = smoothstep(wide * 0.5 + px * 0.7, wide * 0.5 - px * 0.2, abs(fract(u - 0.5) - 0.5)) * min(1.0, 0.03 / wide + 0.3);
	// Each cloud swings from pole to pole along its line as it drifts round.
	float drift = fract(UV.x * 3.0 + now * (outer ? -0.05 : 0.03));
	float cloud = pow(0.5 + 0.5 * cos((drift - 0.5) * TAU), 3.0);
	float swing = exp(-pow((UV.y - 0.75 * sin(now * (outer ? 2.6 : 1.7) + floor(u + 0.5) * 2.4)) * 3.5, 2.0));
	float middle = 1.0 - UV.y * UV.y;
	vec3 color = outer ? vec3(0.30, 0.55, 1.0) : vec3(1.0, 0.45, 0.20);
	ALBEDO = color * haze * (on * (0.10 + 0.22 * cloud + 0.75 * swing) + 0.035 * cloud * middle) * (0.35 + 0.5 * level + voice * 0.4) * smoothstep(0.0, 0.3, level);
}
