shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
//VARIANTES
#ifdef FOGO
render_mode blend_add;
#endif
#ifdef MAO
render_mode blend_add;
global uniform float fator_mao;
#endif
#ifdef LENTE
render_mode depth_test_disabled;
global uniform float fator_mao;
#endif
uniform sampler2D desenho : source_color, filter_linear_mipmap;
// no modo Compatibilidade o Godot trata a cor dos vértices como sRGB; a nossa já vem linear, então desfaz a conversão
vec3 cor_certa(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return mix(c * 12.92, 1.055 * pow(max(c, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
#else
	return c;
#endif
}

void vertex() {
#ifdef PLACA
	// sempre de frente para a câmera; o giro vem guardado em INSTANCE_CUSTOM.x
	float t = length(MODEL_MATRIX[0].xyz);
	float g = INSTANCE_CUSTOM.x;
	vec2 q = mat2(vec2(cos(g), sin(g)), vec2(-sin(g), cos(g))) * VERTEX.xy * t;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0) + vec4(q, 0.0, 0.0));
#endif
#if defined(MAO) || defined(LENTE)
	mat4 lente = PROJECTION_MATRIX;
	lente[0][0] *= fator_mao;
	lente[1][1] *= fator_mao;
	POSITION = lente * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	POSITION.z = mix(POSITION.w, POSITION.z, 0.1);
#endif
}
void fragment() {
	vec4 c = texture(desenho, UV) * vec4(cor_certa(COLOR.rgb), COLOR.a);
	ALBEDO = c.rgb;
	ALPHA = c.a;
}
