#version 450
#extension GL_GOOGLE_include_directive : require
#include "light.glsl"
// Shadow pass: project with the light's view-projection and hand the distance
// along the light direction to the fragment stage.
layout(push_constant, std430) uniform Push {
    mat4 model;
} push;

layout(location = 0) in vec3 position;
layout(location = 1) in vec3 normal;

layout(location = 0) out float light_distance;

void main() {
    vec4 world = push.model * vec4(position, 1.0);
    light_distance = dot(world.xyz, light.light_dir_c.xyz) - light.light_dir_c.w;
    gl_Position = light.light_vp * world;
}
