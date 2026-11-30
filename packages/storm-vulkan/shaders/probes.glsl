layout(set = 1, binding = 5) uniform sampler2D probe_atlas;

// The atlas stores +X, -X, +Y, -Y, +Z, -Z per probe, with irradiance
// above distance data. Both rows are fetched without texture filtering.
ivec3 probe_columns(int first, vec3 dir) {
    return ivec3(first) + ivec3(0, 2, 4) + ivec3(lessThan(dir, vec3(0.0)));
}

vec3 axial_irradiance(ivec2 texel) {
    vec4 rgbe = texelFetch(probe_atlas, texel, 0);
    return rgbe.rgb * exp2(round(rgbe.a * 255.0) - 128.0);
}

float axial_visibility(ivec2 texel, float distance) {
    vec4 packed = texelFetch(probe_atlas, texel, 0);
    const vec2 be16 = vec2(65280.0, 255.0) / 65535.0;
    float excess = distance - dot(packed.rg, be16);
    if (excess <= 0.0) { return 1.0; }
    float sigma = dot(packed.ba, be16);
    float variance = sigma * sigma;
    return variance / (variance + excess * excess);
}

float probe_visibility(ivec2 texel, vec3 delta) {
    float distance = length(delta);
    if (distance <= 0.0001) { return 1.0; }
    vec3 dir = delta / distance;
    ivec3 col = probe_columns(texel.x, dir);
    int row = texel.y + 1;
    // Chebyshev visibility per lobe. Combining their means would invent
    // variance even when each direction has a consistent hit distance.
    float normalized_distance = distance * 0.5;
    vec3 visibility = vec3(axial_visibility(ivec2(col.x, row), normalized_distance),
                           axial_visibility(ivec2(col.y, row), normalized_distance),
                           axial_visibility(ivec2(col.z, row), normalized_distance));
    float visible = dot(dir * dir, visibility);
    return visible * visible * visible;
}

vec3 probe_irradiance(vec3 world_pos, vec3 normal, vec3 n_geo) {
    vec3 grid = (world_pos - draw.probe_origin.xyz) / draw.probe_origin.w;
    vec3 counts = draw.probe_counts.xyz;
    vec3 lookup = clamp(grid, vec3(0.0), counts - 1.0);
    float outside = length(grid - lookup);
    float influence = 1.0 - smoothstep(0.0, 0.5, outside);
    if (influence <= 0.0) { return vec3(0.0); }

    ivec2 size = textureSize(probe_atlas, 0);
    if (float(size.x) != 6.0 * counts.x || float(size.y) != 2.0 * counts.y * counts.z) {
        return vec3(0.0);
    }
    ivec3 first = ivec3(floor(lookup));
    vec3 fraction = lookup - vec3(first);
    vec3 n2 = normal * normal;
    vec3 irradiance = vec3(0.0);
    float support = 0.0;
    for (int i = 0; i < 8; ++i) {
        ivec3 corner = ivec3(i & 1, (i >> 1) & 1, (i >> 2) & 1);
        vec3 tri = mix(1.0 - fraction, fraction, vec3(corner));
        float weight = tri.x * tri.y * tri.z;
        if (weight <= 0.0) { continue; }
        ivec3 cell = first + corner;
        vec3 toward = vec3(cell) - grid;
        float facing = dot(n_geo, toward) / max(length(toward), 0.0001);
        weight *= smoothstep(-0.2, 0.1, facing);
        if (weight <= 0.0) { continue; }
        ivec2 texel = ivec2(6 * cell.x, 2 * (cell.y + int(counts.y) * cell.z));
        weight *= probe_visibility(texel, -toward + 0.04 * n_geo);
        if (weight <= 0.0) { continue; }
        ivec3 col = probe_columns(texel.x, normal);
        vec3 e = n2.x * axial_irradiance(ivec2(col.x, texel.y)) +
                 n2.y * axial_irradiance(ivec2(col.y, texel.y)) +
                 n2.z * axial_irradiance(ivec2(col.z, texel.y));
        irradiance += weight * e;
        support += weight;
    }

    // Normalization below this support would turn a set of almost entirely
    // occluded probes into a fully lit result.
    return irradiance * (influence / max(support, 0.25));
}
