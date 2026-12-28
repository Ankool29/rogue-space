shader_type spatial;
render_mode cull_back, specular_disabled, ambient_light_disabled, fog_disabled;
#include "atmosphere.gdshaderinc"

uniform vec3 own_centre;
uniform float own_rayon = 1500.0;
uniform vec3 own_beta;
uniform vec3 own_couchant;
uniform vec3 own_plein;
uniform vec3 own_soleil;
uniform bool lointaine = false; // vue à travers l'air de la planète où l'on est
uniform vec3 creux;
uniform vec3 plaine_a;
uniform vec3 plaine_b;
uniform vec3 colline_a;
uniform vec3 colline_b;
uniform vec3 roche_a;
uniform vec3 roche_b;
uniform vec3 neige;
uniform float echelle_h = 1.0; // hauteur du relief, pour placer roche et neige
uniform vec3 camera_ref; // caméra ramenée au-dessus du rayon moyen, voir planete.gd

varying vec3 haut;
varying float altitude;
varying float teinte;
varying float jour;
varying flat float grain; // nuance propre à chaque facette, visible de près
varying vec3 brume;
varying vec3 passe;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - own_centre;
	float e = distance(normalize(p) * own_rayon, camera_ref);
	float m = smoothstep(CUSTOM0.w * 0.86, CUSTOM0.w * 0.995, e);
	VERTEX += CUSTOM0.xyz * m;
	p += CUSTOM0.xyz * m;
	altitude = length(p) - own_rayon;
	haut = normalize(p);
	teinte = UV.x;
	grain = (UV.y - 0.5) * 0.16 * (1.0 - smoothstep(80.0, 330.0, e));
	jour = part_jour(haut, own_soleil);
	Air a;
	a.centre = own_centre;
	a.rayon = own_rayon;
	a.beta = own_beta;
	a.couchant = own_couchant;
	a.plein = own_plein;
	a.soleil = own_soleil;
	vec3 v = p + own_centre - CAMERA_POSITION_WORLD;
	float l = length(v);
	v /= l;
	vec3 reste;
	brume = atmosphere(a, CAMERA_POSITION_WORLD, v, l, 0.28, 5, reste);
	passe = reste;
	float t = voile_tempete(l);
	if (lointaine) {
		vec3 devant = atmosphere(air_ici(), CAMERA_POSITION_WORLD, v, 1.0e6, 1.0, 7, reste);
		brume = brume * reste + devant;
		passe *= reste;
		t = voile_ciel(CAMERA_POSITION_WORLD, v);
	}
	brume = mix(brume, couleur_poussiere(), t);
	passe *= 1.0 - t;
}

void fragment() {
	// Normale de la facette : le style low-poly, sans rien stocker.
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	n = dot(n, VIEW) < 0.0 ? -n : n;
	NORMAL = n;
	vec3 nm = mat3(INV_VIEW_MATRIX) * n;
	float plat = dot(nm, normalize(haut));

	vec3 plaine = mix(plaine_a, plaine_b, teinte);
	vec3 colline = mix(colline_a, colline_b, teinte);
	vec3 roche = mix(roche_a, roche_b, teinte);
	float a = altitude + (teinte - 0.5) * 22.0;
	float k = echelle_h;
	vec3 c = mix(creux, plaine, smoothstep(-32.0 * k, -14.0 * k, a));
	c = mix(c, colline, smoothstep(22.0 * k, 46.0 * k, a));
	c = mix(c, roche, smoothstep(75.0 * k, 110.0 * k, a));
	c = mix(c, neige, smoothstep(128.0 * k, 146.0 * k, a) * smoothstep(0.62, 0.78, plat));
	c = mix(roche, c, smoothstep(0.70, 0.86, plat));
	c *= 1.0 + grain;

	vec3 ambiance = mix(vec3(0.030, 0.038, 0.075), vec3(0.20, 0.25, 0.34), jour) * (0.72 + 0.28 * plat);
	ALBEDO = c * passe;
	EMISSION = c * ambiance * passe + brume;
	ROUGHNESS = 1.0;
}

void light() {
	// Chaque planète a son propre soleil de midi.
	vec3 vers = LIGHT_IS_DIRECTIONAL ? mat3(VIEW_MATRIX) * own_soleil : LIGHT;
	float f = max(dot(NORMAL, vers), 0.0) * ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) { f *= jour; }
	DIFFUSE_LIGHT += LIGHT_COLOR * f / PI;
}
