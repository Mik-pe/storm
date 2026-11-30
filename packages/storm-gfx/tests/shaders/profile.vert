#version 450
layout(location=0) in vec2 position;
layout(location=2) in float phase;
layout(location=7) in vec3 tint;
layout(location=10) in vec4 delta;
layout(set=0,binding=3,std140) uniform Params { mat4 transform; vec4 shift; } params;
layout(set=0,binding=8,std430) readonly buffer Colors { vec4 values[2]; } colors;
layout(set=0,binding=13) uniform sampler2D map0;
layout(location=0) out vec4 color;
void main() {
    gl_Position = params.transform * vec4(position + params.shift.xy, 0.0, 1.0);
    color = vec4(tint, phase) + delta + colors.values[1] + textureLod(map0, position, 0.0);
}
