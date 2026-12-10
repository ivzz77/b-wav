shader_type canvas_item;

uniform float radius = 0.2;
uniform vec4 outline_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float outline_radius = 0.1;
uniform float aa = 0.01;
uniform vec2 focal = vec2(0.5, 0.5);

void fragment() {
	float d = radius - length(UV - focal);

	vec4 col = mix(outline_color, COLOR, smoothstep(outline_radius, outline_radius + aa, d));
	COLOR = col * smoothstep(0.0, aa, d);
}
