shader_type canvas_item;

// Renderer: based on https://www.shadertoy.com/view/3f2Sz3 by Muhammad Ahmad (Unlicense)
// Scene: menger sponge infinite dive into it
// Tonemapper: agx from https://www.shadertoy.com/view/cd3XWr

#define PI 3.14159265358979323846

// ao
const int ambient_occlusion_steps = 2;
const float ambient_occlusion_radius = 0.8;
const float ambient_occlusion_darkness = 1.0;

const float vignette_strength = 0.2;
const float vignette_radius = 0.925;

// glow
const float glow_intensity = 0.621901;
const vec3 glow_color = vec3(1.0);
const float glow_threshold = 40.0;
const float glow_falloff = 1.505;
const bool super_glow = false;
const bool glow = false;

// fog
const vec3 fog_color = vec3(0.0);
const float fog_density = 0.06;
const float fog_falloff = 1.6;

// shadows
const float self_shadow_bias = 0.01;
const float shadow_darkness = 0.35;
const float shadow_softness = 5.0;
const float min_step_size = 0.15;
const int shadow_steps = 4;

const vec3 tonemap = vec3(420, 110, 165) / 255.0;

const float light_intensity = 2.6;
const vec3 light1_position = vec3(0.45, 0.35, 1.6);
const vec3 light2_position = vec3(-0.4, -0.3, -0.6);
const vec3 light1_color = vec3(1.0);
const vec3 light2_color = vec3(0.55);

// rendering
const int iterations = 4;
uniform int max_steps = 20;
uniform float ambient_light = 0.06;
uniform float max_distance = 40.0;
const float surface_distance = 0.00008 * 3.0;
const float raystep_multiplier = 1.0 * 0.9;

uniform vec3 palette_color1 = vec3(0.95);
uniform vec3 palette_color2 = vec3(0.03);
uniform vec3 bg_color = vec3(0.0);

uniform float refraction_intensity = 1.0;
uniform float refraction_sharpness = 8.0;

uniform float zoom_speed = 0.12; // x3 zooms per second
uniform float world_scale = 5.0; // 1 fractal unit = 3 world units
uniform vec3 dive_center = vec3(1.0); // where the tunnels cross, the sponge is self similar around here
uniform float camera_back = 2.4; // how far behind the crossing the camera sits (world units)

// menger sponge sdf :d
vec2 map(vec3 q) {
	float f = 0.95; // fract(TIME * 0.2); // fract(TIME * zoom_speed);
	float k = pow(3.0, -f);
	vec3 p = dive_center + (q / world_scale - dive_center) * k;

	float d = -1e5;
	float s = 1.0;
	float trap = 0.0;

	for (int i = 0; i <= iterations; i++) {
		vec3 a = abs(fract(p * s * 0.5) * 2.0 - 1.0);
		//vec3 a = abs(mod(p * s, 2.0) - 1.0); // menger sponge DE
		float cross_dist = max(min(a.x, a.y), min(max(a.x, a.y), a.z));

		float w = 1.0;
		if (i == 0) w = 1.0 - f;
		if (i == iterations) w = f;

		// did we hit one of the 27 cubes
		float c = (w / 3.0 - cross_dist) / s;
		if (c > d) {
			d = c;
			trap = float(i) - f; // which iteration were we on?
		}
		
		s *= 3.0;
	}

	trap = clamp((trap + 1.0) / float(iterations + 1), 0.0, 1.0);
	return vec2(trap, d * world_scale / k);
}

// shoutouts to ahmad's raymarcher implementation
vec3 ray_marcher(vec3 ro, vec3 rd) {
	float dfo = 0.0;
	float orbit_trap = 0.0;
	float total_marches = 0.0;

	for (int i = 0; i < max_steps; i++) {
		float point_distance = map(ro + rd * dfo).y; // only distance here
		total_marches += 1.0;
		if (abs(point_distance) < surface_distance * (1.0 + dfo * 4.0) || dfo > max_distance) break;
		dfo += point_distance * raystep_multiplier;
	}

	// grab the orbit trap once at the hit instead of every step
	if (dfo <= max_distance) { orbit_trap = map(ro + rd * dfo).x; }
	if (super_glow && dfo < max_distance) { total_marches = float(max_steps); }

	return vec3(dfo > max_distance ? 0.0 : orbit_trap, dfo, total_marches);
}

// taken from the shadertoy renderer
vec3 get_light(vec3 p, vec3 rd, vec3 ro, vec3 light_pos, vec3 light_color, vec3 normal) {
	vec3 to_light = normalize(light_pos - p);
	float light = light_intensity * clamp(dot(to_light, normal), 0.0, 1.0);
	light /= 1.0 + 0.15 * dot(light_pos - p, light_pos - p); // falloff so the tunnel gets dark ahead
	light *= shadow_darkness;

	vec3 reflection = reflect(to_light, normal);
	float specular = pow(max(dot(reflection, rd), 0.0), refraction_sharpness);
	light *= max(specular * refraction_intensity, 1.0);

	return max(light_color * light, ambient_light);
}

// difference between pts method instead, the one w/ reduced taps
vec3 calculate_normal(vec3 p) {
	float h = 0.001 * 0.5773;
	vec2 e = vec2(1.0, -1.0);
	return normalize(
		e.xyy * map(p + e.xyy * h).y +
		e.yyx * map(p + e.yyx * h).y +
		e.yxy * map(p + e.yxy * h).y +
		e.xxx * map(p + e.xxx * h).y
	);
}

