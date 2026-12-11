shader_type canvas_item;

uniform float radius = 20.0;
uniform float ring = 100.0;
uniform float size = 400.0f;
uniform float blur = 7.0;
uniform float thickness = 30.0f;

const vec3 outline_color = vec3(220.0 / 255.0, 110.0 / 255.0, 165.0 / 255.0);

float dashed_ring(vec2 uv, float R, float T, float dashCount, float dashRatio, float aa) {
	float r = length(uv);

	// ring mask using radial distance and smoothstep edges
	float halfThick = T * 0.5;
	float outerEdge = 1.0 - smoothstep(R + halfThick - aa, R + halfThick + aa, r);
	float innerEdge = smoothstep(R - halfThick - aa, R - halfThick + aa, r);
	float ringMask = outerEdge * innerEdge;

	// angle mapping from [-PI, PI] to [0, dashCount]
	float angle = atan(uv.y, uv.x) + 3.14159265;
	float dashCoord = (angle / (2.0 * 3.14159265)) * dashCount;
	float dashPhase = fract(dashCoord);

	// anti-aliased dash mask (dashRatio in 0..1 sets dash vs. gap)
	float dashMask = 1.0 - smoothstep(dashRatio - aa, dashRatio + aa, dashPhase);

	return ringMask * dashMask;
}

vec2 rotate(vec2 p, float R) {
	float c = cos(R);
	float s = sin(R);
	return vec2(p.x * c - p.y * s, p.y * c + p.x * s);
}

void fragment() {
	vec2 relative_uv = rotate(UV - vec2(0.5), TIME);
	vec2 coords = relative_uv * size;
	float R = length(coords);
	
	// R < radius : full
	// radius < R < radius + blur : smoothstep to 0.0
	float delta = 1.0 - smoothstep(radius, radius + blur, R);
	float breathe = abs(sin(TIME * 2.0)) * 0.5 + 0.5;
	float effThickness = thickness * breathe;
	float deltaRing = dashed_ring(relative_uv * 2.0, ring / size, effThickness / size, 8.0, 0.625, 20.0 / size) * breathe;
	delta = max(delta, deltaRing);
	
	vec3 color = mix(vec3(235.0, 235.0, 255.0) / 255.0, outline_color, min(smoothstep(radius, radius + blur, R) * 10.0, 1.0));
	COLOR *= vec4(color, delta);
}