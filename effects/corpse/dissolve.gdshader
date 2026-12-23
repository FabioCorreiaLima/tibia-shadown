shader_type canvas_item;
// The body goes away pixel by pixel, each one glowing like an ember before it.

uniform float gone : hint_range(0.0, 1.0) = 0.0;
uniform vec3 ember : source_color = vec3(0.95, 0.45, 0.15);
const float GLOW = 0.1;

float noise(vec2 pixel) {
	return fract(sin(dot(pixel, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	// Two by two pixels of the drawing.
	float turn = noise(floor(UV / TEXTURE_PIXEL_SIZE * 0.5));
	float left = turn - gone * (1.0 + GLOW);
	COLOR.rgb *= 1.0 - 0.5 * gone;
	if (gone > 0.0 && left < 0.0) {
		COLOR.rgb = ember;
	}
	if (left < -GLOW) {
		COLOR.a = 0.0;
	}
}
