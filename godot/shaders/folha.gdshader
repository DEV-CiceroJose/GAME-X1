shader_type spatial;
render_mode cull_disabled;
uniform sampler2D desenho : source_color, filter_linear_mipmap;
// no modo Compatibilidade o Godot trata a cor dos vértices como sRGB; a nossa já vem linear, então desfaz a conversão
vec3 cor_certa(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return mix(c * 12.92, 1.055 * pow(max(c, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
#else
	return c;
#endif
}

void fragment() {
	vec4 c = texture(desenho, UV);
	ALBEDO = c.rgb * cor_certa(COLOR.rgb);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 0.8, 0.0, 0.0)).xyz + NORMAL * 0.45);
}
