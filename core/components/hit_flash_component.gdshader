shader_type canvas_item;

uniform float lerp_percent : hint_range(0.0, 1.0);

void fragment() {
	// COLOR already holds the texture with the node's modulate, so the tint of
	// a monster or boss stays while it is not flashing.
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0), lerp_percent);
}
