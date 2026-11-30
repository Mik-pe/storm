// Storm's Metal shaders: the GLSL in packages/storm-vulkan/shaders, ported
// one for one, so both backends shade a surface the same way.
//
// Storm's clip space is x right, y DOWN, z in [0, 1]. The backend's viewport
// mirrors y, so nothing here flips anything. Vertex data is interleaved
// [x, y, z, nx, ny, nz, u, v] (32 bytes).
//
// What Vulkan passes as push constants is a struct in the constant address
// space, bound by buffer index and readable by every stage. So each pass has
// exactly one struct, and a fragment function reads its constants from it
// instead of through a varying that is constant over the whole mesh.
#include <metal_stdlib>
using namespace metal;

// A fullscreen triangle covers the viewport with three vertices and no buffer.
static inline float2 fullscreen_point(uint vertex_id) {
    return float2(float((vertex_id << 1) & 2), float(vertex_id & 2)) * 2.0 - 1.0;
}

// ---- sky: the dome at the far plane ----

struct SkyPush {
    float4x4 inv_view_proj;
    float4 sun_direction; // xyz towards the sun, w = intensity
    float4 zenith;
    float4 horizon;
};

struct SkyOut {
    float4 position [[position]];
    float3 view_ray;
};

// The fragment rebuilds a world-space view ray, so the sky is a real dome and
// not a screen gradient.
vertex SkyOut sky_vertex(uint vid [[vertex_id]], constant SkyPush& sky [[buffer(0)]]) {
    float2 p = fullscreen_point(vid);
    SkyOut out;
    out.position = float4(p, 1.0, 1.0);
    float4 world = sky.inv_view_proj * float4(p, 1.0, 1.0);
    out.view_ray = world.xyz / world.w;
    return out;
}

fragment float4 sky_fragment(SkyOut in [[stage_in]], constant SkyPush& sky [[buffer(0)]]) {
    float3 dir = normalize(in.view_ray);
    float height = clamp(dir.y, -1.0, 1.0);
    float3 base = mix(sky.horizon.rgb, sky.zenith.rgb, pow(clamp(height, 0.0, 1.0), 0.55));
    // A clearing may keep the distant haze light when seen above the treetops.
    float haze = 1.0 - 0.5 * sky.horizon.w;
    base = mix(base * haze, base, smoothstep(-0.18, 0.02, height));

    float3 sun_dir = normalize(sky.sun_direction.xyz);
    float cos_angle = max(dot(dir, sun_dir), 0.0);
    float disc = pow(cos_angle, 1200.0);
    float glow = pow(cos_angle, 14.0);
    float3 sun = float3(1.0, 0.93, 0.80) * disc * 8.0 + float3(1.0, 0.72, 0.45) * glow * 0.30;

    return float4(base + sky.sun_direction.w * sun, 1.0);
}

// ---- mesh: Cook-Torrance metallic-roughness PBR with split-sum IBL ----
//
// Lighting includes:
//   * a directional sun, shadowed by its depth map,
//   * diffuse irradiance from a cosine-convolved environment cube,
//   * specular from a roughness-prefiltered environment cube and a BRDF
//     lookup table: prefiltered(r, roughness) * (F0 * scale + bias),
//   * local bounced diffuse irradiance from a probe volume.
// ACES tonemap, then gamma.

// The draw's own values: its two matrices, its material and the eye it
// is seen from.
struct MeshPush {
    float4x4 mvp;
    float4x4 model;
    float4 base_color;
    float4 params;          // metallic, roughness, emissive, shadows enabled
    float4 camera_pos;      // xyz = eye position in world space
    float4 emissive_factor; // rgb scales the emissive map, w = its strength
    float4 occlusion;       // x = occlusionTexture.strength, y = normalTexture.scale
    float4 sightline;       // xyz = eye to subject, w = outer radius at subject
    float4 probe_origin;    // xyz = first probe, w = spacing (zero when disabled)
    float4 probe_counts;    // xyz = probe counts
};

// The frame's values, the same on every draw of a frame: the sun's
// shadow lookup, the sun and the sky the surfaces are shaded with.
struct Light {
    float4x4 light_vp;      // sun view-projection
    float4 light_dir_c;     // xyz towards the sun, w = dot(light_origin, dir)
    float4 sun_direction;   // xyz towards the sun, w = intensity
    float4 sun_color;       // rgb, w = diffuse_fill
    float4 zenith;
    float4 horizon;
};

struct MeshVertex {
    float3 position [[attribute(0)]];
    float3 normal [[attribute(1)]];
    float2 uv [[attribute(2)]];
    float4 tangent [[attribute(3)]]; // xyz = +dp/du, w = sign of the bitangent
};

struct MeshOut {
    float4 position [[position]];
    float3 world_normal;
    float3 world_position;
    float2 uv;
    // The tangent in world space, turned by the model matrix's linear
    // part as a direction is, its w the file's handedness as bound.
    float4 world_tangent;
};