// yea ik im doing the naive check the geo method but im not doing
// a full ao hemisphere for this lol
float calculate_ambient_occlusion(vec3 p, vec3 normal) {
	float occlusion = 0.0;
	float weight = 1.0 / float(ambient_occlusion_steps);
	for (int i = 0; i < ambient_occlusion_steps; i++) {
		float ao_scale = float(i + 1) / float(ambient_occlusion_steps);
		vec3 sample_point = p + normal * ao_scale * ambient_occlusion_radius;
		float d = map(sample_point).y;
		occlusion += max(ambient_occlusion_radius * ao_scale - d, 0.0) * weight / ambient_occlusion_radius;
	}
	return 1.0 - clamp(occlusion * ambient_occlusion_darkness, 0.0, 1.0);
}

// taken from the shadertoy renderer
vec3 render(vec3 ray_origin, vec3 ray_dir, vec2 screen_uv) {
	vec3 data = ray_marcher(ray_origin, ray_dir);
	float orbit_trap = data.x;
	float dfo = data.y;
	float total_marches = data.z;
	vec3 palette_color = mix(palette_color1, palette_color2, orbit_trap);
	vec3 final_color;
	float vignette = smoothstep(vignette_radius, vignette_radius - vignette_strength, length(screen_uv - vec2(0.5)));

	if (dfo >= max_distance) {
		final_color = bg_color * vignette;
	} else {
		vec3 p = ray_origin + ray_dir * dfo;
		vec3 normal = calculate_normal(p);

		float ao = max(calculate_ambient_occlusion(p, normal), 0.0);
		vec3 light1 = get_light(p, ray_dir, ray_origin, ray_origin + light1_position, light1_color, normal);
		vec3 light2 = get_light(p, ray_dir, ray_origin, ray_origin + light2_position, light2_color, normal);

		final_color = palette_color * ao * (light1 + light2) * vignette;
	}

	if (glow && total_marches * raystep_multiplier > glow_threshold) {
		float final_glow_intensity = (glow_intensity - 0.2) * smoothstep(glow_threshold, float(max_steps + 10), total_marches * raystep_multiplier);
		final_color += glow_color * 3.0 * pow(final_glow_intensity, glow_falloff);
	}

	float fog_distance = min(dfo, max_distance);
	float fog_amount = 1.0 - exp(-fog_density * fog_distance);
	final_color = mix(final_color, fog_color, pow(fog_amount, fog_falloff));

	return final_color;
}

// taken from the shadertoy renderer
mat3 setCamera(vec3 rot) {
	float cx = cos(rot.x), sx = sin(rot.x);
	float cy = cos(rot.y), sy = sin(rot.y);
	float cz = cos(rot.z), sz = sin(rot.z);
	mat3 yawMat = transpose(mat3(vec3(cy, 0, sy), vec3(0, 1, 0), vec3(-sy, 0, cy)));
	mat3 pitchMat = transpose(mat3(vec3(1, 0, 0), vec3(0, cx, -sx), vec3(0, sx, cx)));
	mat3 rollMat  = transpose(mat3(vec3(cz, -sz, 0), vec3(sz, cz, 0), vec3(0, 0, 1)));
	return yawMat * pitchMat * rollMat;
}

vec3 agxDefaultContrastApprox(vec3 x) {
	vec3 x2 = x * x;
	vec3 x4 = x2 * x2;
	return + 15.5 * x4 * x2 - 40.14 * x4 * x + 31.96 * x4 - 6.868 * x2 * x + 0.4298 * x2 + 0.1191 * x - 0.00232;
}

vec3 agx(vec3 val) {
	const mat3 agx_mat = mat3(
		vec3(0.842479062253094, 0.0423282422610123, 0.0423756549057051),
		vec3(0.0784335999999992,  0.878468636469772,  0.0784336),
		vec3(0.0792237451477643, 0.0791661274605434, 0.879142973793104));

	const float min_ev = -12.47393f;
	const float max_ev = 4.026069f;
	val = agx_mat * val;
	val = clamp(log2(val), min_ev, max_ev);
	val = (val - min_ev) / (max_ev - min_ev);
	val = agxDefaultContrastApprox(val);

	return val;
}

void fragment() {
	vec2 iResolution = 1.0 / SCREEN_PIXEL_SIZE.xy;
	vec2 uv = FRAGCOORD.xy / iResolution.xy;
	vec2 p = (2.0 * FRAGCOORD.xy - iResolution.xy) / iResolution.y;
	p.y = -p.y;

	vec3 rot = vec3(0.12 * sin(TIME * 0.23), 0.15 * sin(TIME * 0.17), TIME * 0.08);
	mat3 camMat = setCamera(rot);
	vec3 rd = camMat * normalize(vec3(p, 1.6));

	// camera sits in the tunnel that leads to dive_center. that line is empty at every scale,
	// so the camera never clips into the sponge
	float period = 2.0 * world_scale / pow(3.0, -0.95);
	vec3 pos = dive_center * world_scale - vec3(0.0, 0.0, mod(camera_back * TIME * zoom_speed, period));

	vec3 col = render(pos, rd, uv);
	col = col * 0.5 / (2.5 + col);
	col = pow(col, vec3(0.4545));
	col = vec3(dot(col, vec3(0.299, 0.587, 0.114))); // keep it black and white

	COLOR *= vec4(agx(col * tonemap * 0.05), 1.0);
}