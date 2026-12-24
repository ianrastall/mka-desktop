shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// A comet: its head at UV.y = 0, and its tail blown away from the Sun.
uniform float level = 1.0;
uniform float turning = 0.0;
uniform vec2 fade = vec2(5.0, 16.0);       // It is gone before it comes this near, so that it never fills the picture.
varying vec4 c;
varying flat float only_head;      // 1 for the head, which faces us; the tail is another strip.
varying float haze;
void vertex() {
	c = COLOR; only_head = INSTANCE_CUSTOM.x;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = distance(w, CAMERA_POSITION_WORLD);
	haze = exp(-pow(d / 190.0, 2.0)) * smoothstep(fade.x, fade.y, d);
}
void fragment() {
	float x = UV.x * 2.0 - 1.0, y = clamp(UV.y, 0.0, 1.0), wide = 0.10 + 0.75 * sqrt(y);
	float across = x / wide;
	float streaks = 0.65 + 0.35 * sin(across * 17.0 + sin(y * 6.0 - turning * 9.0) * 1.3);
	float on = exp(-across * across * 2.2) * pow(1.0 - y, 1.7) * smoothstep(0.0, 0.03, y) * streaks * 0.5 + exp(-across * across * 60.0) * pow(1.0 - y, 2.5) * 0.7;
	vec3 color = mix(vec3(1.0, 0.93, 0.8), c.rgb, smoothstep(0.0, 0.25, y));
	if (only_head > 0.5) {
		vec2 head = vec2(x, y * 2.0 - 1.0);
		float r = length(head), point = exp(-r * r * 40.0);
		on = (point * 1.8 + exp(-r * 5.0) * 0.6) * smoothstep(1.0, 0.6, r);
		color = mix(c.rgb, vec3(1.0, 0.95, 0.88), point);
	}
	ALBEDO = color * on * haze * c.a * clamp(level * 1.5, 0.0, 1.0);
}
