#version 450
#extension GL_GOOGLE_include_directive : require
#include "layout.glsl"

layout(location = 0) in vec2 local;
layout(location = 1) flat in float strength;
layout(location = 0) out vec4 color;

void main() {
    float falloff = max(0.0, 1.0 - dot(local, local));
    color = vec4(field.color.rgb, min(1.0, strength * falloff * falloff));
}
