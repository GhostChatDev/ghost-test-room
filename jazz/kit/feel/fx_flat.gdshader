shader_type canvas_item;
// A picture as one flat shape: every row in the colour it is drawn with, every second one darker by `rows`.
uniform float rows = 0.72;
varying vec4 tone;
varying float line;

void vertex() {
	tone = COLOR;
	line = VERTEX.y;
}

void fragment() {
	float shape = step(0.4, texture(TEXTURE, UV).a);
	COLOR = vec4(tone.rgb * mix(1.0, rows, mod(floor(line), 2.0)), tone.a * shape);
}
