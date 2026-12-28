shader_type canvas_item;

uniform float glitch_strength : hint_range(0.0, 1.0) = 0.35;
uniform vec4 tint_color : source_color = vec4(1.0, 0.165, 0.522, 1.0);
uniform float scanline_alpha : hint_range(0.0, 0.5) = 0.18;

float band_hash(float n) {
	return fract(sin(n * 127.1 + 311.7) * 43758.5453123);
}

void fragment() {
	float band = floor(UV.y * 18.0);
	float tick = floor(TIME * 10.0);
	float h = band_hash(band + tick * 0.37);
	float active = step(1.0 - glitch_strength * 0.45, h);
	float shift = (h - 0.5) * 0.04 * glitch_strength * active;
	vec2 uv = vec2(UV.x + shift, UV.y);

	vec4 c_mid = texture(TEXTURE, uv) * COLOR;
	float c_r = texture(TEXTURE, uv + vec2(0.008 * glitch_strength, 0.0)).r * COLOR.r;
	float c_b = texture(TEXTURE, uv - vec2(0.008 * glitch_strength, 0.0)).b * COLOR.b;

	vec3 rgb = vec3(c_r, c_mid.g, c_b);
	float scan = sin(UV.y * 120.0 + TIME * 8.0) * 0.5 + 0.5;
	rgb = mix(rgb, tint_color.rgb, active * 0.28 * glitch_strength);
	rgb *= 1.0 - scanline_alpha * (1.0 - scan);

	COLOR = vec4(rgb, c_mid.a);
}
