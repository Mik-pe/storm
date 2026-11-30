layout(set = 0, binding = 1, std140) uniform Light {
    mat4 light_vp;       // sun view-projection
    vec4 light_dir_c;    // xyz towards the sun, w = dot(light_origin, dir)
    vec4 sun_direction;  // xyz towards the sun, w = intensity
    vec4 sun_color;      // rgb, w = diffuse_fill
    vec4 zenith;
    vec4 horizon;
} light;
