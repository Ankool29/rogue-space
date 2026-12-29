shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;
#include "atmosphere.gdshaderinc"

uniform mat3 etoiles_base = mat3(1.0); // du repère de la planète vers celui des étoiles
uniform float soleil_cos = 0.999;       // taille apparente du soleil
uniform vec3 soleil_couleur = vec3(1.0);

global uniform float flash;  // éruption de l'étoile en cours
global uniform float aurore;

varying vec3 rayon;

void vertex() {
	rayon = VERTEX;
	vec4 c = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * VERTEX, 1.0);
	POSITION = vec4(c.xy, c.w * 1.0e-7, c.w);
}

float hasard(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float etoiles(vec3 d) {
	vec3 q = d * 42.0;
	vec3 c = floor(q);
	float h = hasard(c);
	if (h < 0.86) { return 0.0; }
	vec3 centre = c + 0.25 + 0.5 * vec3(hasard(c + 7.0), hasard(c + 19.0), hasard(c + 31.0));
	float e = length(cross(centre, d));
	float taille = mix(0.035, 0.075, fract(h * 91.0));
	return smoothstep(taille, 0.0, e) * mix(0.5, 1.6, fract(h * 57.0));
}

void fragment() {
	vec3 d = normalize(rayon);
	vec3 reste;
	vec3 air = atmosphere(air_ici(), CAMERA_POSITION_WORLD, d, 1.0e6, 1.0, 9, reste);
	float s = dot(d, dir_soleil);
	float ecart = acos(clamp(s, -1.0, 1.0)) / acos(soleil_cos); // 1 au bord du disque
	vec3 soleil = mix(soleil_couleur, vec3(1.0), 0.6) * smoothstep(1.03, 0.97, ecart) * 3.0;
	soleil += soleil_couleur * (0.55 / (1.0 + ecart * ecart * 0.9) + 0.10 * pow(max(s, 0.0), 24.0));
	soleil *= 1.0 + 2.5 * flash;
	air += soleil_couleur * flash * 0.35 * pow(max(s, 0.0), 2.0);
	float voile = clamp(1.0 - dot(air, vec3(1.6)), 0.0, 1.0);
	vec3 fond = vec3(0.012, 0.012, 0.03) + vec3(0.9, 0.95, 1.0) * etoiles(etoiles_base * d);
	ALBEDO = air + soleil * reste + fond * reste * voile * voile;
	if (aurore > 0.01) {
		vec3 h = normalize(CAMERA_POSITION_WORLD - centre_planete);
		float m = dot(d, h);
		vec3 q = (d - h * m) / (max(m, 0.0) + 0.22);
		float v = sin(q.x * 2.6 + 1.8 * sin(q.z * 1.7 + TIME * 0.25) + q.y * 2.1 + TIME * 0.12);
		float rideau = pow(1.0 - abs(v), 5.0) * smoothstep(0.03, 0.25, m) * smoothstep(1.0, 0.45, m);
		rideau *= 0.65 + 0.35 * sin(q.z * 23.0 + q.x * 17.0 + TIME * 1.3);
		ALBEDO += mix(vec3(0.15, 0.95, 0.45), vec3(0.65, 0.25, 0.95), smoothstep(0.15, 0.6, m)) * rideau * aurore * (0.25 + 0.75 * voile);
	}
	ALBEDO = mix(ALBEDO, couleur_poussiere(), voile_ciel(CAMERA_POSITION_WORLD, d));
	ALPHA = 1.0;
}
