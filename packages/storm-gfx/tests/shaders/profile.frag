#version 450
layout(location=0) in vec4 color;
layout(set=0,binding=3,std140) uniform Params { mat4 transform; vec4 shift; } params;
layout(set=0,binding=2) uniform sampler2D map1;
layout(set=0,binding=5) uniform sampler2D map2;
layout(location=0) out vec4 first;
layout(location=1) out vec4 second;
layout(location=2) out vec4 third;
layout(location=3) out vec4 fourth;
void main() {
    first = color;
    second = texture(map1, vec2(0.5));
    third = texture(map2, vec2(0.5));
    fourth = params.shift;
}
