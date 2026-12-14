shader_type spatial;
// Sprint 07 (M6 experimental TOON look): quantized diffuse bands + halftone dots in shadow
// + fresnel edge darkening. One cheap spatial shader; per-instance `base_color` keeps the
// muted comic palette. Used by the look stress-shot scene mode 3 (owner-pick pending).

uniform vec4 base_color : source_color = vec4(0.6, 0.52, 0.45, 1.0);
uniform vec4 shadow_color : source_color = vec4(0.3, 0.27, 0.38, 1.0);
uniform vec4 rim_color : source_color = vec4(0.08, 0.07, 0.1, 1.0);
uniform float halftone_scale = 26.0;

varying vec2 uv_pos;


void vertex() {
	uv_pos = UV;
}


void fragment() {
	float rim = 1.0 - abs(dot(NORMAL, VIEW));
	float rim_edge = smoothstep(0.55, 0.95, rim);
	ALBEDO = mix(base_color.rgb, rim_color.rgb, rim_edge * 0.85);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}


void light() {
	float nd = dot(NORMAL, LIGHT);
	float band = smoothstep(-0.25, 0.55, nd);
	// Halftone dots grow in the shadow band (per-face UV pattern).
	vec2 gv = fract(uv_pos * halftone_scale);
	float dot_mask = step(0.72, gv.x * gv.y);
	float halftone = 1.0 - (1.0 - band) * dot_mask * 0.35;
	// Shade floor keeps shadow sides readable; cool tint + tuned exposure (probe-caught blowout).
	float shade = mix(0.32, 1.0, band);
	vec3 tint = mix(vec3(0.72, 0.68, 0.85), vec3(1.0), band);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * shade * halftone * tint * 0.4;
}
