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
uniform vec4 niveaux; // altitudes entre creux, plaine, colline, roche, sommet
uniform int liquide = 0; // voir Monde : 0 sec, 1 eau, 2 acide, 3 lave, 4 banquise
uniform float mer = -1.0e9;
uniform vec3 mer_claire;
uniform vec3 mer_sombre;
uniform vec3 camera_ref; // caméra ramenée au-dessus du rayon moyen, voir planete.gd

varying vec3 haut;
varying float altitude;
varying float teinte;
varying float jour;
varying flat float grain; // nuance propre à chaque facette, visible de près
varying vec3 brume;
varying vec3 passe;
varying float fond;
varying vec3 lieu; // position relative à la planète

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - own_centre;
	float e = distance(normalize(p) * own_rayon, camera_ref);
	float m = smoothstep(CUSTOM0.w * 0.86, CUSTOM0.w * 0.995, e);
	VERTEX += CUSTOM0.xyz * m;
	p += CUSTOM0.xyz * m;
	altitude = length(p) - own_rayon;
	haut = normalize(p);
	teinte = UV.x;
	fond = UV2.x;
	lieu = p;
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
	float a = altitude + (teinte - 0.5) * 0.35 * (niveaux.z - niveaux.x);
	float w = max((niveaux.z - niveaux.x) * 0.10, 2.0);
	vec3 c = mix(creux, plaine, smoothstep(niveaux.x - w, niveaux.x + w, a));
	c = mix(c, colline, smoothstep(niveaux.y - w, niveaux.y + w, a));
	c = mix(c, roche, smoothstep(niveaux.z - w, niveaux.z + w, a));
	c = mix(c, neige, smoothstep(niveaux.w - w, niveaux.w + w, a) * smoothstep(0.62, 0.78, plat));
	c = mix(roche, c, smoothstep(0.70, 0.86, plat));
	vec3 lueur = vec3(0.0);
	if (liquide == 4) {
		c = mix(c, mix(mer_sombre, mer_claire, smoothstep(0.25, 0.7, teinte)), smoothstep(0.7, 0.3, altitude - mer));
	} else if (liquide > 0) {
		float dans = smoothstep(0.02, 0.35, fond);
		if (dans > 0.0) {
			vec3 h = normalize(haut);
			float loin = length(VERTEX);
			vec3 q = lieu * 0.35;
			vec3 vague = vec3(sin(q.x + TIME * 0.9 + sin(q.z * 0.7)), sin(q.y * 1.1 - TIME * 0.7), sin(q.z * 0.9 + TIME * 1.1 + sin(q.x * 0.6)));
			vec3 nl = normalize(h + vague * 0.055 * smoothstep(900.0, 60.0, loin));
			vec3 eau = mix(mer_claire, mer_sombre, 1.0 - exp(-fond / 9.0));
			if (liquide == 3) {
				// Lave : croûte sombre et veines brillantes qui dérivent.
				vec3 r = lieu * 0.045;
				float v = sin(r.x * 1.7 + sin(r.y * 2.3 + TIME * 0.12) * 1.5) + sin(r.z * 2.1 + sin(r.x * 1.9 - TIME * 0.09) * 1.7) + 0.6 * sin((r.x + r.y + r.z) * 5.0);
				float veine = smoothstep(0.75, 0.0, abs(v)) + 0.35 * smoothstep(2.0, 0.0, fond);
				lueur = mix(mer_sombre * 0.9, mer_claire * 1.5, clamp(veine, 0.0, 1.0)) * dans;
				eau = vec3(0.04, 0.02, 0.02);
			} else {
				vec3 r = reflect(normalize(mat3(INV_VIEW_MATRIX) * -VIEW), nl);
				float eclat = pow(max(dot(r, own_soleil), 0.0), 90.0);
				float ras = pow(1.0 - clamp(dot(mat3(INV_VIEW_MATRIX) * VIEW, nl), 0.0, 1.0), 3.0);
				lueur = (own_plein * eclat * 0.8 + own_beta * 95.0 * ras) * jour * dans;
				if (liquide == 2) { lueur += mer_claire * 0.16 * dans; }
			}
			c = mix(c, eau, dans);
			NORMAL = normalize(mix(n, normalize(mat3(VIEW_MATRIX) * nl), dans));
			plat = mix(plat, 1.0, dans);
		}
	}
	c *= 1.0 + grain;

	vec3 ambiance = mix(vec3(0.030, 0.038, 0.075), vec3(0.20, 0.25, 0.34), jour) * (0.72 + 0.28 * plat);
	ALBEDO = c * passe;
	EMISSION = (c * ambiance + lueur) * passe + brume;
	ROUGHNESS = 1.0;
}

void light() {
	// Chaque planète a son propre soleil de midi.
	vec3 vers = LIGHT_IS_DIRECTIONAL ? mat3(VIEW_MATRIX) * own_soleil : LIGHT;
	float f = max(dot(NORMAL, vers), 0.0) * ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) { f *= jour; }
	DIFFUSE_LIGHT += LIGHT_COLOR * f / PI;
}
