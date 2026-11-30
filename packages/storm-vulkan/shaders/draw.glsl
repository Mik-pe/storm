layout(set = 2, binding = 0, std140) uniform Draw {
    mat4 mvp;
    mat4 model;
    vec4 base_color;
    vec4 params;          // metallic, roughness, emissive, shadows enabled
    vec4 camera_pos;      // xyz = eye position in world space
    vec4 emissive_factor; // rgb scales emissive map, w = its strength
    vec4 occlusion;       // x = occlusionTexture.strength, y = normalTexture.scale
    vec4 sightline;       // xyz = eye to subject, w = outer radius at subject
    vec4 probe_origin;    // xyz = first probe, w = spacing (zero when disabled)
    vec4 probe_counts;    // xyz = probe counts
} draw;