vertex MeshOut mesh_vertex(MeshVertex in [[stage_in]], constant MeshPush& push [[buffer(1)]]) {
    float4 world = push.model * float4(in.position, 1.0);
    MeshOut out;
    float3 a = push.model[0].xyz, b = push.model[1].xyz, c = push.model[2].xyz;
    float3 co = cross(b, c);
    out.world_normal = (dot(a, co) < 0.0 ? -1.0 : 1.0) *
        (co * in.normal.x + cross(c, a) * in.normal.y + cross(a, b) * in.normal.z);
    // The tangent is a direction in the surface (dp/du), not a normal: it
    // takes the model matrix as a direction does, its linear part -- the
    // cofactor form above is the normal's, and on a scaled model it bends
    // the tangent away from the surface. The w is the file's, and a
    // mirroring model leaves both as they are: cross(n, t) * w then points
    // where the mirrored island's texture does.
    out.world_tangent = float4(a * in.tangent.x + b * in.tangent.y + c * in.tangent.z, in.tangent.w);
    out.world_position = world.xyz;
    out.uv = in.uv;
    out.position = push.mvp * float4(in.position, 1.0);
    return out;
}

constant const float PI = 3.14159265359;
constant const float ENV_MIPS = 6.0; // prefiltered_env mip count

float3 fresnel_schlick(float cos_theta, float3 f0) {
    return f0 + (float3(1.0) - f0) * pow(clamp(1.0 - cos_theta, 0.0, 1.0), 5.0);
}

float distribution_ggx(float3 n, float3 h, float roughness) {
    float a = roughness * roughness;
    float a2 = a * a;
    float ndh = max(dot(n, h), 0.0);
    float d = ndh * ndh * (a2 - 1.0) + 1.0;
    return a2 / max(PI * d * d, 0.0001);
}

float geometry_smith(float ndv, float ndl, float roughness) {
    float r = roughness + 1.0;
    float k = (r * r) / 8.0;
    float gv = ndv / (ndv * (1.0 - k) + k);
    float gl = ndl / (ndl * (1.0 - k) + k);
    return gv * gl;
}

float3 aces(float3 x) {
    const float a = 2.51;
    const float b = 0.03;
    const float c = 2.43;
    const float d = 0.59;
    const float e = 0.14;
    return clamp((x * (a * x + b)) / (x * (c * x + d) + e), 0.0, 1.0);
}

float4 bspline_weights(float t) {
    float t2 = t * t;
    float t3 = t2 * t;
    float one_minus_t = 1.0 - t;
    return float4(
        one_minus_t * one_minus_t * one_minus_t,
        3.0 * t3 - 6.0 * t2 + 4.0,
        -3.0 * t3 + 3.0 * t2 + 3.0 * t + 1.0,
        t3
    ) * (1.0 / 6.0);
}

// Cubic B-spline 4x4 PCF against the shadow depth map. It stores the
// light-space depth of the surface closest to the sun, the smallest depth in
// the texel; a fragment whose own depth is greater sits behind that surface,
// in its shadow. (The Vulkan backend's map is the other way round: it keeps
// the largest distance to the sun, so there a smaller distance is shadowed.)
// A normal-offset bias scaled by the light-space texel size and sin(theta)
// clears grazing self-shadowing across the 4x4 footprint without lifting
// contact shadows on flat sunlit ground.
float shadow_factor(float3 world_pos, float3 normal, float ndl, constant Light& light,
                    depth2d<float> shadow_map, sampler shadow_sampler) {
    float2 map_size = float2(float(shadow_map.get_width()), float(shadow_map.get_height()));
    float2 texel = 1.0 / map_size;
    // Row 0 of the orthographic light_vp has length 1 / radius; 2 / length is the frustum width.
    float row0_len = length(float3(light.light_vp[0].x, light.light_vp[1].x, light.light_vp[2].x));
    float world_per_texel = 2.0 / max(row0_len * map_size.x, 0.0001);

    float sin_theta = sqrt(max(1.0 - ndl * ndl, 0.0));
    float3 shadow_pos = world_pos + normal * (1.5 * world_per_texel * sin_theta);

    float4 lp = light.light_vp * float4(shadow_pos, 1.0);
    float3 ndc = lp.xyz / lp.w;
    float2 uv = ndc.xy * 0.5 + 0.5;
    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) { return 1.0; }

    // The length of the depth row is unchanged by the sun camera's rotation.
    float depth_scale = length(float3(light.light_vp[0].z, light.light_vp[1].z, light.light_vp[2].z));
    float bias = (0.75 * world_per_texel) * depth_scale;
    float compare = ndc.z - bias;

    float2 texel_pos = uv * map_size - 0.5;
    float2 base = floor(texel_pos);
    float2 f = texel_pos - base;
    float4 wx = bspline_weights(f.x);
    float4 wy = bspline_weights(f.y);

    float lit = 0.0;
    for (int y = 0; y < 4; ++y) {
        float row = 0.0;
        float sy = (base.y + float(y - 1) + 0.5) * texel.y;
        for (int x = 0; x < 4; ++x) {
            float sx = (base.x + float(x - 1) + 0.5) * texel.x;
            float stored = shadow_map.sample(shadow_sampler, float2(sx, sy));
            row += wx[x] * ((compare > stored) ? 0.0 : 1.0);
        }
        lit += wy[y] * row;
    }
    return lit;
}

// A truncated cone covers a little extra foreground when the eye enters a
// crown. All layers use the same pixel threshold so stacked leaves open
// onto the same pixels, including their depth writes.
bool clears_sightline(float3 offset, float3 axis, float radius, float2 pixel) {
    if (radius <= 0.0) { return false; }
    float span2 = dot(axis, axis);
    if (span2 < 0.000001) { return false; }
    float t = dot(offset, axis) / span2;
    if (t <= 0.0 || t >= 1.0) { return false; }
    float width = radius * mix(0.28, 1.0, t);
    float radial = length(offset - t * axis);
    float fade = 1.0 - smoothstep(0.66 * width, width, radial);
    fade *= smoothstep(0.0, 0.24 * radius, (1.0 - t) * sqrt(span2));
    float threshold = fract(52.9829189 * fract(dot(floor(pixel), float2(0.06711056, 0.00583715))));
    return threshold < fade;
}

