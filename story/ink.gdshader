shader_type canvas_item;
void fragment() {
    float tone = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
    COLOR.rgb = vec3(tone);
}
