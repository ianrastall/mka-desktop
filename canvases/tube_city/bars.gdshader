shader_type canvas_item;
// The frequency bars along the bottom, 60% opaque, as in the Rush video. The rectangle is the lower half of the picture.
uniform sampler2D heights : filter_nearest, repeat_disable;       // One dot for each bar.
uniform float shown = 1.0;                                        // Less while the picture comes up from black.

void fragment() {
	vec2 size = 1.0 / fwidth(UV);
	float many = float(textureSize(heights, 0).x);
	float x = UV.x * many;
	float high = texelFetch(heights, ivec2(int(x), 0), 0).r;
	float gap = max(1.0, round(size.x / 384.0)) * many / size.x;      // Dark between two bars.
	COLOR = vec4(1.0, 1.0, 1.0, 0.6 * shown * step(1.0 - UV.y, high) * step(gap, fract(x)));
}
