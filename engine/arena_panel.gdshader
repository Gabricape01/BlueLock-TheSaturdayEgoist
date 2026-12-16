shader_type spatial;
render_mode diffuse_burley;
uniform vec4 base_color : source_color=vec4(0.13,0.22,0.32,1);
varying vec3 wp;
void vertex(){ wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
void fragment(){
 vec2 p=vec2(wp.x+wp.z,wp.y);
 vec2 f=fract(p*vec2(0.5,0.55));
 float edge=min(min(f.x,1.0-f.x),min(f.y,1.0-f.y));
 float seam=smoothstep(0.004,0.019,edge);
 float rivet=1.0-smoothstep(0.012,0.022,length(vec2(min(abs(f.x-0.045),abs(f.x-0.955)),min(abs(f.y-0.075),abs(f.y-0.925)))));
 float grain=(hash(floor(p*58.0))-0.5)*(1.0-smoothstep(0.02,0.1,length(fwidth(p))));
 float light_band=0.11*sin(p.y*2.7)+0.06*sin(p.x*3.4);
 ALBEDO=base_color.rgb*(0.62+0.38*seam+light_band+grain*0.08)+vec3(0.10,0.14,0.17)*rivet;
 METALLIC=0.30; ROUGHNESS=0.53;
}
