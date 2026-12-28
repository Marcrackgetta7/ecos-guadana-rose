shader_type canvas_item;

uniform vec4 outline_color : source_color = vec4(1.0, 0.165, 0.522, 1.0);
uniform float outline_width : hint_range(0.0, 3.0) = 1.0;
uniform float pulse_speed : hint_range(0.0, 10.0) = 4.0;
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void fragment() {
	vec4 base = texture(TEXTURE, UV) * COLOR;
	vec2 px = TEXTURE_PIXEL_SIZE * outline_width;

	float a_up = texture(TEXTURE, UV + vec2(0.0, -px.y)).a;
	float a_down = texture(TEXTURE, UV + vec2(0.0, px.y)).a;
	float a_left = texture(TEXTURE, UV + vec2(-px.x, 0.0)).a;
	float a_right = texture(TEXTURE, UV + vec2(px.x, 0.0)).a;
	float neighbor = max(max(a_up, a_down), max(a_left, a_right));

	if (base.a < 0.1 && neighbor > 0.1 && outline_width > 0.0) {
		float pulse = 0.62 + 0.38 * sin(TIME * pulse_speed);
		COLOR = vec4(outline_color.rgb, outline_color.a * pulse);
	} else {
		vec3 rgb = mix(base.rgb, flash_color.rgb, flash_amount);
		COLOR = vec4(rgb, base.a);
	}
}
