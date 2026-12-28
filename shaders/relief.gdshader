shader_type spatial;
render_mode cull_back, specular_disabled, ambient_light_disabled, fog_disabled;
#include "atmosphere.gdshaderinc"

uniform vec3 camera_ref; // caméra ramenée au-dessus du rayon moyen, voir planete.gd

varying vec3 haut;
varying float altitude;
varying float teinte;
varying float jour;
varying flat float grain; // nuance propre à chaque facette, visible de près
varying vec3 brume;
varying vec3 passe;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - centre_planete;
	float e = distance(normalize(p) * RAYON, camera_ref);
	float m = smoothstep(CUSTOM0.w * 0.86, CUSTOM0.w * 0.995, e);
	VERTEX += CUSTOM0.xyz * m;
	p += CUSTOM0.xyz * m;
	altitude = length(p) - RAYON;
	haut = normalize(p);
	teinte = UV.x;
	grain = (UV.y - 0.5) * 0.16 * (1.0 - smoothstep(80.0, 330.0, e));
	jour = part_jour(haut);
	vec3 o = CAMERA_POSITION_WORLD - centre_planete;
	vec3 v = p - o;
	float l = length(v);
	vec3 reste;
	brume = atmosphere(o, v / l, l, 0.28, 5, reste);
	float t = voile_tempete(l);
	brume = mix(brume, couleur_poussiere(), t);
	passe = reste * (1.0 - t);
}

void fragment() {
	// Normale de la facette : le style low-poly, sans rien stocker.
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	n = dot(n, VIEW) < 0.0 ? -n : n;
	NORMAL = n;
	vec3 nm = mat3(INV_VIEW_MATRIX) * n;
	float plat = dot(nm, normalize(haut));

	vec3 creux = vec3(0.12, 0.30, 0.36);
	vec3 plaine = mix(vec3(0.16, 0.46, 0.36), vec3(0.42, 0.52, 0.24), teinte);
	vec3 colline = mix(vec3(0.62, 0.42, 0.22), vec3(0.55, 0.30, 0.24), teinte);
	vec3 roche = mix(vec3(0.33, 0.25, 0.36), vec3(0.42, 0.31, 0.33), teinte);
	vec3 neige = vec3(0.88, 0.86, 0.92);
	float a = altitude + (teinte - 0.5) * 22.0;
	vec3 c = mix(creux, plaine, smoothstep(-32.0, -14.0, a));
	c = mix(c, colline, smoothstep(22.0, 46.0, a));
	c = mix(c, roche, smoothstep(75.0, 110.0, a));
	c = mix(c, neige, smoothstep(128.0, 146.0, a) * smoothstep(0.62, 0.78, plat));
	c = mix(roche, c, smoothstep(0.70, 0.86, plat));

	c *= 1.0 + grain;

	vec3 ambiance = mix(vec3(0.030, 0.038, 0.075), vec3(0.20, 0.25, 0.34), jour) * (0.72 + 0.28 * plat);
	ALBEDO = c * passe;
	EMISSION = c * ambiance * passe + brume;
	ROUGHNESS = 1.0;
}

void light() {
	float f = max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) { f *= jour; }
	DIFFUSE_LIGHT += LIGHT_COLOR * f / PI;
}
