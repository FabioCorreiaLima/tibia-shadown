shader_type canvas_item;

uniform float lerp_percent : hint_range(0.0, 1.0);
/** Transparent when there is no outline. */
uniform vec4 outline_color : source_color = vec4(0.0);
/** In pixels of the picture. */
uniform float outline_width = 1.0;

const int DIRECTIONS = 8;

void fragment() {
	// COLOR already holds the texture with the node's modulate, so the tint of
	// a monster or boss stays while it is not flashing.
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0), lerp_percent);
	if (outline_color.a > 0.0) {
		float around = 0.0;
		for (int i = 0; i < DIRECTIONS; i++) {
			float angle = TAU * float(i) / float(DIRECTIONS);
			around = max(around, texture(TEXTURE, UV + vec2(cos(angle), sin(angle)) * outline_width * TEXTURE_PIXEL_SIZE).a);
		}
		COLOR = mix(vec4(outline_color.rgb, around * outline_color.a), COLOR, COLOR.a);
	}
}
