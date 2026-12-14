shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
uniform vec4 ink : source_color = vec4(0.025, 0.035, 0.065, 1.0);
uniform float thickness : hint_range(0.0, 0.008, 0.0001) = 0.0015;
void vertex() { VERTEX += normalize(NORMAL) * thickness; }
void fragment() { ALBEDO = ink.rgb; }
