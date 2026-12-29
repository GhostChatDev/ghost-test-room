shader_type canvas_item;
// The picture of who is hit as one white shape, a little bigger round `middle`.
uniform vec4 colour : source_color = vec4(1.0);
uniform vec2 middle;
uniform float grow = 1.0;

void vertex() {
	VERTEX = middle + (VERTEX - middle) * grow;
}

void fragment() {
	COLOR = vec4(colour.rgb, step(0.4, COLOR.a));
}
