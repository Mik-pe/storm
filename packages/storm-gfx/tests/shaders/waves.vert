#version 450
layout(location = 0) in vec3 position;
layout(location = 2) in vec2 uv;
layout(location = 0) out vec2 surface_uv;
layout(push_constant) uniform Draw { vec4 p[4]; } draw;
void main() {
    gl_Position = vec4(position.xy * draw.p[0].xy + draw.p[0].zw, position.z, 1.0);
    surface_uv = uv;
}
