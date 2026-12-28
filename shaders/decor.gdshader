shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, fog_disabled;
#include "atmosphere.gdshaderinc"
// Par sommet : rouge = mélange des deux couleurs de la planète, vert = clarté, alpha 0 = partie lumineuse. Le décor grandit en approchant : pas d'apparition brutale.
uniform vec3 oeil;      // caméra, en coordonnées de planète
uniform vec3 vaisseau;  // vaisseau posé, ou zéro
uniform float portee = 200.0;
uniform float degage = 1.5; // rien à moins de cette distance de la caméra
uniform float vent = 0.0;
uniform float jour = 1.0;
uniform vec3 couleur_a = vec3(1.0);
uniform vec3 couleur_b = vec3(1.0);

varying vec3 brume;
varying vec3 passe;

void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz - centre_planete;
	float s = 1.0 - smoothstep(portee * 0.70, portee * 0.92, distance(c, oeil));
	s *= smoothstep(5.5, 7.5, distance(c, vaisseau));
	s *= smoothstep(degage * 0.6, degage, distance(c, oeil));
	VERTEX *= s;
	VERTEX.xz += vent * VERTEX.y * vec2(sin(TIME * 1.7 + c.x * 0.3), cos(TIME * 1.3 + c.z * 0.3));
	vec3 v = c + centre_planete - CAMERA_POSITION_WORLD;
	float l = max(length(v), 0.01);
	vec3 reste;
	brume = atmosphere(air_ici(), CAMERA_POSITION_WORLD, v / l, l, 0.28, 3, reste);
	float t = voile_tempete(l);
	brume = mix(brume, couleur_poussiere(), t);
	passe = reste * (1.0 - t);
}

void fragment() {
	vec3 ambiance = mix(vec3(0.05, 0.06, 0.10), vec3(0.24, 0.28, 0.36), jour);
	float lueur = step(COLOR.a, 0.5);
	vec3 c = mix(couleur_a, couleur_b, clamp(COLOR.r, 0.0, 1.0)) * COLOR.g;
	ALBEDO = c * passe;
	EMISSION = c * passe * mix(ambiance, vec3(mix(0.85, 0.35, jour)), lueur) + brume;
	ROUGHNESS = 1.0;
}

void light() {
	float f = max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) { f *= jour; }
	DIFFUSE_LIGHT += LIGHT_COLOR * f / PI;
}
