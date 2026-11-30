#version 450
layout(location = 0) in vec3 position;
layout(location = 1) in vec3 profile;
layout(location = 2) in vec2 uv;
layout(location = 3) in vec4 tint;
layout(location = 0) out vec2 surface_uv;
layout(location = 1) out vec4 surface_tint;
layout(location = 2) flat out vec3 surface_profile;
layout(push_constant) uniform Draw { vec4 columns[4]; } draw;

void main() {
    gl_Position = mat4(draw.columns[0], draw.columns[1], draw.columns[2], draw.columns[3]) * vec4(position, 1.0);
    surface_uv = uv;
    surface_tint = tint;
    surface_profile = profile;
}
