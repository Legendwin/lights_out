shader_type canvas_item;

/*
 * Lighting Formula (per-pixel in light()):
 *   atten   = pow(clamp(1.0 - dist / max(light_radius, 1.0), 0.0, 1.0), falloff_power)
 *   to_light3 = normalize(vec3(light_world_pos - world_pos, light_height))
 *   ndotl   = max(dot(normalize(NORMAL), to_light3), 0.0)
 *   diffuse = mix(diffuse_floor, 1.0, ndotl)
 *   lit_rgb = albedo.rgb * LIGHT_COLOR.rgb * LIGHT_ENERGY * atten * cone * diffuse
 *   LIGHT  += vec4(lit_rgb, albedo.a * atten * cone * diffuse)
 */

uniform vec4 ambient_color : source_color = vec4(0.15, 0.18, 0.24, 1.0);
uniform float ambient_strength : hint_range(0.0, 2.0) = 0.25;
uniform float light_radius : hint_range(16.0, 1200.0) = 360.0;
uniform float falloff_power : hint_range(0.5, 4.0) = 1.1;
uniform float light_height : hint_range(1.0, 400.0) = 48.0;
uniform float diffuse_floor : hint_range(0.0, 1.0) = 0.25;

// Optional cone shaping (set cone_strength = 0.0 for omnidirectional lights)
uniform float cone_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec2 cone_forward = vec2(1.0, 0.0);
uniform float cone_cos_min : hint_range(-1.0, 1.0) = 0.65;
uniform float cone_cos_max : hint_range(-1.0, 1.0) = 0.92;

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 tex_color = texture(TEXTURE, UV);
	COLOR = tex_color * (ambient_color * ambient_strength);
	COLOR.a = tex_color.a;
}

void light() {
	vec4 albedo = texture(TEXTURE, UV);

	// Convert screen-space LIGHT_POSITION.xy to world space via inverse canvas/camera transform
	// when available; fallback to world_pos offset if needed.
	vec2 light_wpos = (inverse(CANVAS_MATRIX) * vec4(LIGHT_POSITION.xy, 0.0, 1.0)).xy;
	vec2 delta_2d = light_wpos - world_pos;
	float dist = length(delta_2d);

	float atten = clamp(1.0 - (dist / max(light_radius, 1.0)), 0.0, 1.0);
	atten = pow(atten, falloff_power);

	// 3D direction from pixel to light with light_height so lights above the sprite shade it
	vec3 to_light_3d = normalize(vec3(delta_2d, max(light_height, 0.001)));
	vec3 n = normalize(NORMAL);
	float ndotl = max(dot(n, to_light_3d), 0.0);
	float diffuse = mix(diffuse_floor, 1.0, ndotl);

	float cone = 1.0;
	if (cone_strength > 0.001 && dist > 0.001) {
		// Direction from light to fragment compared against cone_forward
		vec2 light_to_frag = normalize(-delta_2d);
		vec2 fwd = normalize(cone_forward);
		float align = dot(light_to_frag, fwd);
		float cone_factor = smoothstep(cone_cos_min, cone_cos_max, align);
		cone = mix(1.0, cone_factor, cone_strength);
	}

	vec3 lit = albedo.rgb * LIGHT_COLOR.rgb * LIGHT_ENERGY * atten * cone * diffuse;
	LIGHT += vec4(lit, albedo.a * atten * cone * diffuse);
}