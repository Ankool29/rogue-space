shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;
#include "atmosphere.gdshaderinc"
// Anneaux d'une planète. UV.x : 0 au bord intérieur, 1 au bord extérieur.
uniform vec3 own_centre;
uniform float own_rayon = 1500.0;
uniform vec3 own_beta;
uniform vec3 own_couchant;
uniform vec3 own_plein;
uniform vec3 own_soleil;
uniform bool lointaine = false;
uniform vec3 couleur;
uniform float graine = 0.0;

varying vec3 lieu;
varying float transmis;

void vertex() {
	vec3 m = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lieu = m - own_centre;
	vec3 d = m - CAMERA_POSITION_WORLD;
	float l = length(d);
	d /= max(l, 0.01);
	vec3 reste;
	atmosphere(air_ici(), CAMERA_POSITION_WORLD, d, l, 1.0, 6, reste);
	transmis = dot(reste, vec3(0.333)) * (1.0 - voile_ciel(CAMERA_POSITION_WORLD, d)) * smoothstep(60.0, 400.0, l);
}

float bruit(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(fract(sin((i + graine) * 12.9898) * 43758.5453), fract(sin((i + 1.0 + graine) * 12.9898) * 43758.5453), f);
}

void fragment() {
	float x = UV.x;
	float dense = 0.55 * bruit(x * 9.0) + 0.30 * bruit(x * 31.0) + 0.15 * bruit(x * 90.0);
	dense = smoothstep(0.22, 0.75, dense) * smoothstep(0.0, 0.06, x) * smoothstep(1.0, 0.90, x);
	// Ombre de la planète.
	float b = dot(lieu, own_soleil);
	float e = length(lieu - own_soleil * b);
	float ombre = b < 0.0 ? smoothstep(own_rayon * 0.97, own_rayon * 1.06, e) : 1.0;
	ALBEDO = couleur * mix(0.75, 1.15, bruit(x * 17.0)) * own_plein * mix(0.04, 1.0, ombre);
	ALPHA = dense * 0.85 * transmis;
}
