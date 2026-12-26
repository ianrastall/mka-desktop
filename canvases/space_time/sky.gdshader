shader_type sky;
uniform float level = 1.0;
uniform vec3 sun = vec3(0.0, 0.1, 1.0);
uniform float sun_size = 0.01;      // Its radius in the sky, in radians.
uniform float sun_level = 1.0;
uniform vec4 egg = vec4(1.0, 0.0, 0.0, 0.0);      // Which way it would be drawn out, and how much to take away.
uniform float time = 0.0;
uniform sampler2D milky_way : source_color, filter_linear, repeat_enable;
uniform mat3 to_equator;           // From the directions here to those of the map.

#include "noise.gdshaderinc"
uniform sampler2D sun_map : source_color, filter_linear, repeat_enable;
void sky() {
	vec3 d = EYEDIR;
	// The Milky Way, from a map in which right ascension grows to the left. stars.gdshader draws the stars.
	vec3 e = to_equator * d;
	vec2 uv = vec2(0.5 - atan(e.y, e.x) / TAU, 0.5 - asin(clamp(e.z, -1.0, 1.0)) / PI);
	vec3 far = textureLod(milky_way, uv, 0.0).rgb;
	vec3 c = max(far * 0.40 - 0.005, 0.0);
	c *= 0.25 + 0.75 * level;
	// The Sun, with its spots and lines, and the streamers round it.
	vec3 s = normalize(sun), across = normalize(cross(vec3(0.0, 1.0, 0.0), s)), above = cross(s, across);
	vec2 q = vec2(dot(d, across), dot(d, above));
	vec2 drawn = vec2(dot(egg.xyz, across), dot(egg.xyz, above));      // Round at the edge of the picture too.
	q = (q + drawn * dot(q, drawn) * (1.0 / (1.0 - egg.w) - 1.0)) / sin(sun_size);
	float r = length(q);
	if (dot(d, s) > 0.0) {
		float px = 0.0012 / sun_size, disc = smoothstep(1.0 + px, 1.0 - px, r);
		if (disc > 0.0) {
			vec3 n = vec3(q, sqrt(max(0.0, 1.0 - r * r)));
			n = vec3(n.x, n.y * 0.992 - n.z * 0.125, n.z * 0.992 + n.y * 0.125);
			float turn = atan(n.x, n.z) + time * 0.004, lat = asin(clamp(n.y, -1.0, 1.0)), show = smoothstep(0.02, 0.05, sun_size);
			vec3 map = textureLod(sun_map, vec2(turn / TAU, 0.5 - lat / PI), 0.0).rgb;
			float fine = smoothstep(0.05, 0.4, sun_size);
			float grain = noise(vec3(turn * 60.0, lat * 60.0, time * 0.4)) * 0.6 + noise(vec3(turn * 170.0, lat * 170.0, time * 0.9)) * 0.4;
			float mu = sqrt(max(0.0, 1.0 - r * r));                       // It is darker and redder towards its edge.
			// To the eye it is white. The map is colored, so only its light and dark are taken.
			float spots = 0.62 + 0.75 * smoothstep(0.05, 0.85, dot(map, vec3(0.3, 0.5, 0.2)));
			vec3 face = vec3(1.75, 1.70, 1.60) * mix(1.0, spots * (1.0 + (grain - 0.5) * 0.45 * fine), show);
			face *= mix(vec3(0.42, 0.36, 0.29), vec3(1.0), mu);
			c = mix(c, mix(c, face * 1.15, sun_level), disc);
		}
		float faint = 0.55 * exp(-(r - 1.0) * mix(1.1, 2.8, smoothstep(0.006, 0.08, sun_size)));      // The corona, and no more than that.
		faint *= smoothstep(0.0, 0.45, dot(d, s));
		if (r > 1.0 - px && faint > 0.0015) {        // Too faint to be seen further out.
			vec2 way = q / max(r, 1e-4);
			float rays = 0.55 + 0.9 * noise(vec3(way * 3.5, time * 0.05) + 9.0) * noise(vec3(way * 9.0, time * 0.08 + r * 0.05) + 9.0);
			float halo = (faint - 0.0015) * rays * 0.9;
			c += vec3(1.0, 0.96, 0.90) * halo * (1.0 - disc) * sun_level;
		}
	}
	COLOR = c;
}
