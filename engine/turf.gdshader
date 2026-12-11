shader_type spatial;
render_mode diffuse_burley, specular_disabled;
varying vec3 world_pos;
float hash21(vec2 p) {
    return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);
}
void vertex() {
    world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment() {
    vec2 p=world_pos.xz;
    float stripe=step(0.5,fract((p.y+22.0)/8.8));
    vec3 grass=mix(vec3(0.075,0.245,0.16),vec3(0.095,0.295,0.19),stripe);
    float grain=hash21(floor(p*96.0));
    float clump=hash21(floor(p*19.0));
    float fade=1.0-smoothstep(0.025,0.12,length(fwidth(p)));
    float broad=sin(p.x*0.42)*sin(p.y*0.31);
    ALBEDO=grass*(0.96+0.07*broad+fade*(0.19*(grain-0.5)+0.13*(clump-0.5)));
    ROUGHNESS=0.95;
}
