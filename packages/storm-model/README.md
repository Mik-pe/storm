# Storm Model

Agentanpassad 3D-modell- och mesh-editor för Storm, byggd utan direkta
backend-beroenden. Redigerar glTF 2.0-filer (`.glb`) direkt med organiska
SDF-volymer (Surface Nets), quadric mesh-förenkling (`model_simplify`),
3D-texturmålning med normal- och AO-inbakning (`model_paint`), semantiska
selektorer, atomära flerstegsbatchar (`model_batch`), ångring/omgörning,
GPU-renderad förhandsvisning (`turnaround`) och kvantitativ referensjämförelse
(`model_compare`).

## Snabbstart

```sh
dunder build -o build/storm
```

### Som MCP-server (`storm-model`)

Servern startas med `./build/storm --model-mcp` och är registrerad i
[`.mcp.json`](../../.mcp.json). En agent kan anropa flera verktyg i följd
eller kombinera en hel byggsekvens i ett enda atomärt anrop med `model_batch`.

### Via CLI (`--model` och `--model-command`)

Samma verktygskatalog och schemavalidering finns direkt från kommandoraden och
arbetar direkt mot `.glb`-filer:

```sh
./build/storm --model-command '{"name":"tools/list"}'
./build/storm --model lykta.glb --model-command '{"name":"model_batch","arguments":{"operations":[
  {"tool":"model_new","arguments":{"name":"Lykta"}},
  {"tool":"model_create_part","arguments":{"name":"Fot","primitive":{"type":"cylinder","radiusBottom":0.32,"radiusTop":0.22,"height":0.16,"segments":16},"material":{"red":0.18,"green":0.19,"blue":0.22,"metallic":0.85,"roughness":0.35}}},
  {"tool":"model_inset","arguments":{"part":"Fot","select":{"facing":"top"},"amount":0.25,"tag":"sockel"}},
  {"tool":"model_extrude","arguments":{"part":"Fot","select":{"tag":"sockel"},"distance":0.08,"tag":"pelare_bas"}},
  {"tool":"model_recenter","arguments":{}}
]}}'
./build/storm --model lykta.glb --model-command '{"name":"model_preview","arguments":{"view":"turnaround","savePath":"lykta.png"}}'
./build/storm --model lykta.glb --model-command '{"name":"model_compare","arguments":{"referencePath":"ref.png","savePath":"lykta-diff.png","yaw":0.6,"pitch":0.25}}'
```

## Arbetsflöde för agenter

1. **Skapa delar och organiska SDF-meshar** med `model_create_part` (`sdf`,
   `box`, `sphere`, `icosphere`, `cylinder`, `cone`, `torus`, `capsule`, `plane`,
   `lathe`, `extrude_profile`, `tube`, `custom`, `empty`).
   - `sdf` kombinerar `sphere`, `ellipsoid`, `capsule`, `round_cone`, `torus` och
     `box` med `union`/`subtract`, mjuk `blend` och `mirrorX: true` till en
     sammanhängande vattentät quadmesh via Surface Nets.
   - `model_simplify` minskar triangelantalet med quadric edge collapse
     (Garland-Heckbert + Hoppes mångfaldsbevarande link-villkor) till spelklar
     budget.
   - `material.hex` (`#RRGGBB`) konverterar sRGB automatiskt till linjär PBR-RGB.
2. **Måla texturer, normaler och AO i 3D-rymden** med `model_paint`:
   - Packar automatiskt överlappningsfria UV-atlasar och bakar `baseColor`-,
     `normal`- (tangent-space) och `occlusion`-PNG direkt in i `.glb`-materialet.
   - Stöder mjuka gradientfyllningar (`fill`), speglade ellipsoid-fält
     (`ellipsoid`), skulpterade 3D-kurvor (`curve` med räffling i normalkartan),
     samt procedurmönster (`knit`, `fur`).
3. **Välj, spegla och redigera meshar** med `select` (`facing`, `tag`, `box`,
   `axis`, `indices`, `all`, `invert`), `model_duplicate_part` (`mirrorAxis`),
   `model_extrude`, `model_inset`, `model_bevel`, `model_subdivide`,
   `model_transform_mesh`, `model_deform`, `model_mirror`, `model_sculpt` och
   `model_edit_topology`.
4. **Kontrollera topologi och jämför iterativt mot referensbild**:
   - `model_check` verifierar öppna kanter, icke-mångfalds-kanter och
     degenererade ytor; `model_inspect` visar verklig filstorlek
     (`estimatedGlbBytes`) och texturstatus.
   - `model_compare` (eller `model_preview` med `compareMode: "diff"`) returnerar
     både en 2×2-diagnosbild (Referens | Rendering | Silhuett-diff |
     Färg-/skuggfelkarta) och strukturerad JSON med `alignedIoU`, `rawIoU`,
     `colorScore`, kamera-/skalförslag och toppavvikelser i världskoordinater.
5. **Spara direkt som `.glb`**: `model_load` och `model_save` läser och skriver
   glTF 2.0 (`.glb`) direkt med noder, inbäddade PBR-texturer och förlustfritt
   bevarad lokal geometri — redo för `--glb` och `editor_import_glb`.

## Verktygskatalog

| Kategori | Verktyg |
| --- | --- |
| Inspektion & jämförelse | `model_inspect`, `model_query_mesh`, `model_check`, `model_preview`, `model_compare` |
| Dokument & I/O | `model_new`, `model_load`, `model_save`, `model_export_scene` |
| Delar | `model_create_part`, `model_edit_part`, `model_delete_part`, `model_duplicate_part`, `model_merge_parts`, `model_recenter` |
| Mesh & texturering | `model_extrude`, `model_inset`, `model_bevel`, `model_subdivide`, `model_simplify`, `model_paint`, `model_transform_mesh`, `model_deform`, `model_mirror`, `model_sculpt`, `model_edit_topology` |
| Transaktion & historik | `model_batch`, `model_undo`, `model_redo` |
