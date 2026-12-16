shader_type spatial;
render_mode diffuse_burley, specular_disabled;
varying vec3 world_pos;
float hash21(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
void vertex(){ world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment(){
 vec2 p=world_pos.xz;
 float stripe=step(0.5,fract((p.y+22.0)/8.8));
 vec3 grass=mix(vec3(0.055,0.235,0.125),vec3(0.080,0.305,0.158),stripe);
 float pixel=length(fwidth(p));
 float grain=hash21(floor(p*95.0));
 float clump=hash21(floor(p*22.0));
 float blade=hash21(floor(p*vec2(120.0,45.0)));
 float fine=1.0-smoothstep(0.012,0.06,pixel);
 float medium=1.0-smoothstep(0.035,0.16,pixel);
 // Soft pools of light under the ceiling fixtures, without extra real-time lights.
 float pool=0.5+0.5*cos(p.y*0.8976);
 float edge=1.0-smoothstep(8.0,15.0,abs(p.x));
 float light=0.81+0.19*pool+0.10*edge;
 ALBEDO=grass*light*(1.0+fine*(0.40*(grain-0.5)+0.23*(blade-0.5))+medium*0.20*(clump-0.5));
 ROUGHNESS=0.96;
}
