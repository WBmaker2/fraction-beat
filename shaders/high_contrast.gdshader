shader_type canvas_item;
// 고대비 테마 — 화면 전체의 명암·채도를 높이고 어두운 배경과 밝은 글자의 분리를 강화한다.
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform float contrast_amount = 1.35;
uniform float saturation_amount = 1.12;
uniform float lift = 0.025;

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	vec3 rgb = mix(vec3(l), c, saturation_amount);
	rgb = clamp((rgb - 0.5) * contrast_amount + 0.5 + lift, 0.0, 1.0);
	rgb = mix(rgb, smoothstep(vec3(0.0), vec3(1.0), rgb), 0.18);
	COLOR = vec4(rgb, 1.0);
}
