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
// Climat : mêmes formules que scripts/sim/climat.gd
uniform float cl_moyenne = 15.0;
uniform float cl_latitude = 30.0;
uniform float cl_verrou = 0.0;
uniform float cl_jour = 60.0;
uniform float cl_altitude = 0.2;
uniform float gel = -2.0;
uniform bool givre = true;
uniform vec3 cl_chaud = vec3(0.0, 1.0, 0.0); // repère de la planète
uniform vec4 occulteur;                      // astre devant le soleil, relatif au centre
uniform float flou = 0.05;
uniform vec3 lune;
uniform float marees = 0.0;
uniform vec3 camera_ref; // caméra ramenée au-dessus du rayon moyen, voir planete.gd

// Anomalie : 0 aucune, 1 magnétique, 2 cristalline, 3 fractale, 4 vivante (Monde)
uniform int etrange = 0;
uniform vec3 etr_a;
uniform vec3 etr_b;
uniform vec3 etr_creux;
uniform vec3 etr_lueur;
uniform float souffle = 0.0; // respiration, nulle près de la caméra

uniform vec4 matieres[6]; // par lieu (Matiere) : éclat, motif, force du motif

// Dessin d'une matière, vu de près. Mêmes numéros que Matiere : rides, craquelures, mouchetis, veines, bulles.
float motif(int m, vec3 p) {
	if (m == 1) { return sin(p.x * 2.3 + p.y * 1.4 + 1.6 * sin(p.z * 0.55 + p.x * 0.21)) * 0.10; }
	if (m == 2) {
		vec3 q = p * 0.62;
		float f = min(abs(sin(q.x + 1.7 * sin(q.z * 0.6 + q.y * 0.4))), abs(sin(q.z * 1.1 + 1.9 * sin(q.y * 0.7 + q.x * 0.4))));
		return -0.30 * smoothstep(0.13, 0.03, f);
	}
	if (m == 3) {
		vec3 q = floor(p * 1.7);
		return (fract(sin(dot(mod(q, 251.0), vec3(12.99, 78.23, 37.72))) * 4375.5) - 0.5) * 0.30;
	}
	if (m == 4) { return -0.26 * smoothstep(0.16, 0.02, abs(sin(p.x * 0.37 + p.z * 0.29 + 2.1 * sin(p.y * 0.33 + p.z * 0.17)))); }
	if (m == 5) { return -0.24 * smoothstep(0.20, 0.55, sin(p.x * 1.5 + sin(p.z)) * sin(p.y * 1.6 + 0.7) * sin(p.z * 1.4 + sin(p.x * 0.8))); }
	return 0.0;
}

