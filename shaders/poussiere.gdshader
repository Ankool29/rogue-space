shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;
#include "atmosphere.gdshaderinc"
// Traits de poussière autour de la caméra, entièrement calculés ici : un seul dessin.
uniform vec3 vent; // déplacement cumulé
const float BOITE = 21.0;
varying float opacite;

float h1(float n) { return fract(sin(n * 91.345) * 47453.5453); }

void vertex() {
	float n = float(INSTANCE_ID);
	vec3 graine = vec3(h1(n + 1.0), h1(n + 57.0), h1(n + 131.0));
	vec3 oeil = CAMERA_POSITION_WORLD - centre_planete;
	vec3 p = (fract(graine + (vent - oeil) / BOITE) - 0.5) * BOITE;
	float l = length(p);
	vec3 cote = normalize(cross(vent_dir, p / max(l, 0.01)));
	vec3 monde = CAMERA_POSITION_WORLD + p + vent_dir * VERTEX.x * mix(0.8, 2.6, graine.x) + cote * VERTEX.y * 0.035;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(monde, 1.0));
	opacite = sqrt(tempete) * smoothstep(1.2, 2.5, l) * (1.0 - smoothstep(6.5, 10.5, l)) * 0.55;
}

void fragment() {
	ALBEDO = couleur_poussiere() * mix(2.6, 1.75, jour_local);
	ALPHA = opacite;
}
