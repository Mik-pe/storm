#version 450
layout(set=0,binding=3,std430) readonly buffer FragmentData { uvec4 prefix; uint data[]; } fragment;
layout(set=0,binding=11,std430) readonly buffer ComputeData { uint result; uint tail[]; } prior;
layout(location=0) in float red;
layout(location=0) out vec4 color;
void main() {
    color = vec4(red, float(fragment.data.length()) / 16.0, float(prior.result) / 128.0, 1.0);
}
