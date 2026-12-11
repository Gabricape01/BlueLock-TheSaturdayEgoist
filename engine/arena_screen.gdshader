shader_type spatial;
render_mode unshaded;
uniform vec4 base_color : source_color=vec4(0.025,0.065,0.13,1.0);
uniform float pulse=0.0;
void fragment(){
 vec2 p=UV;
 float stripe=step(0.75,fract(p.x+p.y*0.45));
 float side=(1.0-smoothstep(0.0,0.12,p.x))+smoothstep(0.88,1.0,p.x);
 float scan=0.96+0.04*sin(p.y*390.0);
 float sweep=pow(max(0.0,1.0-abs(p.x-fract(TIME*0.09))*7.0),2.0);
 ALBEDO=(base_color.rgb+vec3(0.035,0.14,0.29)*stripe*side+vec3(0.018,0.055,0.10)*sweep+vec3(0.02,0.15,0.23)*pulse)*scan;
}
