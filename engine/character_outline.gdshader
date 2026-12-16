shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
uniform float width : hint_range(0.0,0.02) = 0.004;
uniform vec4 ink : source_color = vec4(0.026,0.039,0.065,1.0);
void vertex() { VERTEX += NORMAL * width; }
void fragment() { ALBEDO = ink.rgb; }
