shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color;
void vertex() {
	// Face the active camera while retaining the puff's diameter.
	float diameter = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = mat4(vec4(diameter,0,0,0), vec4(0,diameter,0,0),
		vec4(0,0,diameter,0), MODELVIEW_MATRIX[3]);
}
void fragment() {
	vec2 q = UV * 2. - 1.;
	float d = length(q) + 0.08 * sin(q.x * 11. + q.y * 6.) * cos(q.y * 9.);
	ALBEDO = tint.rgb;
	ALPHA = tint.a * (1. - smoothstep(0.15, 0.97, d));
}
