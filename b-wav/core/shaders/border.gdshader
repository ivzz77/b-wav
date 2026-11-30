shader_type canvas_item;

// credits: https://godotshaders.com/shader/animated-selection-rectangle-marching-ants/

uniform vec4 ant_color_1: source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 ant_color_2: source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec2 rect_size = vec2(1920.0, 1080.0);
uniform float dash_count = 20.0;
uniform float dash_ratio: hint_range(0.0, 1.0) = 0.5;
uniform float ant_width = 12.0;
uniform float ant_speed = 1.0;
uniform float close_radius = 200.0;
uniform float pad_radius = 100.0;

uniform vec2 position_a;
uniform vec2 position_b;

varying vec2 world_pos;

void vertex() {
    world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	// convert ant_width into UV space using the true rect_size
	vec2 uv = UV;
	vec2 aw = vec2(ant_width) / max(rect_size, vec2(0.001));

	// check if the current pixel is within the border thickness
	vec2 in_border = step(0.5 - aw, abs(uv - 0.5));
	float border_mask = max(in_border.x, in_border.y);

	vec2 pos = uv * rect_size;
	
	// get distances for the edges for corners
	float d_top = pos.y;
	float d_right = rect_size.x - pos.x;
	float d_bottom = rect_size.y - pos.y;
	float d_left = pos.x;
	float min_d = min(min(d_top, d_bottom), min(d_left, d_right));

	// get clockwise direction depending on which edge you're in
	float dist_in_pixels = 0.0;
	if (min_d == d_top) {
		dist_in_pixels = pos.x;
	} else if (min_d == d_right) {
		dist_in_pixels = rect_size.x + pos.y;
	} else if (min_d == d_bottom) {
		dist_in_pixels = rect_size.x + rect_size.y + (rect_size.x - pos.x);
	} else {
		dist_in_pixels = 2.0 * rect_size.x + rect_size.y + (rect_size.y - pos.y);
	}

	float perimeter = 2.0 * (rect_size.x + rect_size.y);
	
	// alpha fade based on distance to position_a and position_b
	float d = max(close_radius - min(length(position_a - world_pos), length(position_b - world_pos)) + pad_radius, 0.0) / close_radius;
	float alpha = d * d;
	
	// subtraction for clockwise movement
	float phase = fract((dist_in_pixels / perimeter) * dash_count - TIME * ant_speed);
	float ant_type = step(dash_ratio, phase);

	vec4 ant_color = mix(ant_color_1, ant_color_2, ant_type);
	COLOR = border_mask * vec4(ant_color.xyz, ant_color.w * alpha);
}
