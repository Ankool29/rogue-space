shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, blend_premul_alpha, shadows_disabled, fog_disabled;
#include "atmosphere.gdshaderinc"
// Anneau d'air d'une planète lointaine : faces arrière d'une sphère, cachées par son sol.
uniform vec3 own_centre;
uniform float own_rayon = 1500.0;
uniform vec3 own_beta;
uniform vec3 own_couchant;
uniform vec3 own_plein;
uniform vec3 own_soleil;
uniform bool lointaine = true;

varying vec3 monde;

void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	Air a;
	a.centre = own_centre;
	a.rayon = own_rayon;
	a.beta = own_beta;
	a.couchant = own_couchant;
	a.plein = own_plein;
	a.soleil = own_soleil;
	a.lumiere = 1.0;
	vec3 d = normalize(monde - CAMERA_POSITION_WORLD);
	vec3 reste;
	vec3 air = atmosphere(a, CAMERA_POSITION_WORLD, d, 1.0e6, 1.0, 6, reste);
	vec3 devant;
	vec3 ciel = atmosphere(air_ici(), CAMERA_POSITION_WORLD, d, 1.0e6, 1.0, 4, devant);
	devant *= 1.0 - voile_ciel(CAMERA_POSITION_WORLD, d);
	ALBEDO = air * devant;
	ALPHA = (1.0 - dot(reste, vec3(0.333))) * dot(devant, vec3(0.333));
	ALPHA *= clamp(1.0 - dot(ciel, vec3(1.6)), 0.0, 1.0); // de jour, rien à cacher derrière
	PREMUL_ALPHA_FACTOR = 1.0;
}
