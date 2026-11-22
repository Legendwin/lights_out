shader_type canvas_item;

// Formula: Total_Light = Ambient + Sum_i( LightColor_i * Diffuse_i * Attenuation_i )
// Where:   Diffuse_i     = max(dot(N, L_i), 0.0)
//          Attenuation_i = clamp(1.0 - (dist_i / radius_i)^2, 0.0, 1.0)

uniform sampler2D normal_tex : hint_normal;
uniform vec3 ambient_color : source_color = vec3(0.08, 0.08, 0.12);
uniform float light_radius : hint_range(10.0, 1000.0) = 250.0;

varying vec3 surf_normal;

void fragment() {
	vec4 tex_color = texture(TEXTURE, UV);
	// Convert [0, 1] RGB normal map values into [-1, 1] surface normal vector
	vec3 n_map = texture(normal_tex, UV).rgb * 2.0 - 1.0;
	surf_normal = normalize(vec3(n_map.x, -n_map.y, n_map.z));

	// Base ambient term
	COLOR = vec4(tex_color.rgb * ambient_color, tex_color.a);
}

void light() {
	// Direction and distance from pixel to light in 2D
	vec3 light_vec = vec3(LIGHT_POSITION.xy - FRAGCOORD.xy, 60.0);
	float dist = length(light_vec);
	vec3 L = normalize(light_vec);

	// Lambert diffuse term using surface normal
	float diffuse = max(dot(normalize(surf_normal), L), 0.0);

	// Distance attenuation falloff
	float att = clamp(1.0 - pow(dist / light_radius, 2.0), 0.0, 1.0);

	// Accumulate diffuse * attenuation for each active light
	vec3 lit = COLOR.rgb * LIGHT_COLOR.rgb * LIGHT_ENERGY * diffuse * att;
	LIGHT = vec4(lit, LIGHT_COLOR.a);
}