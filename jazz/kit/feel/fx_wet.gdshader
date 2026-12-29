shader_type canvas_item;
// What stands over the upper edge of this strip, upside down in it: darker, broken into rows that waver.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec4 tone : source_color = vec4(0.45, 0.62, 0.85, 1.0);
uniform float shine = 0.5;       // at the edge; it goes to nothing below
uniform float deep = 24.0;       // px of the strip
uniform float waver = 1.0;       // px
uniform float clock = 0.0;
varying vec2 seen;
varying float down;

void vertex() {
	down = UV.y * deep;
	vec2 over = vec2(VERTEX.x, VERTEX.y - 2.0 * down);
	seen = (SCREEN_MATRIX * CANVAS_MATRIX * MODEL_MATRIX * vec4(over, 0.0, 1.0)).xy * 0.5 + 0.5;
}

void fragment() {
	float row = floor(down);
	float by = floor(sin(row * 1.7 + clock) * waver * (0.4 + row / deep) + 0.5);
	vec3 there = texture(screen, seen + vec2(by * SCREEN_PIXEL_SIZE.x, 0.0)).rgb;
	float how = shine * floor((1.0 - row / deep) * 4.0 + 0.99) / 4.0 * (mod(row, 3.0) == 2.0 ? 0.55 : 1.0);
	COLOR = vec4(there * tone.rgb, how);
}
