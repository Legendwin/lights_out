shader_type canvas_item;

/*
 * Lights Out — Custom 2D Lighting Formula:
 *   Total_Light = Ambient + sum_i( Diffuse_i * Attenuation_i )
 * where:
 *   Diffuse_i     = max( dot( normalize(N), normalize(L_i) ), 0.0 )
 *   Attenuation_i = clamp( 1.0 - (dist_i / radius_i)^2, 0.0, 1.0 )
 */

uniform vec4 ambient_color : source_color = vec4(0.08, 0.10, 0.16, 1.0);
uniform float ambient_strength : hint_range(0.0, 1.0, 0.01) = 0.08;
uniform float light_radius : hint_range(16.0, 1000.0, 1.0) = 280.0;
uniform float surface_z_bias : hint_range(0.05, 2.0, 0.05) = 0.45;

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 tex_col = texture(TEXTURE, UV);
	// Normal map is automatically unpacked into NORMAL by Godot when assigned;
	// fallback to (0.0, 0.0, 1.0) if no normal map is present.
	vec3 N = normalize(vec3(NORMAL.xy, max(NORMAL.z, surface_z_bias)));

	// Ambient term: Ambient
	vec3 ambient_term = ambient_color.rgb * ambient_strength;
	COLOR = vec4(tex_col.rgb * ambient_term, tex_col.a);
}

void light() {
	// Vector from fragment to light in 2D + slight Z lift for 2.5D Lambert shading
	vec2 to_light_2d = LIGHT_POSITION.xy - world_pos;
	float dist = length(to_light_2d);

	// Attenuation_i = clamp(1.0 - (dist / radius)^2, 0.0, 1.0)
	float norm_dist = clamp(dist / max(light_radius, 1.0), 0.0, 1.5);
	float attenuation = clamp(1.0 - norm_dist * norm_dist, 0.0, 1.0);

	// Lambert diffuse term: Diffuse_i = max(dot(N, L), 0.0)
	vec3 N = normalize(vec3(NORMAL.xy, max(NORMAL.z, surface_z_bias)));
	vec3 L = normalize(vec3(to_light_2d, 48.0));
	float diffuse = max(dot(N, L), 0.0);

	// Accumulate sum_i(Diffuse_i * Attenuation_i) scaled by light energy & color
	vec3 contrib = LIGHT_COLOR.rgb * LIGHT_ENERGY * diffuse * attenuation;
	LIGHT += vec4(contrib, 0.0);
}