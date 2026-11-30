#version 450
#extension GL_GOOGLE_include_directive : require
#include "layout.glsl"

layout(set = 0, binding = 0, std430) readonly buffer Particles {
    Particle motes[];
};

layout(location = 0) out vec2 local;
layout(location = 1) flat out float strength;

const vec2 corners[6] = vec2[6](vec2(-1, -1), vec2(1, -1), vec2(1, 1),
    vec2(-1, -1), vec2(1, 1), vec2(-1, 1));

void main() {
    local = corners[gl_VertexIndex % 6];
    Particle mote = motes[gl_VertexIndex / 6];
    if (mote.anchor.w == 0.0) {
        gl_Position = vec4(2, 2, 2, 1);
        strength = 0.0;
        return;
    }
    vec3 position = anchor_position(mote.anchor.xyz) + mote.offset.xyz;
    float quality = mote.anchor.w;
    float flash = mote.offset.w;
    float radius = field.center_radius.w * (0.56 + 0.75 * quality + 0.62 * flash);
    vec2 direction = mote.anchor.xy + vec2(0.00001, 0.0);
    direction *= inversesqrt(max(dot(direction, direction), 0.0000000001));
    vec2 across = vec2(-direction.y, direction.x);
    float length_scale = 1.0 + 2.1 * smoothstep(0.77, 1.0, quality);
    vec2 offset = radius * (direction * local.x * length_scale + across * local.y);
    gl_Position = field.projection * vec4(position, 1.0);
    gl_Position.xy += offset * vec2(1.0, field.basis_x_aspect.w);
    strength = field.color.a * (0.10 + 0.74 * quality * quality * quality + 0.55 * flash);
}
