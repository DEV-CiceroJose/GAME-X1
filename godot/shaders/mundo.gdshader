shader_type spatial;
//VARIANTES (materiais.gd troca esta linha por: TEX, MUNDO, CLARO, MAO, DUPLA, LEVE)
#ifdef DUPLA
render_mode cull_disabled;
#endif

// casa = retângulo do prédio (x0, z0, x1, z1): lá dentro é mais escuro e os cantos ganham sombra
global uniform vec4 casa;
global uniform float sombrear;
global uniform float fator_mao;
uniform sampler2D cor : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relevo : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D aspereza : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float rug = 0.75;
uniform float metal = 0.0;
uniform float escala = 0.5;
uniform vec3 brilho = vec3(0.0);
varying vec3 no_mundo;
varying float lado;

// no modo Compatibilidade o Godot trata a cor dos vértices como sRGB; a nossa já vem linear, então desfaz a conversão
vec3 cor_certa(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return mix(c * 12.92, 1.055 * pow(max(c, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
#else
	return c;
#endif
}

void vertex() {
	no_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lado = 1.0 - abs(normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y);
#ifdef MUNDO
	// a textura continua de um painel para o outro
	if (abs(NORMAL.x) > 0.5) { UV = no_mundo.zy; TANGENT = vec3(0.0, 0.0, 1.0); BINORMAL = vec3(0.0, -1.0, 0.0); }
	else if (abs(NORMAL.y) > 0.5) { UV = no_mundo.xz; TANGENT = vec3(1.0, 0.0, 0.0); BINORMAL = vec3(0.0, 0.0, -1.0); }
	else { UV = no_mundo.xy; TANGENT = vec3(1.0, 0.0, 0.0); BINORMAL = vec3(0.0, -1.0, 0.0); }
	UV *= escala;
#endif
#ifdef MAO
	// a arma tem lente própria (55 graus) e fica sempre na frente, sem atravessar parede
	mat4 lente = PROJECTION_MATRIX;
	lente[0][0] *= fator_mao;
	lente[1][1] *= fator_mao;
	POSITION = lente * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	POSITION.z = mix(POSITION.w, POSITION.z, 0.1);
#endif
}

void fragment() {
	ALBEDO = cor_certa(COLOR.rgb);
	ROUGHNESS = rug;
	METALLIC = metal;
	EMISSION = brilho;
	//ESP
#ifdef TEX
	ALBEDO *= texture(cor, UV).rgb;
#ifndef LEVE
	ROUGHNESS = texture(aspereza, UV).g;
	vec3 r = texture(relevo, UV).rgb;
	r.y = 1.0 - r.y;
	NORMAL_MAP = r;
#endif
#endif
	float beira = min(min(no_mundo.x - casa.x, casa.z - no_mundo.x), min(no_mundo.z - casa.y, casa.w - no_mundo.z));
	float dentro = smoothstep(-0.02, 0.12, beira) * (1.0 - smoothstep(3.02, 3.1, no_mundo.y));
	float ao = mix(1.0, 0.55 + 0.45 * smoothstep(0.0, 0.55, no_mundo.y), lado);
	ao *= mix(1.0, 0.84 * (0.72 + 0.28 * smoothstep(0.1, 1.3, beira)) * mix(1.0, 0.74 + 0.26 * smoothstep(0.0, 0.6, 3.0 - no_mundo.y), lado), dentro);
#ifdef CLARO
	ao = mix(1.0, ao, 0.3);
#endif
	AO = mix(1.0, ao, sombrear);
	AO_LIGHT_AFFECT = 0.0;
}
