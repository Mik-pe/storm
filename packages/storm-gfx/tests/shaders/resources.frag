#version 450
layout(set = 0, binding = 2) uniform sampler2D ramp;
layout(set = 0, binding = 7) uniform sampler2D channels;
layout(set = 0, binding = 11, std430) readonly buffer Values {
    uint values[32];
} computed;
layout(set = 0, binding = 13, std140) uniform Parameters {
    vec4 padding[4];
    vec4 factors;
} parameters;

layout(location = 0) in vec2 sample_uv;
layout(location = 1) in float sample_gain;
layout(location = 0) out vec4 display_color;
layout(location = 1) out vec4 linear_color;

void main() {
    float red = texture(ramp, sample_uv).r;
    float green = texture(channels, sample_uv).g;
    display_color = vec4(red * parameters.factors.x, green * sample_gain,
                         float(computed.values[31]) / 36000.0, 1.0);
    linear_color = vec4(red * parameters.factors.y, float(computed.values[0]) / 20000.0,
                        parameters.factors.w * sample_gain, 1.0);
}
