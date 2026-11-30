struct Particle {
    vec4 anchor;    // Unit ellipsoid coordinates and nonzero seeded luminance.
    vec4 offset;    // World-space displacement from the analytic anchor and burst energy.
    vec4 velocity;
};

layout(set = 0, binding = 1, std140) uniform FieldParameters {
    mat4 projection;
    vec4 color;
    vec4 center_radius;
    vec4 basis_x_aspect;
    vec4 basis_y_dt;
    vec4 basis_z_influence;
    vec4 axis_attraction;
    vec4 attractor_swirl;
    vec4 impulse;
    uvec4 seed_reset;
} field;

vec3 anchor_position(vec3 anchor) {
    return field.center_radius.xyz + field.basis_x_aspect.xyz * anchor.x
        + field.basis_y_dt.xyz * anchor.y + field.basis_z_influence.xyz * anchor.z;
}
