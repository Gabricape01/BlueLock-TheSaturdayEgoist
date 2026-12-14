shader_type spatial;
render_mode specular_disabled, cull_disabled, ambient_light_disabled;
uniform vec4 base_color : source_color = vec4(1.0);
uniform float shadow_floor : hint_range(0.0, 0.8) = 0.28;
uniform float first_threshold : hint_range(0.0, 1.0) = 0.32;
uniform float second_threshold : hint_range(0.0, 1.0) = 0.72;
void fragment() {
    ALBEDO = base_color.rgb;
    ROUGHNESS = 1.0;
    EMISSION = base_color.rgb * shadow_floor;
}
void light() {
    float n = max(dot(normalize(NORMAL), normalize(LIGHT)), 0.0);
    float band = n < first_threshold ? 0.0 : (n < second_threshold ? 0.48 : 0.85);
    DIFFUSE_LIGHT += band * ATTENUATION * LIGHT_COLOR / PI;
}
