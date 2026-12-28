// Atmosphère commune au ciel et au relief. Positions relatives au centre de la planète.
global uniform vec3 centre_planete;
global uniform vec3 dir_soleil;
global uniform float tempete;    // déjà réduite selon l'altitude de la caméra
global uniform vec3 vent_dir;
global uniform float jour_local; // au niveau du joueur

const float RAYON = 1500.0;
const float RAYON_ATMO = 2200.0;
const float ECHELLE = 150.0;
const vec3 BETA = vec3(0.0011, 0.0021, 0.0036);
const vec3 COUCHANT = vec3(2.1, 0.66, 0.26);
const vec3 PLEIN_JOUR = vec3(1.0, 1.05, 1.1);

float part_jour(vec3 haut) {
	return smoothstep(-0.16, 0.14, dot(haut, dir_soleil));
}

// Lumière diffusée le long du rayon ; reste = part de lumière qui traverse.
vec3 atmosphere(vec3 o, vec3 d, float loin, float force, int pas, out vec3 reste) {
	reste = vec3(1.0);
	float b = dot(o, d);
	float q = b * b - dot(o, o) + RAYON_ATMO * RAYON_ATMO;
	if (q <= 0.0) { return vec3(0.0); }
	q = sqrt(q);
	float t0 = max(-b - q, 0.0);
	float t1 = min(-b + q, loin);
	if (t1 <= t0) { return vec3(0.0); }
	vec3 somme = vec3(0.0);
	float avant = 0.0;
	for (int i = 1; i <= pas; i++) {
		// Pas serrés près de l'observateur, là où l'air compte le plus.
		float f = float(i) / float(pas);
		float ici = f * mix(f, 1.0, 0.35);
		float dt = (ici - avant) * (t1 - t0);
		vec3 p = o + d * (t0 + (ici + avant) * 0.5 * (t1 - t0));
		avant = ici;
		float r = length(p);
		float dens = exp(-max(r - RAYON, 0.0) / ECHELLE) * smoothstep(RAYON_ATMO, RAYON_ATMO - 250.0, r);
		float s = dot(p / r, dir_soleil);
		vec3 tau = BETA * dens * dt * force;
		vec3 lum = mix(COUCHANT, PLEIN_JOUR, smoothstep(0.0, 0.5, s)) * smoothstep(-0.22, 0.16, s);
		vec3 passe = exp(-tau);
		somme += reste * (1.0 - passe) * lum;
		reste *= passe;
	}
	return somme;
}

vec3 couleur_poussiere() {
	return mix(vec3(0.030, 0.030, 0.045), vec3(0.47, 0.35, 0.25), jour_local);
}

// Part de la vue bouchée par la tempête sur une distance donnée.
float voile_tempete(float distance_vue) {
	return 1.0 - exp(-distance_vue * tempete * 0.034);
}
