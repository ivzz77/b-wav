shader_type canvas_item;

uniform float ratio = 1.0;
uniform float radius = 0.2;
uniform float thickness = 0.05;
uniform float aa = 0.01;
uniform vec4 outline_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 inner_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void fragment() {
	const vec2 a = vec2(0.5);
	vec2 p = UV * vec2(ratio, 1.0);
	vec2 ba = vec2(ratio - radius, radius) - a;
	
	// lol its projection
	float inv_ba2 = 1.0 / max(dot(ba, ba), 1e-6);
	float t = clamp(dot(p - a, ba) * inv_ba2, 0.0, 1.0);
	
	float d = mix(0.5, radius, t) - length(p - (a + ba * t));
	vec4 col = mix(outline_color, inner_color, smoothstep(thickness, thickness + aa, d));
	COLOR = col * smoothstep(0.0, aa, d);
}
