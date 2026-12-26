shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float r = length(world.xz);
	float fade = smoothstep(0.4, 3.8, r);
	ALBEDO = vec3(.27, .255, .24) * (1.0 - fade);
	EMISSION = (OUTPUT_IS_SRGB ? vec3(.702,.643,.592) : vec3(.451,.371,.309)) * fade;
	ROUGHNESS = 1.0;
}