// The atlas stores +X, -X, +Y, -Y, +Z, -Z per probe, with irradiance
// above distance data. Both rows are fetched without texture filtering.
int3 probe_columns(int first, float3 dir) {
    return int3(first) + int3(0, 2, 4) + int3(dir < float3(0.0));
}

float3 axial_irradiance(texture2d<float, access::read> atlas, int2 texel) {
    float4 rgbe = atlas.read(uint2(texel));
    return rgbe.rgb * exp2(round(rgbe.a * 255.0) - 128.0);
}

float axial_visibility(texture2d<float, access::read> atlas, int2 texel, float distance) {
    float4 packed = atlas.read(uint2(texel));
    const float2 be16 = float2(65280.0, 255.0) / 65535.0;
    float excess = distance - dot(packed.rg, be16);
    if (excess <= 0.0) { return 1.0; }
    float sigma = dot(packed.ba, be16);
    float variance = sigma * sigma;
    return variance / (variance + excess * excess);
}

float probe_visibility(texture2d<float, access::read> atlas, int2 texel, float3 delta) {
    float distance = length(delta);
    if (distance <= 0.0001) { return 1.0; }
    float3 dir = delta / distance;
    int3 col = probe_columns(texel.x, dir);
    int row = texel.y + 1;
    // Chebyshev visibility per lobe. Combining their means would invent
    // variance even when each direction has a consistent hit distance.
    float normalized_distance = distance * 0.5;
    float3 visibility = float3(axial_visibility(atlas, int2(col.x, row), normalized_distance),
                               axial_visibility(atlas, int2(col.y, row), normalized_distance),
                               axial_visibility(atlas, int2(col.z, row), normalized_distance));
    float visible = dot(dir * dir, visibility);
    return visible * visible * visible;
}

int3 probe_corner(int i) {
    return int3(i & 1, (i >> 1) & 1, (i >> 2) & 1);
}

float probe_trilinear(int3 corner, float3 fraction) {
    float3 tri = mix(1.0 - fraction, fraction, float3(corner));
    return tri.x * tri.y * tri.z;
}

float probe_weight(int3 corner, float3 toward, float3 fraction, float3 normal) {
    float facing = dot(normal, toward) / max(length(toward), 0.0001);
    return probe_trilinear(corner, fraction) * smoothstep(-0.2, 0.1, facing);
}

uint probe_read_word(texture2d<float, access::read> atlas, uint2 texel) {
    uint4 b = uint4(atlas.read(texel) * 255.0 + 0.5);
    return b.r | (b.g << 8) | (b.b << 16) | (b.a << 24);
}

uint2 probe_texel(uint index, uint width) {
    return uint2(index % width, index / width);
}

uint probe_word(texture2d<float, access::read> atlas, uint index, uint width) {
    return probe_read_word(atlas, probe_texel(index, width));
}

uint probe_record_word(texture2d<float, access::read> atlas, uint2 origin, uint offset, uint width) {
    uint x = origin.x + offset;
    uint row = uint(x >= width);
    return probe_read_word(atlas, uint2(x - row * width, origin.y + row));
}

float3 probe_point(texture2d<float, access::read> atlas, uint2 origin, uint offset, uint width) {
    return as_type<float3>(uint3(probe_record_word(atlas, origin, offset, width),
        probe_record_word(atlas, origin, offset + 1, width), probe_record_word(atlas, origin, offset + 2, width)));
}

