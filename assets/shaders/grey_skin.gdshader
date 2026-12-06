shader_type canvas_item;
// Turns a sprite greyscale at a given brightness (players 4+).
uniform float shade = 0.7;

void fragment() {
	float g = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(vec3(g * shade), COLOR.a);
}
