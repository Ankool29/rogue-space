shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, fog_disabled;
// Couleur par sommet ; alpha sous 0.5 = partie lumineuse.
uniform float jour = 1.0;

void fragment() {
	ALBEDO = COLOR.rgb;
	float lueur = step(COLOR.a, 0.5);
	EMISSION = COLOR.rgb * mix(mix(vec3(0.10, 0.11, 0.17), vec3(0.36, 0.40, 0.48), jour), vec3(1.1), lueur);
	ROUGHNESS = 1.0;
}

void light() {
	float f = max(dot(NORMAL, LIGHT), 0.0);
	if (LIGHT_IS_DIRECTIONAL) { f *= jour * ATTENUATION; } else { f *= ATTENUATION; }
	DIFFUSE_LIGHT += LIGHT_COLOR * f / PI;
}
