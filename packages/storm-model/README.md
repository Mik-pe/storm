# Storm Model

Agentanpassad 3D-modell- och mesh-editor för Storm, byggd utan direkta
backend-beroenden. Redigerar polygonmeshar (trianglar, fyrhörningar och
n-hörningar) med semantiska selektorer, taggning av nya ytor, atomära
flerstegsbatchar (`model_batch`), full ångring/omgörning, GPU-renderad
fyrvy-förhandsvisning (`turnaround`) och export/import av glTF 2.0 (`.glb`).

## Snabbstart

```sh
dunder build -o build/storm
```

### Som MCP-server (`storm-model`)

Servern startas med `./build/storm --model-mcp` och är registrerad i
[`.mcp.json`](../../.mcp.json). En agent kan anropa flera verktyg i följd
eller kombinera en hel byggsekvens i ett enda atomärt anrop med `model_batch`.

### Via CLI (`--model` och `--model-command`)

Samma verktygskatalog och schemavalidering finns direkt från kommandoraden:

```sh
./build/storm --model-command '{"name":"tools/list"}'
./build/storm --model lykta.stormmodel.json --model-command '{"name":"model_batch","arguments":{"operations":[
  {"tool":"model_new","arguments":{"name":"Lykta"}},
  {"tool":"model_create_part","arguments":{"name":"Fot","primitive":{"type":"cylinder","radiusBottom":0.32,"radiusTop":0.22,"height":0.16,"segments":16},"material":{"red":0.18,"green":0.19,"blue":0.22,"metallic":0.85,"roughness":0.35}}},
  {"tool":"model_inset","arguments":{"part":"Fot","select":{"facing":"top"},"amount":0.25,"tag":"sockel"}},
  {"tool":"model_extrude","arguments":{"part":"Fot","select":{"tag":"sockel"},"distance":0.08,"tag":"pelare_bas"}},
  {"tool":"model_recenter","arguments":{}}
]}}'
./build/storm --model lykta.stormmodel.json --model-command '{"name":"model_preview","arguments":{"view":"turnaround","savePath":"lykta.png"}}'
./build/storm --model lykta.stormmodel.json --model-command '{"name":"model_export_glb","arguments":{"path":"lykta.glb"}}'
```

## Arbetsflöde för agenter

1. **Skapa delar och former** med `model_create_part` (`box`, `sphere`,
   `icosphere`, `cylinder`, `cone`, `torus`, `capsule`, `plane`, `lathe`,
   `extrude_profile`, `tube`, `custom`, `empty`).
   - `tube` stöder Catmull-Rom-utjämning (`smoothSteps` 0–12) och elliptiskt
     tvärsnitt (`aspect: [sx, sy]`) för mjuka öron, ben och svansar.
   - `cone` tar `radiusBottom`, valfri `radiusTop` (stympad kon) eller `radius`.
   - `material.hex` (`#RRGGBB`) konverterar sRGB automatiskt till linjär PBR-RGB.
2. **Spegla par och skulptera organiskt**:
   - `model_duplicate_part` med `mirrorAxis` (`"x"`, `"y"`, `"z"`) speglar både
     transform, lokal mesh och ytorientering (lindning) för vänster/höger-par.
   - `model_sculpt` tillämpar lokala 3D-penslar (`grab`, `inflate`, `flatten`,
     `smooth`) med kubisk avklingning runt `center`/`radius` och valfri
     `symmetry`.
3. **Välj ytor och punkter semantiskt** med `select`:
   - `facing`: riktning som `[0, 1, 0]` eller `"top"`, `"bottom"`, `"left"`,
     `"right"`, `"front"`, `"back"`.
   - `tag`: namn på ytgrupper (primitiver taggar automatiskt t.ex. `"top"`,
     `"bottom"`, `"side"`, `"front"`, `"back"`, `"left"`, `"right"`).
   - `box` (`min`/`max`), `axis` (`"x"`/`"y"`/`"z"` med `min`/`max`),
     `indices`, `all` och `invert`.
4. **Kedja redigeringar via taggar**: ge nya ytor från `model_extrude` eller
   `model_inset` egna `tag`/`sideTag`/`borderTag` så att efterföljande steg i
   samma `model_batch` direkt kan bearbeta dem vidare med `model_bevel`,
   `model_subdivide`, `model_transform_mesh` (med mjuk `falloff`),
   `model_deform` (`taper`, `twist`, `bend`, `bulge`, `smooth`, `noise`) eller
   `model_mirror`.
5. **Kontrollera topologi och jämför mot referensbild**: kör `model_check`
   (öppna kanter, icke-mångfalds-kanter, degenererade ytor) och `model_preview`
   (som standard en 2×2-turnaround med +X röd, +Y grön, +Z blå). Ange `zoom`
   samt `referencePath`, `compareMode` (`"side_by_side"` eller `"overlay"`) och
   `referenceOpacity` för att iterera direkt mot en referensbild.
6. **Spara och exportera**: spara källmodellen med `model_save`
   (`.stormmodel.json`, bevarar fyrhörningar och taggar), exportera `.glb` med
   `model_export_glb` och importera direkt till Studio med `editor_import_glb`.

## Verktygskatalog

| Kategori | Verktyg |
| --- | --- |
| Inspektion | `model_inspect`, `model_query_mesh`, `model_check`, `model_preview` |
| Dokument & I/O | `model_new`, `model_load`, `model_save`, `model_import_glb`, `model_export_glb`, `model_export_scene` |
| Delar | `model_create_part`, `model_edit_part`, `model_delete_part`, `model_duplicate_part`, `model_merge_parts`, `model_recenter` |
| Meshredigering | `model_extrude`, `model_inset`, `model_bevel`, `model_subdivide`, `model_transform_mesh`, `model_deform`, `model_mirror`, `model_sculpt`, `model_edit_topology` |
| Transaktion & historik | `model_batch`, `model_undo`, `model_redo` |
