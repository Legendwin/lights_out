shader_type canvas_item;

uniform vec4 ambient_color : source_color = vec4(0.15, 0.18, 0.24, 1.0);
uniform float ambient_strength : hint_range(0.0, 2.0) = 0.25;
uniform float light_radius : hint_range(16.0, 1200.0) = 360.0;
uniform float falloff_power : hint_range(0.5, 4.0) = 1.1;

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
	float dist = distance(world_pos, LIGHT_POSITION.xy);
	float atten = clamp(1.0 - (dist / max(light_radius, 1.0)), 0.0, 1.0);
	atten = pow(atten, falloff_power);

	float cone = 1.0;
	vec2 to_frag = world_pos - LIGHT_POSITION.xy;
	if (length(to_frag) > 0.001 && length(LIGHT_DIRECTION.xy) > 0.001) {
		vec2 dir_to_frag = normalize(to_frag);
		vec2 spot_dir = normalize(LIGHT_DIRECTION.xy);
		float alignment = dot(dir_to_frag, spot_dir);
		cone = mix(1.0, smoothstep(0.35, 0.85, alignment), 0.35);
	}

	vec3 lit = albedo.rgb * LIGHT_COLOR.rgb * LIGHT_ENERGY * atten * cone * 1.2;
	LIGHT += vec4(lit, albedo.a * atten * cone);
}