#version 450
layout(set = 0, binding = 1) uniform sampler2D display_image;
layout(set = 0, binding = 8) uniform sampler2D linear_image;
layout(location = 0) in vec2 sample_uv;
layout(location = 0) out vec4 color;

void main() {
    if (sample_uv.x < 0.5) {
        color = texture(display_image, sample_uv);
        color.b *= 64.0;
    } else {
        color = texture(linear_image, sample_uv);
        color.g *= 32.0;
    }
}
