shader_type canvas_item;
// The body gets dark and goes away pixel by pixel.

uniform float gone : hint_range(0.0, 1.0) = 0.0;

float noise(vec2 pixel) {
	return fract(sin(dot(pixel, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	COLOR.rgb *= 1.0 - 0.5 * gone;
	// Two by two pixels of the drawing.
	if (noise(floor(UV / TEXTURE_PIXEL_SIZE * 0.5)) < gone) {
		COLOR.a = 0.0;
	}
}
