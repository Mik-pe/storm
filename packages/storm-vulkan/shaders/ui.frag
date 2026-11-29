#version 450
#extension GL_GOOGLE_include_directive : require
#include "display.glsl"
layout(set = 0, binding = 0) uniform sampler2D source_image;
layout(push_constant, std430) uniform Push {
    vec4 screen;
} push;

layout(location = 0) in vec2 v_uv;
layout(location = 1) in vec4 v_color;
layout(location = 0) out vec4 out_color;

void main() {
    if (push.screen.z == 0.0) {
        float coverage = v_uv.x < 0.0 ? 1.0 : texture(source_image, v_uv).r;
        out_color = display_color(v_color.rgb, v_color.a * coverage);
        return;
    }

    // Sampling decodes sRGB textures in hardware. The vertex tint is
    // display-encoded for both modes; the product is linear.
    vec4 texel = texture(source_image, v_uv);
    vec3 tint = mix(pow((max(v_color.rgb, 0.0) + 0.055) / 1.055, vec3(2.4)),
                    v_color.rgb / 12.92, lessThanEqual(v_color.rgb, vec3(0.04045)));
    vec3 rgb = texel.rgb * tint;
    if (!srgb_attachment) {
        rgb = mix(1.055 * pow(max(rgb, 0.0), vec3(1.0 / 2.4)) - 0.055,
                  12.92 * rgb, lessThanEqual(rgb, vec3(0.0031308)));
    }
    out_color = vec4(rgb, texel.a * v_color.a);
}
