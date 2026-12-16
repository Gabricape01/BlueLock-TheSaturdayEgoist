shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled;
uniform vec4 base_color : source_color = vec4(1.0);
uniform float shadow_floor : hint_range(0.0,1.0) = 0.30;
void fragment() {
    ALBEDO = base_color.rgb;
    ROUGHNESS = 0.82;
    // Very subtle cool rim; the principal shading remains discrete.
    float rim = pow(1.0-clamp(dot(normalize(NORMAL),normalize(VIEW)),0.0,1.0),3.0);
    EMISSION = base_color.rgb * rim * 0.07;
}
void light() {
    float ndl = max(dot(NORMAL,LIGHT),0.0);
    float bands = shadow_floor + 0.37*smoothstep(0.25,0.31,ndl) + 0.33*smoothstep(0.68,0.74,ndl);
    DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * bands * ATTENUATION / PI;
}
