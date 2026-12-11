shader_type canvas_item;

uniform float outline_width = 0.027;
uniform vec4 outline_color : source_color = vec4(0.87, 0.42, 0.68, 1.0);
uniform vec4 inner_color : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float margin = 0.035;
uniform float fill_level : hint_range(0.0, 1.0) = 0.4;
uniform vec4 fill_color : source_color = vec4(0.87, 0.42, 0.68, 1.0);
uniform vec4 gap_color : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float liquid_outline = 0.023;
uniform float tilt = 0.0;
uniform float wave_speed = 3.0;
uniform float wave_amplitude = 0.012;
uniform float wave_frequency = 18.0;

// capsule sdf from projecting along y
float sd_capsule(vec2 p, float h, float r) {
	p.y -= clamp(p.y, -h, h);
	return length(p) - r;
}

// smoothfor aa
float cov(float d, float aa) {
	return clamp(0.5 - d / aa, 0.0, 1.0);
}

vec4 over(vec4 dst, vec4 src, float c) {
	float a = src.a * c;
	float out_a = a + dst.a * (1.0 - a);
	return vec4((src.rgb * a + dst.rgb * dst.a * (1.0 - a)) / max(out_a, 0.0), out_a);
}

void fragment() {
	vec2 duv = fwidth(UV);
	float aspect = duv.y / duv.x;
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	p.y = -p.y;
	
	float aa = length(fwidth(p));
	float r = min(aspect, 1.0) * 0.5 - 0.008;
	float h = max(0.5 - 0.008 - r, 0.0);
	float d_cap = sd_capsule(p, h, r);
	float d_in = sd_capsule(p, h, r - outline_width - margin);

	// liquid + capsule params
	float top = h + r - outline_width - margin;
	float extra = wave_amplitude * 2.0 + liquid_outline + 0.004;
	vec2 origin = vec2(0.0, mix(-top - extra, top + extra, fill_level));
	vec2 n = vec2(sin(tilt), cos(tilt));
	float s = dot(p - origin, vec2(n.y, -n.x));
	float wave = wave_amplitude * sin(s * wave_frequency + TIME * wave_speed);
	float d_liq = max(d_in, dot(p - origin, n) - wave);

	// also do the sick stripes
	float k = (p.x - p.y) * 0.7071 / 0.06;
	float stripe = cov((abs(fract(k) - 0.5) - 0.22) / fwidth(k), 1.0);
	float inner = cov(d_liq + liquid_outline, aa);

	vec4 col = over(vec4(0.0), inner_color, cov(d_cap, aa));
	col = over(col, gap_color, inner);
	col = over(col, fill_color, inner * stripe);
	col = over(col, fill_color, cov(d_liq, aa) * (1.0 - inner));
	col = over(col, outline_color, cov(d_cap, aa) * (1.0 - cov(d_cap + outline_width, aa)));
	COLOR = col;
}