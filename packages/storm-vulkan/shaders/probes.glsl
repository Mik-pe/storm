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

ivec3 probe_corner(int i) {
    return ivec3(i & 1, (i >> 1) & 1, (i >> 2) & 1);
}

float probe_trilinear(ivec3 corner, vec3 fraction) {
    vec3 tri = mix(1.0 - fraction, fraction, vec3(corner));
    return tri.x * tri.y * tri.z;
}

float probe_weight(ivec3 corner, vec3 toward, vec3 fraction, vec3 normal) {
    float facing = dot(normal, toward) / max(length(toward), 0.0001);
    return probe_trilinear(corner, fraction) * smoothstep(-0.2, 0.1, facing);
}

uint probe_read_word(ivec2 texel) {
    uvec4 b = uvec4(texelFetch(probe_atlas, texel, 0) * 255.0 + 0.5);
    return b.r | (b.g << 8) | (b.b << 16) | (b.a << 24);
}

ivec2 probe_texel(uint index, uint width) {
    return ivec2(index % width, index / width);
}

uint probe_word(uint index, uint width) {
    return probe_read_word(probe_texel(index, width));
}

uint probe_record_word(ivec2 origin, int offset, int width) {
    int x = origin.x + offset;
    int row = int(x >= width);
    return probe_read_word(ivec2(x - row * width, origin.y + row));
}

vec3 probe_point(ivec2 origin, int offset, int width) {
    return uintBitsToFloat(uvec3(probe_record_word(origin, offset, width),
        probe_record_word(origin, offset + 1, width), probe_record_word(origin, offset + 2, width)));
}

// A double-sided segment / triangle test. Comparing barycentric numerators
// avoids division and tolerates round-off at the shared edge of two triangles.
bool crosses_triangle(vec3 direction, vec3 determinant_axis, vec3 u_axis, vec3 v_axis, float t_numerator) {
    float determinant = dot(determinant_axis, direction);
    float side = determinant < 0.0 ? -1.0 : 1.0;
    float t = side * t_numerator;
    float span = abs(determinant);
    float epsilon = span * 0.00001;
    if (t <= epsilon || t >= span - epsilon) { return false; }
    float u = side * dot(u_axis, direction);
    float v = side * dot(v_axis, direction);
    return u >= -epsilon && v >= -epsilon && u + v <= span + epsilon;
}

// A complete cell contains every triangle whose bounds overlap a possible
// receiver-to-probe segment. The mask records the corners reachable by a ray.
uint reachable_probes(ivec2 size, uint start, ivec3 cage, ivec3 first,
                     vec3 grid, vec3 fraction, vec3 n_geo, out float coverage, out uint hard_visible) {
    coverage = 1.0;
    hard_visible = 0xffu;
    uint width = uint(size.x);
    uint end = width * uint(size.y);
    uint count = uint(cage.x * cage.y * cage.z);
    uint data_start = start + 1 + 2 * count;
    if (data_start > end || probe_word(start, width) != 0x4c4c4543u) { return 0u; }

    ivec3 cell = min(first, cage - 1);
    uint cell_index = uint(cell.x + cage.x * (cell.y + cage.y * cell.z));
    uint header = start + 1 + 2 * cell_index;
    uint packed = probe_word(header, width);
    uint entries = packed >> 24;
    uint list = packed & 0x00ffffffu;
    uint metadata = probe_word(header + 1, width);
    uint hard_count = (metadata >> 8) & 255u;
    uint corners = metadata & 255u;
    bool complete = entries != 255u;
    if (!complete) { entries = hard_count; }
    if (entries > 32u || hard_count > entries || (entries > 0u && (list < data_start || list > end - entries))) { return 0u; }
    if (!complete) {
        coverage = 0.0;
    } else if (corners != 255u) {
        // Adjacent cells share these corner values. Blending from them
        // matches at a face or edge, including next to an overflowing cell.
        vec3 within = clamp(vec3(first - cell) + fraction, 0.0, 1.0);
        float strength = 0.0;
        for (int i = 0; i < 8; ++i) {
            if ((corners & (1u << i)) != 0u) {
                strength += probe_trilinear(probe_corner(i), within);
            }
        }
        coverage = smoothstep(0.0, 1.0, strength);
    }
    if (coverage == 0.0) { entries = hard_count; }
    if (entries == 0u) { return 0xffu; }

    vec3 biased = grid + n_geo * 0.0005;
    vec3 first_direction = vec3(first) - biased;
    uint visible = 0u;
    for (int i = 0; i < 8; ++i) {
        ivec3 corner = probe_corner(i);
        if (probe_weight(corner, vec3(first + corner) - grid, fraction, n_geo) > 0.0) {
            visible |= 1u << i;
        }
    }
    for (uint j = 0u; j < entries && visible != 0u; ++j) {
        uint index = probe_word(list + j, width);
        if (index < data_start || index > end - 9u) { return 0u; }
        ivec2 record = probe_texel(index, width);
        vec3 a = probe_point(record, 0, size.x);
        vec3 ab = probe_point(record, 3, size.x) - a;
        vec3 ac = probe_point(record, 6, size.x) - a;
        vec3 from_a = biased - a;
        vec3 determinant_axis = cross(ac, ab);
        vec3 u_axis = cross(ac, from_a);
        vec3 v_axis = cross(from_a, ab);
        float t_numerator = dot(ac, v_axis);
        for (uint pending = visible; pending != 0u; pending &= pending - 1u) {
            int i = findLSB(pending);
            uint bit = 1u << i;
            vec3 direction = first_direction + vec3(probe_corner(i));
            if (crosses_triangle(direction, determinant_axis, u_axis, v_axis, t_numerator)) {
                visible &= ~bit;
            }
        }
        if (j < hard_count) { hard_visible = visible; }
    }
    return visible;
}

