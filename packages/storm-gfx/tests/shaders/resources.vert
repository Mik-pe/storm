#version 450
layout(location = 1) in vec2 position;
layout(location = 4) in vec2 uv;
layout(location = 9) in float gain;

layout(location = 0) out vec2 sample_uv;
layout(location = 1) out float sample_gain;

void main() {
    gl_Position = vec4(position, gain, 1.0);
    sample_uv = uv;
    sample_gain = gain;
}