varying vec3 signe; // étrangeté, motif, creux
varying vec3 haut;
varying float altitude;
varying float teinte;
varying float jour;
varying flat float grain; // nuance propre à chaque facette, visible de près
varying vec3 brume;
varying vec3 passe;
varying float fond;
varying float t_sol;
varying float solide;
varying float mouille;
varying vec3 lieu; // position relative à la planète

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - own_centre;
	float e = distance(normalize(p) * own_rayon, camera_ref);
	float m = smoothstep(CUSTOM0.w * 0.86, CUSTOM0.w * 0.995, e);
	VERTEX += CUSTOM0.xyz * m;
	p += CUSTOM0.xyz * m;
	haut = normalize(p);
	vec3 corps = transpose(mat3(MODEL_MATRIX)) * haut;
	// Marée : la surface descend, au plus jusqu'au fond.
	float c_lune = dot(corps, lune);
	float baisse = marees * (1.0 - c_lune * c_lune);
	float creux_ici = mix(UV2.x, UV2.y, m);
	float descend = min(creux_ici, baisse);
	p -= haut * descend;
	VERTEX -= corps * descend;
	fond = creux_ici - baisse;
	mouille = smoothstep(0.05, 0.5, creux_ici);
	altitude = length(p) - own_rayon;
	if (CUSTOM0.w >= 1.0e6 && CUSTOM0.w < 1.1e6) { altitude -= CUSTOM0.w - 1.0e6; } // île : couleurs du sol qu'elle a quitté
	signe = COLOR.rgb;
	if (souffle > 0.0) {
		// Même déplacement pour deux morceaux voisins : pas de trou.
		float monte = souffle * (0.5 + 0.5 * sin(TIME * 0.8 + dot(corps, vec3(7.0, 5.0, 9.0)))) * smoothstep(60.0, 420.0, e) * smoothstep(mer + 2.0, mer + 12.0, altitude);
		p += haut * monte;
		VERTEX += corps * monte;
	}
	teinte = UV.x;
	lieu = p;
	grain = (UV.y - 0.5) * 0.16 * (1.0 - smoothstep(80.0, 330.0, e));
	jour = part_jour(haut, own_soleil);
	float cache = 0.0;
	if (occulteur.w > 0.0) {
		vec3 vo = occulteur.xyz - p;
		float lo = dot(vo, own_soleil);
		if (lo > 0.0) {
			float w = lo * flou;
			cache = (1.0 - smoothstep(max(occulteur.w - w, 0.0), occulteur.w + w, length(vo - own_soleil * lo))) * min(1.0, occulteur.w * occulteur.w / (w * w));
		}
	}
	jour *= 1.0 - 0.94 * cache;
	t_sol = cl_moyenne + cl_latitude * (0.5 - 1.5 * corps.y * corps.y) - cl_verrou * corps.x;
	float t_mer = t_sol + 0.5 * cl_jour * (smoothstep(-0.2, 0.75, dot(corps, cl_chaud)) - 0.65) - cache * (cl_jour + cl_verrou) * 0.4;
	solide = 1.0 - smoothstep(gel - 1.5, gel + 1.5, t_mer);
	t_sol -= max(altitude, 0.0) * cl_altitude;
	Air a;
	a.centre = own_centre;
	a.rayon = own_rayon;
	a.beta = own_beta;
	a.couchant = own_couchant;
	a.plein = own_plein;
	a.soleil = own_soleil;
	a.lumiere = lointaine ? 1.0 : 1.0 - 0.9 * eclipse;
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
	int lieu_ici = plat < 0.78 || (a > niveaux.z && a < niveaux.w) ? 4 : (a < niveaux.x ? 0 : (a < niveaux.y ? (teinte < 0.5 ? 1 : 2) : (a < niveaux.z ? 3 : 5)));
	vec4 fiche = matieres[lieu_ici];
	float net = 1.0 - smoothstep(35.0, 190.0, -VERTEX.z);
	float bizarre = 0.0;
	if (etrange > 0) {
		bizarre = signe.x;
		vec3 x = mix(etr_a, etr_b, clamp(signe.y, 0.0, 1.0));
		if (etrange == 1) { x = mix(etr_a, etr_b, smoothstep(0.55, 0.9, plat) * 0.8 * (1.0 - smoothstep(0.0, 0.25, signe.y))); }
		x = mix(x, etr_creux, signe.z);
		c = mix(c, x * (0.85 + 0.3 * teinte), bizarre * 0.92);
	}
	if (givre) {
		// Neige là où il gèle en moyenne : pôles, sommets, face sombre.
		float neigeux = smoothstep(-4.0, -10.0, t_sol + (teinte - 0.5) * 9.0) * smoothstep(0.60, 0.80, plat);
		net *= 1.0 - neigeux;
		fiche.x *= 1.0 - neigeux;
		c = mix(c, vec3(0.88, 0.91, 0.96), neigeux * (0.94 - 0.5 * bizarre));
	}
	vec3 lueur = vec3(0.0);
	if (liquide > 0 && liquide < 4) { c *= 1.0 - 0.35 * mouille; }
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
				lueur *= 1.0 - 0.93 * solide;
				eau = mix(vec3(0.04, 0.02, 0.02), vec3(0.13, 0.10, 0.10), solide);
			} else {
				vec3 r = reflect(normalize(mat3(INV_VIEW_MATRIX) * -VIEW), nl);
				float eclat = pow(max(dot(r, own_soleil), 0.0), 90.0);
				float ras = pow(1.0 - clamp(dot(mat3(INV_VIEW_MATRIX) * VIEW, nl), 0.0, 1.0), 3.0);
				lueur = (own_plein * eclat * 0.8 + own_beta * 95.0 * ras) * jour * dans;
				if (liquide == 2) { lueur += mer_claire * 0.16 * dans; }
				// Glace : pâle, mate, fendue.
				vec3 f = lieu * 0.11;
				float fente = min(abs(sin(f.x + 1.7 * sin(f.z * 0.6))), abs(sin(f.z * 1.1 + 1.9 * sin(f.y * 0.7 + f.x * 0.4))));
				vec3 glace = mix(mer_claire * 0.75, mix(mer_claire, vec3(0.90, 0.94, 0.98), 0.72), smoothstep(0.0, 0.07, fente));
				eau = mix(eau, glace, solide);
				lueur *= 1.0 - 0.9 * solide;
				nl = normalize(mix(nl, h, solide));
			}
			c = mix(c, eau, dans);
			NORMAL = normalize(mix(n, normalize(mat3(VIEW_MATRIX) * nl), dans));
			plat = mix(plat, 1.0, dans);
		}
	}
	c *= 1.0 + grain;
	float nu = 1.0 - max(bizarre, liquide > 0 ? smoothstep(0.02, 0.35, fond) : 0.0);
	if (net * nu > 0.0) { c *= 1.0 + motif(int(fiche.y + 0.5), lieu) * fiche.z * net * nu; }
	if (fiche.x * nu > 0.0) {
		vec3 oeil = mat3(INV_VIEW_MATRIX) * VIEW;
		float brille = pow(max(dot(reflect(-oeil, nm), own_soleil), 0.0), 20.0);
		float rase = pow(1.0 - clamp(dot(oeil, nm), 0.0, 1.0), 4.0);
		lueur += (own_plein * brille * 0.55 + (c * 0.35 + own_beta * 45.0) * rase) * fiche.x * jour * nu;
	}
	if (etrange == 2) { lueur += etr_b * 0.30 * bizarre * (1.0 - jour) * (0.4 + 0.6 * signe.y); } // pierre de lumière : rend le jour la nuit
	if (bizarre > 0.0 && etrange < 3) {
		// Reflets de métal ou de cristal : chaque facette s'allume d'un coup.
		vec3 vue = mat3(INV_VIEW_MATRIX) * VIEW;
		float eclat = pow(max(dot(reflect(-vue, nm), own_soleil), 0.0), etrange == 1 ? 12.0 : 26.0);
		float ras = pow(1.0 - clamp(dot(vue, nm), 0.0, 1.0), 4.0);
		lueur += (own_plein * eclat * (etrange == 1 ? 0.30 : 0.75) + (etr_b * 0.25 + own_beta * 40.0) * ras) * jour * bizarre;
	}
	lueur += etr_lueur * signe.z * bizarre * (0.75 + 0.25 * sin(TIME * 0.6 + lieu.x * 0.02 + lieu.z * 0.03));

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