vec3 probe_irradiance(vec3 world_pos, vec3 normal, vec3 n_geo) {
    vec3 grid = (world_pos - draw.probe_origin.xyz) / draw.probe_origin.w;
    vec3 counts = draw.probe_counts.xyz;
    vec3 bounded = clamp(grid, vec3(0.0), counts - 1.0);
    float outside = length(grid - bounded);
    float influence = 1.0 - smoothstep(0.0, 0.5, outside);
    if (influence <= 0.0) { return vec3(0.0); }

    ivec2 size = textureSize(probe_atlas, 0);
    float probe_rows = 2.0 * counts.y * counts.z;
    if (float(size.x) != 6.0 * counts.x || float(size.y) < probe_rows) {
        return vec3(0.0);
    }
    bool has_cells = float(size.y) > probe_rows;
    // Sample the cage slightly above the surface. The actual receiver still
    // determines facing, occlusion and the fade at the volume boundary.
    vec3 lookup = has_cells ? clamp(grid + 0.10 * n_geo, vec3(0.0), counts - 1.0) : bounded;
    ivec3 first = ivec3(floor(lookup));
    vec3 fraction = lookup - vec3(first);
    uint visible = 0xffu;
    uint hard_visible = 0xffu;
    float coverage = 0.0;
    if (has_cells) {
        if (any(lessThan(counts, vec3(2.0)))) { return vec3(0.0); }
        visible = reachable_probes(size, uint(float(size.x) * probe_rows), ivec3(counts) - 1,
                                   first, grid, fraction, n_geo, coverage, hard_visible);
        if (visible == 0u && coverage == 1.0) { return vec3(0.0); }
    }
    vec3 n2 = normal * normal;
    vec3 irradiance = vec3(0.0);
    float support = 0.0;
    for (int i = 0; i < 8; ++i) {
        uint bit = 1u << i;
        if ((hard_visible & bit) == 0u) { continue; }
        bool reachable = (visible & bit) != 0u;
        if (!reachable && coverage == 1.0) { continue; }
        ivec3 corner = probe_corner(i);
        ivec3 cell = first + corner;
        vec3 toward = vec3(cell) - grid;
        float weight = probe_weight(corner, toward, fraction, n_geo);
        if (weight <= 0.0) { continue; }
        ivec2 texel = ivec2(6 * cell.x, 2 * (cell.y + int(counts.y) * cell.z));
        if (coverage < 1.0) {
            float moments = probe_visibility(texel, -toward + 0.04 * n_geo);
            weight *= mix(moments, float(reachable), coverage);
            if (weight <= 0.0) { continue; }
        }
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
