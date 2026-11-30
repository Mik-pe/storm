#version 450
layout(location = 0) out vec2 sample_uv;

void main() {
    vec2 corners[3] = vec2[3](vec2(-1.0, -1.0), vec2(3.0, -1.0), vec2(-1.0, 3.0));
    vec2 position = corners[gl_VertexIndex];
    gl_Position = vec4(position, 0.5, 1.0);
    sample_uv = position * 0.5 + 0.5;
}
