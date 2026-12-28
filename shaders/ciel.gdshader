shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;
#include "atmosphere.gdshaderinc"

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
	vec3 air = atmosphere(CAMERA_POSITION_WORLD - centre_planete, d, 1.0e6, 1.0, 9, reste);
	float s = dot(d, dir_soleil);
	vec3 soleil = vec3(1.0, 0.95, 0.85) * (smoothstep(0.9990, 0.9994, s) * 3.0 + pow(max(s, 0.0), 350.0) * 0.45);
	soleil += vec3(1.0, 0.7, 0.45) * pow(max(s, 0.0), 24.0) * 0.10;
	float voile = clamp(1.0 - dot(air, vec3(1.6)), 0.0, 1.0);
	vec3 fond = vec3(0.012, 0.012, 0.03) + vec3(0.9, 0.95, 1.0) * etoiles(d);
	ALBEDO = air + soleil * reste + fond * reste * voile * voile;
	float montee = dot(d, normalize(CAMERA_POSITION_WORLD - centre_planete));
	ALBEDO = mix(ALBEDO, couleur_poussiere(), voile_tempete(min(260.0 / max(montee, 0.05), 3000.0)));
	ALPHA = 1.0;
}
