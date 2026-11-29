#version 450
layout(location = 0) in vec2 surface_uv;
layout(location = 0) out vec4 color;
layout(set = 0, binding = 0) uniform sampler2D albedo;
layout(push_constant) uniform Draw { vec4 p[4]; } draw;
void main() {
    float wave = 0.5 + 0.5 * cos(6.2831853 * (surface_uv.x + draw.p[1].w));
    color = vec4(mix(draw.p[1].rgb, draw.p[2].rgb, wave), 1.0) * texture(albedo, surface_uv);
}
