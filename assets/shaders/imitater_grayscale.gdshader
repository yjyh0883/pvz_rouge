shader_type canvas_item;

// 模仿者灰白雕像着色器：可调灰度、白化、亮度与对比度，并保留外层 modulate（受击闪白/损伤等）

varying vec4 v_modulate;

uniform float gray_strength : hint_range(0.0, 1.0) = 0.92;
uniform float whiteness : hint_range(0.0, 1.0) = 0.14;
uniform float brightness : hint_range(-1.0, 1.0) = 0.04;
uniform float contrast : hint_range(0.0, 3.0) = 1.08;
uniform vec4 tint_color : source_color = vec4(0.92, 0.94, 1.0, 1.0);

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float gray = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	vec3 mixed_gray = mix(tex.rgb, vec3(gray), gray_strength);
	vec3 whitened = mix(mixed_gray, vec3(1.0), whiteness);
	vec3 brighted = whitened + vec3(brightness);
	vec3 contrasted = (brighted - vec3(0.5)) * contrast + vec3(0.5);
	vec3 final_rgb = clamp(contrasted, vec3(0.0), vec3(1.0)) * tint_color.rgb * v_modulate.rgb;
	COLOR = vec4(final_rgb, tex.a * v_modulate.a);
}
