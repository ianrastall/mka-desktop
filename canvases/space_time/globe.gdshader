shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// Worlds as wire globes, and the rings of some of them.
uniform float voice = 0.0;
uniform float level = 1.0;
uniform float turning = 0.0;
uniform bool flat_ring = false;
varying float haze;
varying vec4 c;
float lines(float x, float n, float wide) { float u = x * n, px = clamp(fwidth(u), 1e-5, 0.4), w = max(wide, px * 1.2); return smoothstep(w * 0.5 + px * 0.7, w * 0.5 - px * 0.2, abs(fract(u - 0.5) - 0.5)) * min(1.0, wide / w + 0.3); }
void vertex() {
	c = COLOR;
	haze = exp(-pow(distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD) / 150.0, 2.0));
}
void fragment() {
	float on, around = UV.x + turning * (0.4 + c.a);
	if (flat_ring) on = lines(UV.y, 5.0, 0.12) + lines(UV.x, 24.0, 0.05) * 0.4;
	else {
		on = max(lines(around, 14.0, 0.05), lines(UV.y, 8.0, 0.06));
		on = on * (FRONT_FACING ? 1.0 : 0.35) + pow(clamp(1.0 - abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 2.5) * 0.5 + 0.05;
	}
	ALBEDO = c.rgb * clamp(on, 0.0, 2.0) * haze * (0.22 + 0.33 * level + voice * 0.9);
}
