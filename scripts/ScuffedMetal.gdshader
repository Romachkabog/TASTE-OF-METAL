shader_type spatial;

// Positions are in metres in the rigid link's own frame. Scratches stay
// aligned across its separate armour plates, even on a spinning loose arm.
uniform mat4 link_from_mesh;
uniform vec3 hit_local;
uniform vec3 paint : source_color;
uniform sampler2D finish_texture : source_color, hint_default_white, repeat_enable, filter_linear_mipmap;
uniform float metal;
uniform float base_roughness;
uniform float wear;
uniform float pattern;
varying vec3 p;
varying vec3 dent;

void vertex() {
	p = (link_from_mesh * vec4(VERTEX, 1.0)).xyz;
	dent = mat3(MODELVIEW_MATRIX) * (VERTEX - hit_local);
}

float hash(vec2 cell) {
	vec3 v = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float grain(vec2 uv) {
	vec2 cell = floor(uv);
	vec2 f = smoothstep(vec2(0.), vec2(1.), fract(uv));
	return mix(mix(hash(cell), hash(cell + vec2(1,0)), f.x),
		mix(hash(cell + vec2(0,1)), hash(cell + vec2(1)), f.x), f.y);
}

void fragment() {
	vec2 uv = vec2(p.x + p.z * 0.73, p.y + p.z * 0.37 - p.x * 0.21) + pattern;
	float patchiness = grain(uv * 22.) * 0.68 + grain(uv * 86.) * 0.32;
	float loss = smoothstep(0.18, 0.98, wear);
	float exposed = smoothstep(0.86 - loss * 0.44, 0.94 - loss * 0.44, patchiness);
	// Short cuts in two directions, interrupted by islands of intact paint.
	vec2 diagonal = vec2(uv.x - uv.y * 0.4, uv.y + uv.x * 0.73);
	float scrape = max(grain(uv * vec2(17., 151.)), grain(diagonal * vec2(21., 165.)) - 0.035);
	scrape -= (1. - patchiness) * 0.125;
	float cut = smoothstep(0.835 - 0.14 * wear, 0.915 - 0.15 * wear, scrape);
	float r = length(dent) / (0.046 + 0.086 * wear);
	float bowl = (1. - smoothstep(0.45, 1., r)) * smoothstep(0.13, 0.6, wear);
	float lip = (1. - smoothstep(0.0, 0.14, abs(r - 0.77))) * smoothstep(0.08, 0.55, wear);
	vec3 steel = mix(vec3(0.035,0.041,0.055), vec3(0.34,0.37,0.4), patchiness);
	vec3 base = mix(paint * texture(finish_texture, UV).rgb * (1. - 0.47 * wear), steel, exposed);
	float scratch = clamp(lip * 0.9 + cut * smoothstep(0.,0.22,wear), 0., 1.);
	ALBEDO = mix(base, vec3(0.76,0.79,0.8), scratch) * (1. - 0.76 * bowl);
	ROUGHNESS = mix(base_roughness, 0.83, loss) - 0.22 * scratch;
	METALLIC = mix(metal, 0.51, exposed);
	NORMAL = normalize(NORMAL + (dent - NORMAL * dot(dent,NORMAL)) * (14. * bowl - 5. * lip));
}
