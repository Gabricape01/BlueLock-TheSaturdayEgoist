shader_type spatial;
render_mode world_vertex_coords, diffuse_burley, specular_disabled, cull_disabled;
uniform vec3 impact=vec3(0.0);
uniform float age=10.0;
uniform float side=-1.0;
void vertex(){
 float depth=clamp((abs(VERTEX.z)-22.0)/1.0,0.0,1.0);
 float edge=clamp((3.66-abs(VERTEX.x))/0.45,0.0,1.0)*clamp(VERTEX.y/0.4,0.0,1.0)*clamp((2.44-VERTEX.y)/0.3,0.0,1.0);
 float r=distance(VERTEX.xy,impact.xy);
 float t=max(0.0,age-r*0.045);
 float wave=sin(t*19.0)*exp(-t*5.2)*exp(-r*r*0.65);
 VERTEX.z+=side*depth*edge*wave*0.55*step(r*0.045,age);
}
void fragment(){ ALBEDO=vec3(0.47,0.60,0.62); ROUGHNESS=0.9; }
