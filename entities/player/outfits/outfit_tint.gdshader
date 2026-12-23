// Dyes a character's clothes in the color of the outfit (traje) they wear.
// Skin, outlines and very dark pixels keep their colors.
shader_type canvas_item;

uniform vec4 tint : source_color = vec4(1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.0;

vec3 rgb_to_hsv(vec3 c) {
	vec4 k = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, k.wz), vec4(c.gb, k.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

void fragment() {
	vec4 c = COLOR;  // the drawing's pixel already, the texture is in it
	vec3 hsv = rgb_to_hsv(c.rgb);
	float lum = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	bool skin = hsv.x > 0.04 && hsv.x < 0.12 && hsv.y > 0.2 && hsv.y < 0.65 && hsv.z > 0.6;
	float k = (skin || lum < 0.12) ? 0.0 : strength;
	vec3 dyed = clamp(lum * tint.rgb * 1.6, 0.0, 1.0);
	COLOR.rgb = mix(c.rgb, dyed, k);
}
