shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
// Saturn's rings as they are, from a strip of color and thickness. ring.gdshader draws those of the other planets.
uniform sampler2D strip : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 to_sun = vec3(0.0, 0.0, 1.0);
uniform float turned = 0.0;
uniform float level = 1.0;
#include "noise.gdshaderinc"
#include "lights.gdshaderinc"
uniform float size = 1000.0;
uniform float through = 0.0;     // 1 when we fly through them and not over them: then they thin out before us.
varying vec2 world_at;
varying vec3 at;             // In radii of the planet.
varying vec3 sunwards;
varying vec3 eye;
varying float close;
void vertex() {
	at = VERTEX;
	mat4 back = inverse(MODEL_MATRIX);
	sunwards = normalize((back * vec4(to_sun, 0.0)).xyz);
	eye = (back * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	float d = distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	close = smoothstep(1.5, 9.0, d);
}
void fragment() {
	float r = length(at), x = (r - 1.178) / 1.152;
	// Right before us one band after another would go by like a flash: there they run into each other.
	float near = 1.0 - smoothstep(0.03, 0.35, distance(at, eye));
	vec4 ring = mix(texture(strip, vec2(x, 0.5)), textureLod(strip, vec2(x, 0.5), 8.0), near) * step(0.0, x) * step(x, 1.0);
	vec3 light = mix(vec3(dot(ring.rgb, vec3(0.34))) * vec3(1.06, 1.0, 0.90), ring.rgb, smoothstep(0.35, 0.8, ring.a)) * 1.05;      // Where they are thin the picture has no color.
	// Bright patches that show it going round.
	light *= 0.94 + 0.06 * sin((atan(at.x, at.z) - turned) * 24.0);
	// From the dark side only the light that comes through is seen.
	light *= eye.y * sunwards.y > 0.0 ? 1.0 : 0.25 + 0.5 * (1.0 - ring.a);
	// The shadow of the planet.
	float along = dot(at, sunwards), across = length(at - sunwards * along);
	light *= along < 0.0 ? smoothstep(0.97, 1.02, across) * 0.95 + 0.05 : 1.0;
	// Close by they are lumps of ice, thinned out into thousands of narrow rings.
	float px = fwidth(r);
	for (int i = 0; i < 4; i++) {
		float s = 260.0 * pow(4.3, float(i)), show = smoothstep(0.9, 0.2, px * s);
		light *= 1.0 + (noise(vec3(r * s, 3.0, float(i))) - 0.5) * 0.45 * show;
	}
	vec2 g = at.xz * size;
	for (int i = 0; i < 2; i++) {
		float s = i == 0 ? 0.045 : 0.21, wide = length(fwidth(g)) * s, show = smoothstep(0.8, 0.15, wide);
		light *= 1.0 + (noise(vec3(g * s, 1.0)) - 0.5) * 0.55 * show;
	}
	// Seen from further off they are a record: every groove has its tone, bass inside and high outside.
	int groove = int(clamp((r - 1.24) / 1.03, 0.0, 0.999) * 8.0);
	float tone = 0.0;
	for (int i = 0; i < 2; i++) {
		int l = i == 0 ? 7 - groove : 8 + groove;
		tone = max(tone, mix(texelFetch(sound, ivec2(l, int(PAST) - 1), 0).r, texelFetch(sound, ivec2(l, int(PAST)), 0).r, smoothstep(0.0, 0.5, fract(slot))));
	}
	light += (light * 1.2 + color_high * 0.30) * tone * tone * squares * smoothstep(0.5, 1.6, distance(at, eye)) * smoothstep(0.02, 0.4, ring.a);
	// The ice is darker while we are over it, and darkest beside the squares, or they could not be told from it.
	vec3 lamps = lights(world_at);
	light = light * mix(0.5, 1.0, through) * (1.0 - 0.8 * clamp(max(max(lamps.r, lamps.g), lamps.b) * 1.5, 0.0, 1.0)) + lamps * (by_man ? 2.0 : 1.3) * smoothstep(0.02, 0.3, ring.a);
	ALBEDO = light * level;
	ALPHA = ring.a * close * mix(1.0, smoothstep(60.0, 4500.0, abs(eye.y) * size), through);
}
