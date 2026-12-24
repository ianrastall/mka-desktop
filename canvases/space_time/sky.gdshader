shader_type sky;
uniform vec3 tint = vec3(0.1, 0.2, 0.5);
uniform float level = 1.0;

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
	c += tint * exp(-abs(d.y) * 9.0) * 0.10 * level * level;
	COLOR = c * (0.25 + 0.75 * level);
}
