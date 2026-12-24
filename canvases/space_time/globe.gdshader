shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// Small bodies as wire globes.
uniform float voice = 0.0;
uniform float level = 1.0;
uniform float turning = 0.0;
uniform float now = 0.0;
uniform float cues[5];             // Kick, snare, low notes, high notes, voice: each body listens to one of them.
varying flat int mine;
varying float haze;
varying vec4 c;
float lines(float x, float n, float wide) { float u = x * n, px = clamp(fwidth(u), 1e-5, 0.4), w = max(wide, px * 1.2); return smoothstep(w * 0.5 + px * 0.7, w * 0.5 - px * 0.2, abs(fract(u - 0.5) - 0.5)) * min(1.0, wide / w + 0.3); }
void vertex() {
	c = COLOR;
	mine = INSTANCE_ID % 5;
	// Where it has gone since, or will come from: INSTANCE_CUSTOM holds when we pass it, and its speed.
	vec3 w = (MODEL_MATRIX * vec4(VERTEX * (1.0 + 0.45 * cues[mine]), 1.0)).xyz + INSTANCE_CUSTOM.yzw * (now - INSTANCE_CUSTOM.x);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	float d = distance(w, CAMERA_POSITION_WORLD);
	haze = exp(-pow(d / 150.0, 2.0)) * smoothstep(3.0, 11.0, d);      // One that brushes past us does not fill the picture.
}
void fragment() {
	float on, around = UV.x + turning * (0.4 + c.a);
	on = max(lines(around, 14.0, 0.05), lines(UV.y, 8.0, 0.06));
	on = on * (FRONT_FACING ? 1.0 : 0.35) + pow(clamp(1.0 - abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 2.5) * 0.5 + 0.05;
	const vec3 TINT[5] = {vec3(0.35, 0.65, 1.0), vec3(1.0, 0.35, 0.65), vec3(1.0, 0.55, 0.15), vec3(0.35, 1.0, 0.8), vec3(1.0, 0.85, 0.55)};
	float cue = cues[mine];
	ALBEDO = mix(c.rgb, TINT[mine], min(1.0, cue * 1.2)) * clamp(on + cue * 0.12, 0.0, 1.6) * haze * (0.22 + 0.33 * level + cue * 0.55);
}