// A double-sided segment / triangle test. Comparing barycentric numerators
// avoids division and tolerates round-off at the shared edge of two triangles.
bool crosses_triangle(float3 direction, float3 determinant_axis, float3 u_axis, float3 v_axis, float t_numerator) {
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
uint reachable_probes(texture2d<float, access::read> atlas, uint2 size, uint start, int3 cage, int3 first,
    float3 grid, float3 fraction, float3 n_geo, thread float& coverage, thread uint& hard_visible) {
    coverage = 1.0;
    hard_visible = 0xffu;
    uint width = size.x;
    uint end = width * size.y;
    uint count = uint(cage.x * cage.y * cage.z);
    uint data_start = start + 1 + 2 * count;
    if (data_start > end || probe_word(atlas, start, width) != 0x4c4c4543u) { return 0u; }

    int3 cell = min(first, cage - 1);
    uint cell_index = uint(cell.x + cage.x * (cell.y + cage.y * cell.z));
    uint header = start + 1 + 2 * cell_index;
    uint packed = probe_word(atlas, header, width);
    uint entries = packed >> 24;
    uint list = packed & 0x00ffffffu;
    uint metadata = probe_word(atlas, header + 1, width);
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
        float3 within = clamp(float3(first - cell) + fraction, 0.0, 1.0);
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

    float3 biased = grid + n_geo * 0.0005;
    float3 first_direction = float3(first) - biased;
    uint visible = 0u;
    for (int i = 0; i < 8; ++i) {
        int3 corner = probe_corner(i);
        if (probe_weight(corner, float3(first + corner) - grid, fraction, n_geo) > 0.0) {
            visible |= 1u << i;
        }
    }
    for (uint j = 0u; j < entries && visible != 0u; ++j) {
        uint index = probe_word(atlas, list + j, width);
        if (index < data_start || index > end - 9u) { return 0u; }
        uint2 record = probe_texel(index, width);
        float3 a = probe_point(atlas, record, 0, width);
        float3 ab = probe_point(atlas, record, 3, width) - a;
        float3 ac = probe_point(atlas, record, 6, width) - a;
        float3 from_a = biased - a;
        float3 determinant_axis = cross(ac, ab);
        float3 u_axis = cross(ac, from_a);
        float3 v_axis = cross(from_a, ab);
        float t_numerator = dot(ac, v_axis);
        for (uint pending = visible; pending != 0u; pending &= pending - 1u) {
            int i = 31 - int(clz(pending & (0u - pending)));
            uint bit = 1u << i;
            float3 direction = first_direction + float3(probe_corner(i));
            if (crosses_triangle(direction, determinant_axis, u_axis, v_axis, t_numerator)) {
                visible &= ~bit;
            }
        }
        if (j < hard_count) { hard_visible = visible; }
    }
    return visible;
}

float3 probe_irradiance(texture2d<float, access::read> atlas, constant MeshPush& push,
    float3 world_pos, float3 normal, float3 n_geo) {
    float3 grid = (world_pos - push.probe_origin.xyz) / push.probe_origin.w;
    float3 counts = push.probe_counts.xyz;
    float3 bounded = clamp(grid, float3(0.0), counts - 1.0);
    float outside = length(grid - bounded);
    float influence = 1.0 - smoothstep(0.0, 0.5, outside);
    if (influence <= 0.0) { return float3(0.0); }

    uint2 size = uint2(atlas.get_width(), atlas.get_height());
    float probe_rows = 2.0 * counts.y * counts.z;
    if (float(size.x) != 6.0 * counts.x || float(size.y) < probe_rows) {
        return float3(0.0);
    }
    bool has_cells = float(size.y) > probe_rows;
    // Sample the cage slightly above the surface. The actual receiver still
    // determines facing, occlusion and the fade at the volume boundary.
    float3 lookup = has_cells ? clamp(grid + 0.10 * n_geo, float3(0.0), counts - 1.0) : bounded;
    int3 first = int3(floor(lookup));
    float3 fraction = lookup - float3(first);
    uint visible = 0xffu;
    uint hard_visible = 0xffu;
    float coverage = 0.0;
    if (has_cells) {
        if (any(counts < float3(2.0))) { return float3(0.0); }
        visible = reachable_probes(atlas, size, uint(float(size.x) * probe_rows), int3(counts) - 1,
                                   first, grid, fraction, n_geo, coverage, hard_visible);
        if (visible == 0u && coverage == 1.0) { return float3(0.0); }
    }
    float3 n2 = normal * normal;
    float3 irradiance = float3(0.0);
    float support = 0.0;
    for (int i = 0; i < 8; ++i) {
        uint bit = 1u << i;
        if ((hard_visible & bit) == 0u) { continue; }
        bool reachable = (visible & bit) != 0u;
        if (!reachable && coverage == 1.0) { continue; }
        int3 corner = probe_corner(i);
        int3 cell = first + corner;
        float3 toward = float3(cell) - grid;
        float weight = probe_weight(corner, toward, fraction, n_geo);
        if (weight <= 0.0) { continue; }
        int2 texel = int2(6 * cell.x, 2 * (cell.y + int(counts.y) * cell.z));
        if (coverage < 1.0) {
            float moments = probe_visibility(atlas, texel, -toward + 0.04 * n_geo);
            weight *= mix(moments, float(reachable), coverage);
            if (weight <= 0.0) { continue; }
        }
        int3 col = probe_columns(texel.x, normal);
        float3 e = n2.x * axial_irradiance(atlas, int2(col.x, texel.y)) +
                   n2.y * axial_irradiance(atlas, int2(col.y, texel.y)) +
                   n2.z * axial_irradiance(atlas, int2(col.z, texel.y));
        irradiance += weight * e;
        support += weight;
    }

    // Normalization below this support would turn a set of almost entirely
    // occluded probes into a fully lit result.
    return irradiance * (influence / max(support, 0.25));
}

fragment float4 mesh_fragment(MeshOut in [[stage_in]],
    constant MeshPush& push [[buffer(1)]],
    constant Light& light [[buffer(2)]],
    depth2d<float> shadow_map [[texture(0)]],
    texturecube<float> prefiltered_env [[texture(1)]],
    texturecube<float> irradiance_map [[texture(2)]],
    texture2d<float> brdf_lut [[texture(3)]],
    texture2d<float> base_texture [[texture(4)]],
    // The material's metallic-roughness map (G = roughness, B = metallic),
    // read as written: a linear texture. White (the fallback) leaves the
    // factors as they are.
    texture2d<float> metallic_roughness_texture [[texture(5)]],
    // The material's normal map (glTF 2.0 3.9.3): rgb * 2 - 1 in the tangent
    // frame, +Y up. A surface without one binds the flat normal (127, 127,
    // 255), whose slope is 0: the identity whatever the scale. Linear.
    texture2d<float> normal_texture [[texture(6)]],
    // The material's emissive map: what the surface gives off as light,
    // in its own colour (glTF 2.0 3.9.3). sRGB, like the base. White (the
    // fallback) times the zero factor of a surface without one is nothing.
    texture2d<float> emissive_texture [[texture(8)]],
    // The material's occlusion map (R channel), linear. White is the fallback.
    texture2d<float> occlusion_texture [[texture(7)]],
    texture2d<float, access::read> probe_atlas [[texture(9)]],
    sampler shadow_sampler [[sampler(0)]],
    sampler env_sampler [[sampler(1)]],
    sampler material_sampler [[sampler(2)]],
    sampler metallic_roughness_sampler [[sampler(3)]],
    sampler normal_sampler [[sampler(4)]],
    sampler emissive_sampler [[sampler(6)]],
    sampler occlusion_sampler [[sampler(5)]]) {
    if (clears_sightline(in.world_position - push.camera_pos.xyz, push.sightline.xyz, push.sightline.w, in.position.xy)) { discard_fragment(); }
    float3 n = normalize(in.world_normal);
    // The shadow map sees the geometry alone (Filament #7155): both its
    // normal-offset bias and the angle that scales it take the geometric
    // normal. A mapped normal lifts the lookup out of a small model by more
    // than its size, and the surface shadows itself along the terminator.
    float3 n_geo = n;
    // The normal map in the surface's own frame (glTF 2.0 3.9.3): the texel
    // is rgb * 2 - 1, its x and y scaled by normalTexture.scale before
    // normalising (the contract's `normal_scale`, 1.0 unless a file asks
    // otherwise), and the frame is t, b = cross(n, t) * w, n -- the w is the
    // file's, so a mirrored UV island's bitangent points where its texture
    // does. Filament's form: n is unit, t is the tangent made perpendicular
    // to it, and b follows from the two.
    float3 nt = normal_texture.sample(normal_sampler, in.uv).xyz * 2.0 - 1.0;
    nt.xy *= push.occlusion.y;
    // Normalised: the model matrix scales the tangent with the model, and an
    // unnormalised t would scale the map's x and y by the same factor.
    float3 t = normalize(in.world_tangent.xyz - n * dot(n, in.world_tangent.xyz));
    float3 b = cross(n, t) * in.world_tangent.w;
    n = normalize(t * nt.x + b * nt.y + n * nt.z);
    float3 v = normalize(push.camera_pos.xyz - in.world_position);
    float3 l = normalize(light.sun_direction.xyz);
    float3 h = normalize(v + l);

    // The material's base texture; white 1x1 when it has none, so the
    // multiply is the identity for untextured surfaces.
    float3 albedo = push.base_color.rgb * base_texture.sample(material_sampler, in.uv).rgb;
    // The factors multiply the map (glTF 2.0 3.9.2): a map that is white
    // leaves them as they are, and a factor of 1 is the map alone.
    float2 mr = metallic_roughness_texture.sample(metallic_roughness_sampler, in.uv).gb;
    float metallic = clamp(push.params.x * mr.y, 0.0, 1.0);
    float roughness = clamp(push.params.y * mr.x, 0.045, 1.0);
    float emissive = max(push.params.z, 0.0);
    // The emissive map's texel, scaled by the factor and the strength:
    // what the surface emits in its own colour, apart from its base.
    float3 emitted = emissive_texture.sample(emissive_sampler, in.uv).rgb * push.emissive_factor.rgb * push.emissive_factor.w;
    float shadows_on = push.params.w;

    float3 f0 = mix(float3(0.04), albedo, metallic);
    float ndl = max(dot(n, l), 0.0);
    float ndv = max(dot(n, v), 0.0001);

    float shadow = shadows_on > 0.5
        ? (ndl > 0.0 ? shadow_factor(in.world_position, n_geo, max(dot(n_geo, l), 0.0), light, shadow_map, shadow_sampler) : 0.0)
        : 1.0;

    // --- direct sun ---
    float3 f = fresnel_schlick(max(dot(h, v), 0.0), f0);
    float d = distribution_ggx(n, h, roughness);
    float g = geometry_smith(ndv, ndl, roughness);
    float3 specular = (d * g * f) / max(4.0 * ndv * ndl, 0.001);
    float3 kd = (float3(1.0) - f) * (1.0 - metallic);
    float3 sun = light.sun_color.rgb * light.sun_direction.w * shadow;
    float3 direct = (kd * albedo / PI + specular) * sun * ndl;

    // --- ambient: split-sum image-based lighting ---
    // Diffuse: irradiance convolved over the hemisphere. The map holds the raw
    // sample sum, so the 1 / PI of the integral is applied here. Metals have
    // no diffuse.
    float3 irradiance = irradiance_map.sample(env_sampler, n).rgb;
    float3 diffuse_ambient = albedo * (1.0 - metallic) * irradiance / PI;

    // Specular: prefiltered radiance along the reflection vector at the mip
    // that matches roughness, scaled by the integrated BRDF F0 * scale + bias.
    float3 r = reflect(-v, n);
    float lod = roughness * (ENV_MIPS - 1.0);
    float3 prefiltered = prefiltered_env.sample(env_sampler, r, level(lod)).rgb;
    float2 brdf = brdf_lut.sample(env_sampler, float2(ndv, roughness)).rg;
    float3 specular_ambient = prefiltered * (f0 * brdf.x + float3(brdf.y));

    // The occlusion map's R channel darkens the indirect light only
    // (glTF 2.0 3.9.3): 1 + strength * (occlusion - 1). White is the
    // fallback, so a surface without a map is unoccluded whatever its
    // strength, and a strength of 0 is the map ignored.
    float occluded = 1.0 + push.occlusion.x * (occlusion_texture.sample(occlusion_sampler, in.uv).r - 1.0);

    // Contact darkening where the sun is blocked, faded smoothly across the
    // shadow terminator so back-facing curved surfaces never expose raw
    // self-shadowing blocks.
    float shadow_lit = shadows_on > 0.5 ? shadow * smoothstep(0.0, 0.28, ndl) : 1.0;
    float ambient_occlusion = mix(0.55, 1.0, shadow_lit);

    float3 fill = mix(light.horizon.rgb * 0.75, light.zenith.rgb, n.y * 0.5 + 0.5) * light.sun_color.w;
    float3 color = albedo * (1.0 - metallic) * fill + direct + (diffuse_ambient + specular_ambient) * ambient_occlusion * occluded + albedo * emissive + emitted;
    if (push.probe_origin.w > 0.0 && metallic < 1.0) {
        float3 bounced = probe_irradiance(probe_atlas, push, in.world_position, n, n_geo);
        color += albedo * (1.0 - metallic) * bounced * (occluded / PI);
    }
    color = aces(color * 1.35);
    return float4(pow(color, float3(1.0 / 2.2)), push.base_color.a);
}

// ---- shadow: the sun's depth map ----
//
// Depth only. The pass has no colour attachment and the pipeline no fragment
// function: the depth buffer itself is the shadow map.

struct ShadowPush {
    float4x4 light_vp;
    float4x4 model;
};

vertex float4 shadow_vertex(MeshVertex in [[stage_in]], constant ShadowPush& push [[buffer(1)]]) {
    float4 world = push.model * float4(in.position, 1.0);
    return push.light_vp * world;
}

// ---- scene postprocessing, before the editor ----

vertex float4 post_vertex(uint vid [[vertex_id]]) {
    return float4(fullscreen_point(vid), 0.0, 1.0);
}

float3 post_read(texture2d<float> source, float2 uv) {
    constexpr sampler bilinear(coord::normalized, address::clamp_to_edge, filter::linear);
    return source.sample(bilinear, uv, level(0.0)).rgb;
}

float post_luma(float3 color) {
    return dot(color, float3(0.2126, 0.7152, 0.0722));
}

// Find the closer end of the contrast edge, then sample across its normal.
// The search uses mip zero even inside divergent branches.
float3 post_fxaa(texture2d<float> source, float2 uv, float2 px, float3 center, float3 n, float3 s, float3 w, float3 e, float aa) {
    float m = post_luma(center);
    float north = post_luma(n), south = post_luma(s), west = post_luma(w), east = post_luma(e);
    float lo = min(m, min(min(north, south), min(west, east)));
    float hi = max(m, max(max(north, south), max(west, east)));
    float contrast = hi - lo;
    if (contrast < max(0.03125, hi * 0.105)) return center;

    float nw = post_luma(post_read(source, uv - px));
    float ne = post_luma(post_read(source, uv + float2(px.x, -px.y)));
    float sw = post_luma(post_read(source, uv + float2(-px.x, px.y)));
    float se = post_luma(post_read(source, uv + px));
    float horizontal = abs(nw + sw - 2.0 * west) + 2.0 * abs(north + south - 2.0 * m) + abs(ne + se - 2.0 * east);
    float vertical = abs(nw + ne - 2.0 * north) + 2.0 * abs(west + east - 2.0 * m) + abs(sw + se - 2.0 * south);
    bool across_y = horizontal >= vertical;
    float first = across_y ? north : west;
    float second = across_y ? south : east;
    bool negative = abs(first - m) >= abs(second - m);
    float neighbor = negative ? first : second;
    float2 normal = across_y ? float2(0.0, px.y) : float2(px.x, 0.0);
    if (negative) normal = -normal;
    float2 tangent = across_y ? float2(px.x, 0.0) : float2(0.0, px.y);
    float2 edge_uv = uv + 0.5 * normal;
    float edge_luma = 0.5 * (m + neighbor);
    float threshold = max(0.002, 0.25 * abs(m - neighbor));
    float left = 10.0, right = 10.0;
    float left_delta = 0.0, right_delta = 0.0;
    for (int i = 1; i <= 8; i *= 2) {
        float distance = float(i);
        if (left == 10.0) {
            left_delta = post_luma(post_read(source, edge_uv - distance * tangent)) - edge_luma;
            if (abs(left_delta) >= threshold) left = distance;
        }
        if (right == 10.0) {
            right_delta = post_luma(post_read(source, edge_uv + distance * tangent)) - edge_luma;
            if (abs(right_delta) >= threshold) right = distance;
        }
        if (left < 10.0 && right < 10.0) break;
    }
    float end_delta = left < right ? left_delta : right_delta;
    float span = (end_delta < 0.0) != (m < edge_luma) ? 0.5 - min(left, right) / (left + right) : 0.0;
    float mean = (2.0 * (north + south + west + east) + nw + ne + sw + se) / 12.0;
    float subpixel = 0.38 * smoothstep(0.12, 0.80, abs(mean - m) / contrast);
    // Uniform rows or columns are already aligned with the pixel grid.
    // Endpoints further along a shallow diagonal can still request a span shift.
    float row_change = abs(west - east) + abs(nw - ne) + abs(sw - se);
    float column_change = abs(north - south) + abs(nw - sw) + abs(ne - se);
    subpixel *= smoothstep(0.02, 0.18, (across_y ? row_change : column_change) / contrast);
    float shift = max(span, subpixel);
    // A narrow line has contrast of the same sign on both sides. Keep its ink.
    if ((first - m) * (second - m) > 0.0 && min(abs(first - m), abs(second - m)) > 0.45 * contrast)
        shift = min(shift, 0.13);
    return post_read(source, uv + normal * (aa * shift));
}

float3 srgb_to_linear(float3 rgb) {
    return select(pow((rgb + 0.055) / 1.055, float3(2.4)), rgb / 12.92, rgb <= 0.04045);
}
float3 linear_to_srgb(float3 rgb) {
    return select(1.055 * pow(rgb, float3(1.0 / 2.4)) - 0.055, rgb * 12.92, rgb <= 0.0031308);
}
float3 post_highlight(float3 color) {
    // A soft knee on the already tone-mapped scene isolates sunlit paint.
    float weight = smoothstep(0.68, 0.94, post_luma(color));
    if (weight == 0.0) return float3(0.0);
    return srgb_to_linear(color) * weight;
}

float3 post_color(texture2d<float> source, float2 uv, float2 px, float aa, float strength) {
    float3 center = post_read(source, uv);
    if (aa <= 0.0 && strength <= 0.0) return center;
    float2 x = float2(px.x, 0.0), y = float2(0.0, px.y);
    float3 n = post_read(source, uv - y), s = post_read(source, uv + y);
    float3 w = post_read(source, uv - x), e = post_read(source, uv + x);
    float3 color = aa > 0.0 ? post_fxaa(source, uv, px, center, n, s, w, e, aa) : center;
    if (strength <= 0.0) return color;

    // Four near taps and four bilinear outer taps give highlights a small footprint.
    float2 d = 1.5 * px;
    float3 glow = 0.16 * (post_highlight(n) + post_highlight(s) + post_highlight(w) + post_highlight(e));
    glow += 0.09 * (post_highlight(post_read(source, uv - d)) + post_highlight(post_read(source, uv + d))
                  + post_highlight(post_read(source, uv + float2(d.x, -d.y))) + post_highlight(post_read(source, uv + float2(-d.x, d.y))));
    float3 linear = srgb_to_linear(color);
    float light = smoothstep(0.035, 0.72, post_luma(linear));
    float3 tint = mix(float3(-0.030, 0.005, 0.052), float3(0.085, 0.022, -0.045), light);
    float3 graded = linear + strength * (float3(1.0) - linear) * (linear * tint + 0.105 * glow);
    return linear_to_srgb(clamp(graded, 0.0, 1.0));
}

fragment float4 post_fragment(float4 position [[position]], texture2d<float> scene [[texture(0)]],
                                 constant float4& params [[buffer(0)]]) {
    // Fragment centers already include the half-texel offset, with y increasing down.
    return float4(post_color(scene, position.xy * params.xy, params.xy, saturate(params.z), saturate(params.w)), 1.0);
}

// ---- ui: quads in points, y down the screen ----

struct UiPush {
    float4 screen; // xy = size in points
};

struct UiVertex {
    float4 pack0 [[attribute(0)]]; // xy = position, zw = uv
    float4 tint [[attribute(1)]];  // rgba
};

struct UiOut {
    float4 position [[position]];
    float2 uv;
    float4 color;
};

// The quads are in buffer 0; their one constant, the screen size, in buffer 1.
vertex UiOut ui_vertex(UiVertex in [[stage_in]], constant UiPush& push [[buffer(1)]]) {
    float2 ndc = float2(in.pack0.x / push.screen.x * 2.0 - 1.0,
                        in.pack0.y / push.screen.y * 2.0 - 1.0);
    UiOut out;
    out.position = float4(ndc, 0.0, 1.0);
    out.uv = in.pack0.zw;
    out.color = in.tint;
    return out;
}

fragment float4 ui_fragment(UiOut in [[stage_in]], texture2d<float> atlas [[texture(0)]], sampler atlas_sampler [[sampler(0)]]) {
    // A rectangle marks itself with a negative u: no lookup, full coverage.
    float coverage = in.uv.x < 0.0 ? 1.0 : atlas.sample(atlas_sampler, in.uv).r;
    return float4(in.color.rgb, in.color.a * coverage);
}

fragment float4 ui_image_fragment(UiOut in [[stage_in]], texture2d<float> image [[texture(0)]], sampler image_sampler [[sampler(0)]]) {
    // The view tint is display-sRGB and sampling returns linear RGB. The display
    // attachment is unorm, so encode the linear product before straight-alpha blending.
    float4 texel = image.sample(image_sampler, in.uv);
    float3 color = texel.rgb * srgb_to_linear(saturate(in.color.rgb));
    return float4(linear_to_srgb(color), texel.a * in.color.a);
}

// ---- environment: the sky rendered into a cube, then convolved ----

// One block for all three environment passes: the cube face's basis first,
// so one vertex function serves them all, then what each fragment reads.
struct FacePush {
    float4 right;   // xyz = cross(up, forward), the spec's sc axis
    float4 up;
    float4 forward;
    float4 sun;     // the sky pass: xyz towards the sun, w = intensity; a convolve: x = roughness
    float4 zenith;
    float4 horizon;
};

struct FaceOut {
    float4 position [[position]];
    float3 view_ray;
};

// For a 90-degree perspective in Storm's y-down clip space a direction
// f + s * a + u * b lands at clip (a, -b), hence forward + right * p.x - up * p.y.
vertex FaceOut env_vertex(uint vid [[vertex_id]], constant FacePush& face [[buffer(0)]]) {
    float2 p = fullscreen_point(vid);
    FaceOut out;
    out.position = float4(p, 1.0, 1.0);
    out.view_ray = face.forward.xyz + face.right.xyz * p.x - face.up.xyz * p.y;
    return out;
}

// Linear radiance in the units of the direct sun: the sun is only a few
// times brighter than the sky, so the map must not be gamma-encoded.
fragment float4 env_fragment(FaceOut in [[stage_in]], constant FacePush& push [[buffer(0)]]) {
    const float GROUND_NEAR = 0.18;
    const float GROUND_FAR = 0.02;
    const float SUN_DISC = 8.0;

    float3 d = normalize(in.view_ray);
    float up = clamp(d.y, -1.0, 1.0);
    float3 sky = mix(push.horizon.rgb, push.zenith.rgb, pow(clamp(up, 0.0, 1.0), 0.45));
    // Below the horizon, a ground tone: brightest towards the horizon,
    // darkening as it comes underfoot.
    float3 ground = push.horizon.rgb * mix(GROUND_NEAR, GROUND_FAR, pow(clamp(-up, 0.0, 1.0), 0.5));
    float3 colour = mix(ground, sky, smoothstep(-0.02, 0.0, up));
    float sun_amount = max(dot(d, normalize(push.sun.xyz)), 0.0);
    colour += float3(1.0, 0.95, 0.85) * pow(sun_amount, 350.0) * SUN_DISC;
    return float4(colour, 1.0);
}

float radical_inverse_vdc(uint bits) {
    bits = (bits << 16u) | (bits >> 16u);
    bits = ((bits & 0x55555555u) << 1u) | ((bits & 0xAAAAAAAAu) >> 1u);
    bits = ((bits & 0x33333333u) << 2u) | ((bits & 0xCCCCCCCCu) >> 2u);
    bits = ((bits & 0x0F0F0F0Fu) << 4u) | ((bits & 0xF0F0F0F0u) >> 4u);
    bits = ((bits & 0x00FF00FFu) << 8u) | ((bits & 0xFF00FF00u) >> 8u);
    return float(bits) * 2.3283064365386963e-10;
}

float2 hammersley(uint i, uint n) {
    return float2(float(i + 1) / float(n + 1), radical_inverse_vdc(i));
}

// One mip of the specular cube at a time, GGX importance-sampled from the
// previous, sharper mip of the source. Roughness is passed in, and the
// source is sampled at level 0: a convolve always reads the level it was
// given, whatever that level is in the cube.
fragment float4 prefilter_fragment(FaceOut in [[stage_in]], constant FacePush& prefilter [[buffer(0)]],
    texturecube<float> source_cube [[texture(0)]], sampler source_sampler [[sampler(0)]]) {
    const int SAMPLE_COUNT = 128;

    float3 n = normalize(in.view_ray);
    float roughness = prefilter.sun.x;
    float a = roughness * roughness;

    // A tangent frame around n with a generic up; a cube face's normal is
    // axis-aligned, so abs(n.z) < 0.999 picks a safe helper.
    float3 up = abs(n.z) < 0.999 ? float3(0.0, 0.0, 1.0) : float3(1.0, 0.0, 0.0);
    float3 tangent = normalize(cross(up, n));
    float3 bitangent = cross(n, tangent);

    float3 sum = float3(0.0);
    float weight = 0.0;
    for (int i = 0; i < SAMPLE_COUNT; ++i) {
        float2 xi = hammersley(uint(i), uint(SAMPLE_COUNT));
        // Importance-sample the GGX half vector.
        float phi = 2.0 * PI * xi.x;
        float cos_theta = sqrt((1.0 - xi.y) / (1.0 + (a * a - 1.0) * xi.y));
        float sin_theta = sqrt(1.0 - cos_theta * cos_theta);
        float3 h = tangent * (sin_theta * cos(phi)) + bitangent * (sin_theta * sin(phi)) + n * cos_theta;
        float3 l = normalize(2.0 * dot(n, h) * h - n);
        float ndl = dot(n, l);
        if (ndl <= 0.0) { continue; }
        sum += source_cube.sample(source_sampler, l, level(0.0)).rgb * ndl;
        weight += ndl;
    }
    return float4(sum / max(weight, 0.0001), 1.0);
}

// Diffuse irradiance: cosine-weighted convolution over the hemisphere around
// the surface normal, into a small cube since irradiance is very low
// frequency. Cosine sampling's PDF cancels its lobe, so only the 1 / PI of
// the integral remains, and the mesh shader applies it with the albedo.
fragment float4 irradiance_fragment(FaceOut in [[stage_in]], constant FacePush& face [[buffer(0)]],
    texturecube<float> source_cube [[texture(0)]], sampler source_sampler [[sampler(0)]]) {
    const int SAMPLE_COUNT = 256;

    float3 n = normalize(in.view_ray);
    float3 up = abs(n.z) < 0.999 ? float3(0.0, 0.0, 1.0) : float3(1.0, 0.0, 0.0);
    float3 tangent = normalize(cross(up, n));
    float3 bitangent = cross(n, tangent);

    float3 sum = float3(0.0);
    for (int i = 0; i < SAMPLE_COUNT; ++i) {
        float2 xi = hammersley(uint(i), uint(SAMPLE_COUNT));
        float r = sqrt(xi.x);
        float phi = 2.0 * PI * xi.y;
        float3 s = float3(r * cos(phi), r * sin(phi), sqrt(1.0 - xi.x));
        float3 l = tangent * s.x + bitangent * s.y + n * s.z;
        sum += source_cube.sample(source_sampler, normalize(l)).rgb;
    }
    return float4(sum / float(SAMPLE_COUNT), 1.0);
}
