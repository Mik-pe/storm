#version 450
layout(set=0,binding=15,std430) readonly buffer VertexData { uvec4 data[]; } vertices;
layout(location=0) out float red;
const vec2 positions[3] = vec2[3](vec2(-1,-1),vec2(3,-1),vec2(-1,3));
void main() {
    gl_Position = vec4(positions[gl_VertexIndex], 0, 1);
    red = float(vertices.data.length()) / 16.0;
}
