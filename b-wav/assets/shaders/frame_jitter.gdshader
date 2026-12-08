shader_type canvas_item;

uniform sampler2D screen_texture: hint_screen_texture, filter_nearest;
uniform float jitter_strength: hint_range(0.0, 50.0) = 12.0;
uniform float fps: hint_range(1.0, 60.0) = 8.0;
uniform float noise_scale: hint_range(0.001, 0.2) = 0.02;
uniform float noise_speed: hint_range(0.1, 10.0) = 1.5;
uniform float invert_amount: hint_range(0.0, 1.0) = 1.0;
uniform vec4 tint_color: source_color = vec4(1.0, 1.0, 1.0, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);

	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));

	float res = mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
	return res * 2.0 - 1.0;
}

void vertex() {
	float stepped_time = floor(TIME * fps) / fps;
	vec2 time_offset = vec2(stepped_time * noise_speed, stepped_time * noise_speed * 0.7);
	vec2 sample_pos = (VERTEX * noise_scale) + time_offset;
	
	// woooow
	vec2 offset = vec2(
		value_noise(sample_pos),
		value_noise(sample_pos + vec2(43.1, 17.8))
	);
    
	VERTEX += offset * jitter_strength;
}

void fragment() {
	vec4 bg = texture(screen_texture, SCREEN_UV);
	vec3 inverted = 1.0 - bg.rgb;
	vec3 final_rgb = mix(bg.rgb, inverted, invert_amount) * tint_color.rgb;
	vec4 self_tex = texture(TEXTURE, UV);
	COLOR = vec4(final_rgb, self_tex.a * COLOR.a);
}
