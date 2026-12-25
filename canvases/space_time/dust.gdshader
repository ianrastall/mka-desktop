shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// The dust between the worlds. At this speed each grain is a streak as long as the way we cover while one picture is taken.
uniform vec3 place;              // Where we are, within one box of dust.
uniform vec3 moves;              // How far we go in one picture.
uniform float level = 1.0;
uniform vec3 tint = vec3(0.75, 0.80, 0.90);
uniform float longer = 1.0;      // Between the planets, where we are fastest, the streaks are longer.
uniform float box = 900.0;
varying float on;
void vertex() {
	vec3 seed = INSTANCE_CUSTOM.xyz;
	vec3 p = (fract(seed - place / box) - 0.5) * box;
	float d = length(p);
	vec3 axis = normalize(moves), side = normalize(cross(axis, p));
	float px = d * 1.3 / VIEWPORT_SIZE.y;
	float wide = max(0.16, px);
	on = min(1.0, 0.16 / wide + 0.12) * smoothstep(box * 0.5, box * 0.25, d) * smoothstep(12.0, 60.0, d) * INSTANCE_CUSTOM.w;
	VERTEX = CAMERA_POSITION_WORLD + p + axis * VERTEX.z * length(moves) * 0.9 * longer + side * VERTEX.x * wide;
	MODELVIEW_MATRIX = VIEW_MATRIX;
	MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX);
}
void fragment() {
	ALBEDO = tint * on * (1.0 - abs(UV.x * 2.0 - 1.0)) * level * 0.55;
}
