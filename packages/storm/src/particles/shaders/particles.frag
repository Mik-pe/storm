#version 450
layout(location = 0) in vec2 surface_uv;
layout(location = 1) in vec4 surface_tint;
layout(location = 2) flat in vec3 surface_profile;
layout(location = 0) out vec4 color;

float rim(float r2) {
    return 1.0 - smoothstep(0.35, 1.0, r2);
}

float smoke_density(vec2 p, float r2, float age, float phase) {
    vec2 footprint = fwidth(p);
    if (r2 >= 1.0) return 0.0;
    float pixel_span = max(footprint.x, footprint.y);
    // Advect two scales of directional noise at different speeds. Curl the
    // fine folds with the broad field so the structure does not tile.
    vec3 broad = sin(mat2x3(vec3(6.5, -4.4, 2.1), vec3(3.2, 5.8, -7.0)) * p +
                     vec3(1.0, -2.0, 3.0) * phase + vec3(-3.1, 2.2, 4.3) * age);
    vec2 curled = p + 0.16 * broad.yz;
    vec2 fine = sin(mat2(11.0, -14.0, 7.0, 13.0) * curled +
                    vec2(-2.0, 3.0) * phase + vec2(6.3, -6.1) * age);
    float broad_weight = 1.0 - smoothstep(0.16, 0.42, pixel_span);
    float fine_weight = 1.0 - smoothstep(0.07, 0.18, pixel_span);
    float folds = broad_weight * dot(broad, vec3(0.43, 0.34, 0.23)) + 0.33 * fine_weight * fine.x * fine.y;
    float density = smoothstep(-0.50, 0.72, folds);
    return rim(r2) * density * mix(0.24, 1.0, density);
}

void main() {
    vec2 p = 2.0 * surface_uv - 1.0;
    float r2 = dot(p, p);
    float brightness;
    float core;
    if (surface_profile.x < 0.5) {
        brightness = smoke_density(p, r2, surface_profile.y, surface_profile.z);
        core = 0.0;
    } else if (surface_profile.x < 1.5) {
        core = exp2(-26.0 * r2);
        brightness = (0.60 * exp2(-4.8 * r2) + 0.40 * core) * rim(r2);
    } else if (surface_profile.x < 2.5) {
        float head = surface_profile.y;
        float t = min(surface_uv.x / head, 1.0);
        float cap = max(surface_uv.x - head, 0.0) / max(1.0 - head, 0.00001);
        float width = mix(0.10, 1.0, t);
        float cross_section = p.y / width;
        float distance2 = cross_section * cross_section + cap * cap;
        core = t * t * exp2(-12.0 * distance2);
        brightness = t * (0.65 * exp2(-3.8 * distance2) + 0.35 * core) * rim(distance2);
    } else {
        float cross_section = p.y * p.y;
        float end_fade = smoothstep(0.0, 0.12, surface_uv.x) * (1.0 - smoothstep(0.975, 1.0, surface_uv.x));
        core = exp2(-25.0 * cross_section);
        brightness = (0.48 * exp2(-3.4 * cross_section) + 0.52 * core) * rim(cross_section) * end_fade;
    }
    vec3 tint = max(surface_tint.rgb, 0.0);
    float peak = max(tint.r, max(tint.g, tint.b));
    color = vec4(mix(tint, vec3(peak), 0.35 * core), surface_tint.a * brightness);
}
