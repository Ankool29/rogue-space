// Air des planètes, commun au ciel, au relief et au décor.
// Les « global » décrivent la planète où l'on se trouve.
global uniform vec3 centre_planete;
global uniform vec3 dir_soleil;
global uniform float air_rayon;
global uniform vec3 air_beta;
global uniform vec3 air_couchant;
global uniform vec3 air_plein;
global uniform float tempete;    // déjà réduite selon l'altitude de la caméra
global uniform vec3 vent_dir;
global uniform float jour_local; // au niveau du joueur
global uniform vec3 poussiere_jour;
global uniform float eclipse;    // part du soleil cachée, vue du joueur

const float EPAISSEUR = 700.0;
const float ECHELLE = 150.0;

struct Air {
	vec3 centre;
	float rayon;
	vec3 beta;
	vec3 couchant;
	vec3 plein;
	vec3 soleil;
	float lumiere;
};

Air air_ici() {
	Air a;
	a.centre = centre_planete;
	a.rayon = air_rayon;
	a.beta = air_beta;
	a.couchant = air_couchant;
	a.plein = air_plein;
	a.soleil = dir_soleil;
	a.lumiere = 1.0 - 0.9 * eclipse;
	return a;
}

float part_jour(vec3 haut, vec3 soleil) {
	return smoothstep(-0.16, 0.14, dot(haut, soleil));
}

// Lumière diffusée le long du rayon ; reste = part de lumière qui traverse.
vec3 atmosphere(Air a, vec3 oeil, vec3 d, float loin, float force, int pas, out vec3 reste) {
	reste = vec3(1.0);
	vec3 o = oeil - a.centre;
	float ra = a.rayon + EPAISSEUR;
	float b = dot(o, d);
	vec3 pied = o - d * b; // plus précis de loin que b*b - |o|²
	float q = ra * ra - dot(pied, pied);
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
		float ici = f * mix(f, 1.0, t0 > 0.0 ? 1.0 : 0.35);
		float dt = (ici - avant) * (t1 - t0);
		vec3 p = o + d * (t0 + (ici + avant) * 0.5 * (t1 - t0));
		avant = ici;
		float r = length(p);
		float dens = exp(-max(r - a.rayon, 0.0) / ECHELLE) * smoothstep(ra, ra - 250.0, r);
		float s = dot(p / r, a.soleil);
		vec3 tau = a.beta * dens * dt * force;
		vec3 lum = mix(a.couchant, a.plein, smoothstep(0.0, 0.5, s)) * smoothstep(-0.22, 0.16, s) * a.lumiere;
		vec3 passe = exp(-tau);
		somme += reste * (1.0 - passe) * lum;
		reste *= passe;
	}
	return somme;
}

vec3 couleur_poussiere() {
	return mix(poussiere_jour * 0.05 + vec3(0.006, 0.010, 0.030), poussiere_jour, jour_local);
}

// Part de la vue bouchée par la tempête sur une distance donnée.
float voile_tempete(float distance_vue) {
	return 1.0 - exp(-distance_vue * tempete * 0.017);
}

// Même chose vers le ciel.
float voile_ciel(vec3 oeil, vec3 d) {
	return voile_tempete(min(90.0 / max(dot(d, normalize(oeil - centre_planete)), 0.03), 3000.0));
}
