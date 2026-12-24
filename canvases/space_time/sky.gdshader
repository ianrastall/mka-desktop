shader_type sky;
uniform vec3 tint = vec3(0.1, 0.2, 0.5);
uniform float level = 1.0;
uniform vec3 sun = vec3(0.0, 0.1, 1.0);
uniform float sun_size = 0.01;      // Its radius in the sky, in radians.
uniform float sun_level = 1.0;
uniform float time = 0.0;
uniform vec3 up = vec3(0.0, 1.0, 0.0);  // Square to the slope of the sheet.

float hash(vec3 p) {
	uvec3 v = uvec3(ivec3(floor(p * 10.0 + 0.5)) + 4096) * uvec3(1664525u, 22695477u, 1103515245u) + 1013904223u;
	v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y; v ^= v >> 16u; v.x += v.y * v.z;
	return float(v.x >> 8u) / 16777216.0;
}
float noise(vec3 p) {
	vec3 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float stars(vec3 d, float n, float few) {
	vec3 p = d * n, c = floor(p); float h = hash(c);
	if (h < few) return 0.0;
	vec3 o = vec3(hash(c + 1.7), hash(c + 5.1), hash(c + 9.3)) * 0.6 + 0.2;
	return smoothstep(0.16, 0.0, distance(p - c, o)) * (h - few) / (1.0 - few);
}
void sky() {
	vec3 d = EYEDIR;
	float band = exp(-pow(dot(d, normalize(vec3(0.5, 0.62, -0.35))) * 3.2, 2.0));
	float dust = noise(d * 5.0) * 0.6 + noise(d * 13.0) * 0.4;
	vec3 c = vec3(0.75, 0.85, 1.0) * (stars(d, 90.0, 0.93) * 1.4 + stars(d, 210.0, 0.90 - band * 0.12) * 0.7);
	c += mix(tint, vec3(0.5, 0.45, 0.6), 0.3) * band * smoothstep(0.35, 0.85, dust) * 0.05;
	c += tint * exp(-abs(dot(d, up)) * 9.0) * 0.10 * level * level;
	c *= 0.25 + 0.75 * level;
	// The Sun, with its spots and lines, and the streamers round it.
	vec3 s = normalize(sun), across = normalize(cross(vec3(0.0, 1.0, 0.0), s)), above = cross(s, across);
	vec2 q = vec2(dot(d, across), dot(d, above)) / sin(sun_size);
	float r = length(q);
	if (dot(d, s) > 0.0) {
		float px = 0.0012 / sun_size, disc = smoothstep(1.0 + px, 1.0 - px, r);
		if (disc > 0.0) {
			vec3 n = vec3(q, sqrt(max(0.0, 1.0 - r * r)));
			n = vec3(n.x, n.y * 0.992 - n.z * 0.125, n.z * 0.992 + n.y * 0.125);
			float turn = atan(n.x, n.z) + time * 0.01, lat = asin(clamp(n.y, -1.0, 1.0)), show = smoothstep(0.02, 0.05, sun_size);
			float mesh = max(smoothstep(0.06, 0.02, abs(fract(turn * 3.8197) - 0.5)), smoothstep(0.06, 0.02, abs(fract(lat * 3.8197) - 0.5)));
			float grain = noise(vec3(turn * 9.0, lat * 9.0, time * 0.08)) * 0.6 + noise(vec3(turn * 21.0, lat * 21.0, time * 0.15)) * 0.4;
			float spots = smoothstep(0.80, 0.86, noise(vec3(turn * 9.0, lat * 12.0, 4.0))) * smoothstep(0.62, 0.45, abs(lat));
			vec3 face = mix(vec3(1.0, 0.45, 0.10), vec3(1.0, 0.86, 0.52), 0.35 + 0.65 * sqrt(max(0.0, 1.0 - r * r)));
			face *= mix(1.0, 0.62 + 0.5 * grain + mesh * 0.35, show) * (1.0 - 0.45 * spots * show);
			c = mix(c, mix(c, face * 1.15, sun_level), disc);
		}
		float faint = 0.55 * exp(-(r - 1.0) * 1.1) + 0.16 / (1.0 + (r - 1.0) * (r - 1.0) * 0.12);
		if (r > 1.0 - px && faint > 0.0015) {        // Too faint to be seen further out.
			vec2 way = q / max(r, 1e-4);
			float rays = 0.55 + 0.9 * noise(vec3(way * 3.5, time * 0.05)) * noise(vec3(way * 9.0, time * 0.08 + r * 0.05));
			float halo = (faint - 0.0015) * rays;
			c += vec3(1.0, 0.62, 0.26) * halo * (1.0 - disc) * sun_level;
		}
	}
	COLOR = c;
}
