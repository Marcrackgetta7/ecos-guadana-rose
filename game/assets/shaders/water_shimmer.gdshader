shader_type canvas_item;

uniform vec4 shimmer_color : source_color = vec4(0.65, 0.95, 1.0, 0.28);
uniform float wave_speed : hint_range(0.0, 5.0) = 1.8;
uniform float wave_density : hint_range(1.0, 40.0) = 16.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV) * COLOR;
	float wave_a = sin(UV.y * wave_density * 6.28318 + TIME * wave_speed + UV.x * 3.0);
	float wave_b = sin(UV.y * wave_density * 3.7 - TIME * wave_speed * 0.65 - UV.x * 5.0);
	float band = smoothstep(0.55, 0.95, wave_a * 0.6 + wave_b * 0.4);
	vec3 rgb = mix(tex.rgb, shimmer_color.rgb, band * shimmer_color.a);
	COLOR = vec4(rgb, tex.a);
}
