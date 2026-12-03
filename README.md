# Storm

En spelmotor skriven i [Dunder](https://github.com/Mik-pe/dunder) för macOS,
Linux, iOS och Android. **Storm Studio** är motorns arbetsyta för scenredigering på datorn.
**First light** är en exempelbana med fysik som kan provspelas i fönster
eller stegas från en agent. Räven Vallmo och hennes glänta hör till spelet
[Blomsterskogen](https://github.com/Mik-pe/blomsterskogen).

![Storm Studio med den rörliga lampan, kalkstenssockeln och turkost indirekt ljus på porslinet](docs/studio-graphite.png)

## Kom igång

Installera Dunder 1.2.0 eller senare. Första bygget behöver Git i
`PATH` och nätåtkomst för de låsta källkodsberoendena.

- **macOS** använder systemets Metal och AppKit. Editorns typsnitt är Arial.
- **Linux** behöver Vulkan-laddaren, en drivrutin med Vulkan-stöd och
  SDL 2 för fönstret. Editorn söker efter DejaVu Sans och Liberation Sans.
- `--font SÖKVÄG` låter dig välja typsnitt. `glslangValidator` används
  för att generera om Vulkan-shaders efter en shaderändring.

```sh
dunder run                         # Öppna Studio
dunder run -- --play               # Provspela First light
dunder run -- --capture a.ppm      # Spara en fönsterlös bild
dunder run --example scene         # Prova ECS, glTF och text utan fönster
dunder run -- --help
```

Studio öppnar scenväljaren. Där finns dina senaste scener, **New scene**,
**Browse files** och fyra exempel. Välj **Material study** och klicka på
**Animate light** i 3D-vyn eller tryck **Q** för att
låta lampan svepa över kalkstenssockeln. När ljusfläcken passerar under
porslinsklotet får undersidan en turkos ton från stenen. **Pause light**
stannar lampan. Du kan också flytta **Light shuttle** i inspektören.
[Jämför porslinet med och utan den andra studsen](docs/startscen-tvastudsljus.png)

### Styrning

- **Studio.** Dra med vänster musknapp i 3D-vyn för att rotera runt en
  punkt. Skrolla med två fingrar eller mushjulet för att zooma. Håll
  Skift och dra för att panorera, eller dra med höger- eller mittenknappen.
  Klicka på **Center selection** eller tryck C för att centrera det valda objektet.
- **Urval.** Klicka på ett objekt i 3D-vyn eller välj dess rad i
  **Outliner**. Hörnmarkeringarna i 3D-vyn visar urvalet. Dra i X, Y eller Z för att flytta objektet längs en axel. Sökresultaten visar objektens plats i hierarkin, även i stängda grenar. I smala
  fönster kan du växla mellan vyn, hierarkin och inspektören.
- **Redigering.** Byt namn i **Inspector**. Flytta ett objekt i steg om 0,25 med
  positionsfältets plus och minus. Dra ett reglage för att prova
  dig fram eller klicka på talet för att skriva ett exakt värde.
  Retur godkänner och Esc avbryter. Ångra med Cmd+Z på macOS eller
  Ctrl+Z på Linux. Lägg till Skift för att göra om. Knapparna finns också
  i verktygsraden. Tabb och Skift+Tabb flyttar fokus och piltangenterna
  ändrar ett fokuserat reglage.
- **Scenen.** Öppna **Scenes** för att välja bland dina senaste scener och fyra
  medföljande exempel, bläddra bland filer eller skapa en tom scen med **New scene**.
  **Save** frågar efter namn och mapp första gången. Därefter sparar den till samma fil.
  Välj **Marble run → Play game** för att styra kulan med WASD eller
  piltangenterna. Mellanslag bromsar. I **Beacon** siktar du med pilarna
  och skjuter med mellanslag. Båda använder dina senaste scenändringar.
  **Preview scene** öppnar andra scener med en fri kamera. Flytta med WASD
  och vrid med högerdrag.
  **Stop** eller Esc tar dig tillbaka till redigeringen.
- **Musik.** Välj **Scene music**, öppna *Mimikpanik* eller välj **New song**.
  **Listen** spelar låten och markerar steget som hörs. Klicka på en ruta och
  välj ton eller paus. **Use in scene** kopplar låten till banan. Spara med **Save**.
  [Musik i din egen bana](docs/spelutveckling.md#musik-på-banan)
- **Arbetsyta.** Öppna **Layout** för att välja Graphite eller Paper,
  täthet och sidopanelernas synlighet och bredd. Studio sparar valen
  automatiskt. **Reset defaults** återställer arbetsytan.
- **Vy.** T växlar glas, G skuggor, E färgtoning och glöd, F fokusläge
  och R återställer kameran och kloten i materialstudien. Esc lämnar
  pågående inmatning, stänger arbetsytans inställningar eller avslutar Studio.
- **First light.** WASD eller piltangenterna styr spelaren och
  mellanslag hoppar. Q pausar och R börjar om.

### Flaggor

| Flagga | Verkan |
| --- | --- |
| `--frames N` | Rita N bildrutor och avsluta. |
| `--capture FIL.ppm` | Spara en fönsterlös PPM-bild på 1280 × 800 pixlar. |
| `--eye x y z` | Starta kameran vid en given punkt med blicken mot scenens mitt. `--at x y z` anger målpunkten. `--yaw` och `--pitch` anger egna vinklar. |
| `--glb MODELL.glb` | Placera en modell på Studions podium, skalad för att rymmas i 3D-vyn. |
| `--texture GOLV.ppm` | Lägg en Storm-capture på materialstudiens golv. |
| `--no-glass`, `--no-shadows`, `--no-aa` | Stäng av glaset i Studio, skuggorna respektive FXAA. |
| `--effects`, `--no-post` | Aktivera respektive stäng av färgtoning och glöd vid start. `--no-post` har företräde. |
| `--font SÖKVÄG` | Välj ett annat UI-typsnitt. |
| `--studio-settings FIL` | Läs och spara arbetsytans inställningar i en egen fil. Kan även användas vid bildfångst. |
| `--particles FIL` | Öppna en partikeleffekt och se ändringarna när filen sparas. |
| `--scene BANA.json --watch` | Öppna en sparad First light-bana och läs om den när filen ändras. |
| `--trace` | Skriv renderarens steg. |

`--help` listar även flaggorna för Studio-dokument och agentverktyg.
Inspektören har reglage för kantutjämning samt färgtoning och glöd.
[Jämför kantutjämningen](docs/kantutjamning.png) · [Materialstudien på Metal](docs/materialstudie-macos.jpg) · [Materialstudien på Vulkan](docs/materialstudie-linux.jpg)

## Kör First light på telefonen

Mobilbygget startar direkt i spelet. Dra från styrplattans mitt för att röra
dig. Dra förbi hoppringen för att hoppa i samma riktning. Spelet och
typsnittet ingår i installationen.

Kör `dunder --list-targets`. För mobilbyggen behövs `arm64-android`,
`arm64-ios` och `arm64-ios-simulator` för respektive plattform. Saknas
målet i din installation kan du bygga kompilatorn från källkod.
Mobilstödet finns i [Dunder 409dedf](https://github.com/Mik-pe/dunder/commit/409dedf5eb3ad4467fe3ef9785527bbc45c4e374).
Med denna revision eller en senare i `../dunder` väljer följande kommando den nybyggda kompilatorn.

```sh
export DUNDER="$(cd ../dunder && ./tools/bootstrap.sh)"
```

För Android behövs JDK, `zip`, Android SDK Platform 36 eller senare
och Build-Tools 35 eller senare. Välj en arm64-enhet med Vulkan och Android 8.0 eller senare.
Hämta serienumret med `adb devices` och använd det på båda kommandoraderna.

```sh
dunder run --locked tools/mobile.ddr -- android
adb -s "$SERIAL" install -r build/mobile/storm.apk
adb -s "$SERIAL" shell am start -n se.storm.firstlight/android.app.NativeActivity
```

För iOS-simulatorn behövs en Apple Silicon-Mac med Xcode. Välj en startad
simulator med iOS 17 eller senare i `xcrun simctl list devices booted`.

```sh
dunder run --locked tools/mobile.ddr -- ios-simulator
xcrun simctl install "$UDID" build/mobile/simulator/Storm.app
xcrun simctl launch "$UDID" se.storm.firstlight
```

För en registrerad iPhone eller iPad väljer du ett Apple Development-certifikat
och en utvecklingsprofil som omfattar enheten och appens id. `--bundle-id`
låter dig använda id:t för ditt team. Enhetens id visas i `xcrun devicectl list devices`.

```sh
dunder run --locked tools/mobile.ddr -- ios --bundle-id "$APP_ID" --identity "$IDENTITY" --profile "$PROFILE"
xcrun devicectl device install app --device "$DEVICE" build/mobile/device/Storm.app
xcrun devicectl device process launch --device "$DEVICE" "$APP_ID"
```

Androidpaketet signeras med utvecklarens debugnyckel. Ett iOS-enhetsbygge
utan signeringsargument ger en ad hoc-signerad app för binärinspektion.

### Paketera ett eget mobilspel

Låt spelets kompositionsrot skapa en `storm.app.mobile.Player` med sitt
projekt och sina livscykelfunktioner. På iOS startar `main` UIKit-värden.
På Android exporterar roten `ANativeActivity_onCreate` och ansluter spelaren
till aktiviteten. First light visar båda ingångarna i [src/main.ddr](src/main.ddr).

För ett Android-spel med tung 3D-grafik kan kompositionsroten använda
`android.install_game_with_budget` och ange högsta antal renderade pixlar med
`gfx.PixelBudget::new`. Kameran och pekytorna följer fortfarande hela fönstret.

Ange spelets id i `[app].bundle_id` i dess `dunder.toml` eller med
`--bundle-id`. Kör sedan verktyget från Storms rot med sökvägen till spelet.
Det byggda paketet hamnar i spelets egen `build/mobile/`.

```sh
dunder run --locked tools/mobile.ddr -- android --project "$SPEL"
dunder run --locked tools/mobile.ddr -- ios-simulator --project "$SPEL"
```

## Skapa och styr partikeleffekter

Jonstorm är ett interaktivt partikelexempel. Flytta pekaren för att dra med
dig virveln. Klicka eller tryck mellanslag för att skicka en puls genom
fältet. T pausar och R spelar om förloppet från samma slumpfrö.

![Jonstorms ljusband och gnistor i rörelse](docs/jonstorm.jpg)

```sh
cd examples/particles
dunder run --locked
dunder run --locked -- --seed 42 --tick 228 --burst --capture /tmp/jonstorm.ppm
```

Från reporoten kan du öppna en egen effekt direkt eller placera den på
noder i ett vanligt scendokument. Nattbassängerna använder samma effektfil
i två fontäner med olika startsteg, skala och riktning.

```sh
dunder run --locked -- --particles examples/particles/effects/tidvatten.storm.particles.json --seed 731083 --tick 231
dunder run --locked -- --document examples/particles/scenes/nattbassangerna.storm.json --effects
```

[![Tidvattens två fontänstrålar och den expanderande vågen](docs/tidvatten.jpg)](docs/tidvatten.mp4)

[Se Tidvatten i rörelse](docs/tidvatten.mp4) · [Effektformat och exempel](docs/partikeleffekter.md) · [Se Jonstorm i rörelse](docs/jonstorm.mp4)

## Spela Storm Arcade

Öppna biblioteket, välj ett kort med musen eller piltangenterna och
tryck Retur. Esc tar dig tillbaka till samma kort. De tolv spelen
täcker bland annat plattformshopp, racing, glidflygning, förstaperson,
tornförsvar och Snake. Varje spel har egna regler, styrning och slutvillkor.

![Storm Arcade med tolv spel i det inbyggda biblioteket](docs/arkad.jpg)

```sh
cd examples/arcade
dunder run --locked
dunder run --locked -- --game snake
dunder run --locked -- --game beacon --level levels/beacon.storm.json
```

För att bygga ett eget spel kan du följa en bana från fil till första
simuleringssteget, vidare till en spelbar scen och ett test som klarar banan.
[Spelen och deras kontroller](examples/arcade/README.md) · [Bygg ett spel i Storm](docs/spelutveckling.md) · [Redigera en bana](examples/arcade/banor.md)

## Spela och skriv Nattpost

Nattpost är ett berättelsespel om den sista postturen efter en storm.
Sex kapitel, 55 scener och 92 val leder till fyra olika slut. I spelet
kan du spara mellan kapitlen och fortsätta på samma plats nästa gång.

```sh
cd examples/nattpost
dunder run --locked
```

Ändra text eller lägg till en scen i en `.story`-fil och tryck **T** i
spelfönstret. Din plats och dina tidigare beslut följer med. Samma
kapitel går att provspela från terminalen.
[Spela, ändra en scen och prova vägval](examples/nattpost/README.md) · [Byggtid och utvecklingstid](docs/berattelse-prestanda.md)

![Nattpost med kajen, berättelsen och tre spelbara vägval](docs/nattpost.jpg)

## Paketera ett spel

```sh
dunder run --locked tools/ship.ddr -- examples/nattpost
```

På Mac får du en ZIP med **Nattpost.app**. På Linux får du en tar.gz med
spelet och kapitlen. Kommandot skriver sökvägen till det färdiga arkivet
i spelets `build/dist/`. Mottagaren packar upp och startar spelet utan
att installera Dunder eller Storm. Byt till `examples/arcade` för att
paketera alla tolv arkadspel tillsammans.
[Egna spel, resurser och plattformar](docs/spelutveckling.md#paketera-och-dela)

## Använd motorn i ett spel

Ett spel väljer de moduler det använder ur `storm`. Det behöver också
`storm-gfx` för grafikgränssnittet när det ritar.
`storm-metal` och `storm-vulkan` ansluter de inbyggda fönstren.
`storm-vk` innehåller Vulkans bindningar. `storm-studio` är arbetsytan
och `storm-mcp` är MCP-protokollet. Med `storm-audio` kan spelet ladda WAV, mixa samtidiga
röster och schemalägga ljud på samplingsnivå. [Spela ljud med Storm Audio](packages/storm-audio/README.md)

Paketen kan testas var för sig. [Paketgränserna](docs/design.md#1-paketgränser) · [Egna shaders, compute och flera färgmål](docs/rhi.md)

Lägg till motorpaketet i spelets `dunder.toml` med en full Git-commit.
Exemplet använder den verifierade paketversionen. Kör `dunder build`
och checka in spelets `dunder.lock`.

```toml
[dependencies]
storm = { git = "https://github.com/Mik-pe/storm.git", rev = "be71bc853aacc78ab19c67f5f25fca186991c28b", subdir = "packages/storm" }
```

Till exempel kan ett fönsterlöst program använda fysik eller matematik
direkt.

```dunder
capability stdio
import storm.math as math

fn main() -> i32 {
    first := math.vec3(1.0, 2.0, 3.0)
    second := math.vec3(2.0, 0.0, 1.0)
    print(math.dot(first, second).str())
    0
}
```

För ett 2D-spel implementerar du `storm.app.canvas.Game` och skickar
spelet till `canvas.project`. För ett spel med scengraf implementerar du `storm.app.Project`.
Spelet lämnar sin graf genom `graph` och sin kamera och belysning
genom `output`. Det tar emot simuleringsindata i `fixed_update` vid
60 Hz. Välj `app.Hud.Graphics` för en HUD med bilder och former eller
`app.Hud.Text` för text. Rita innehållet i `draw_hud`.
`app.ProjectLifecycle` kopplar grafikinitiering, egna ritsteg, scenbyte
och städning till projektet. Anropa `app.run` i spelets `src/main.ddr`
med vald öppningsfunktion, eller `app.run_on` med egen `Device` och
`FrameSource`.
[Spellivscykeln](docs/design.md#21-spelprojekt-och-studio) · [First lights projekt](src/first_light/app.ddr) · [Plattformsvalet](src/main.ddr)

Rena moduler som `storm.math`, `storm.ecs`, `storm.time`,
`storm.physics` och `storm.scene` går att använda med manifestet ovan.
`storm.scene.codec` kodar scener i minnet. Ge beroendet `filesystem`
när spelet behöver `storm.scene.file` eller vill läsa tillgångar.
Backendpaketen deklareras i det program som öppnar fönstret.
[Kapabilitetsgränserna](docs/design.md#6-agentprotokoll-och-kapabiliteter)

För en fysikvärld med egna kroppshandtag, rotation och viloläge
använder du `storm.physics.world.World`.
[Fysikens API och mätningar](docs/physics.md)

### Bygg ett eget gränssnitt

Sjöljus visar två utseenden för samma dykutrustning. Byt mellan Lagun och
Korall, ändra lampans linsöppning och dra i förhandsvyn för att vrida
lampan. Båda utseendena använder Storms knappar, flikar och reglage.

```sh
cd examples/ui
dunder run --locked
dunder run --locked -- --skin korall --capture korall.ppm
```

Välj färger, typografi, avstånd och hörnradier i projektets tema.
Komponenterna använder samma tillstånd för mus och tangentbord när temat
byts. [Så bygger du vyn](docs/ui.md) · [Körbart exempel](examples/ui)

### ECS

En entitet har ett index och en generation. När entiteten förstörs
skyddar generationen mot att ett gammalt handtag träffar nästa entitet
på samma plats. `ecs.Pool<T>` lagrar komponenterna tätt.

```dunder
import storm.ecs as ecs

struct Position { x: f32, y: f32 }

fn main() -> i32 {
    mut entities := ecs.EntityAllocator::new()
    mut positions := ecs.Pool<Position>::new()
    entity := entities.create()
    _ := positions.insert(entity, Position { x: 1.0, y: 2.0 })
    positions.get_mut(entity).x = 3.0
    assert(positions.get(entity).x == 3.0)
    _ := positions.remove(entity)
    0
}
```

`ecs.join2` och `ecs.join3` returnerar matchande entiteter och täta index
för varje pool. Samla handtagen innan du tar bort komponenter eftersom
`remove` kan flytta sista raden till den borttagna platsen.

### glTF och text

Med `filesystem` kan ett projekt läsa en glTF-modell och rasterisera sitt
UI-typsnitt. Det här exemplet läser en mesh och skapar textens layout
utan att öppna ett fönster.

```dunder
capability stdio
import storm.assets.gltf as gltf
import storm.text as text

fn main() -> i32 {
    doc := gltf.load("model.glb")
    if !doc.ok { print(doc.error); return 1 }
    mesh := gltf.load_mesh(&doc)
    if !mesh.ok { print(mesh.error); return 1 }
    stream := gltf.interleave(&mesh)

    face := text.load_font(24.0)
    if !face.ok { print(face.error); return 1 }
    mut atlas := text.Atlas::new(1024, 1024)
    if !atlas.add_text(&face, "Storm") { return 1 }
    quads := atlas.layout("Storm", atlas.raster_size(), 32.0, 32.0)
    print(f"floats={stream.len} quads={quads.len}")
    0
}
```

Vertexströmmen bär position, normal, UV och tangentram. Atlasen lagrar
en täckningsbyte per pixel och ger textlayouten rektanglar med
atlas-koordinater. Studio använder samma moduler för modellinläsning
och text. Prova en modell med `dunder run --example scene -- MODELL.glb`.
[Det fönsterlösa exemplet](examples/scene.ddr)

## Ljusbrunn

Öppna ljusstudien i Studio. Två dolda ljusbågar i brunnens innervägg
färgar porslinskulan och basaltens kanter i turkost och violett. Flytta kulan eller ändra
ljusytornas material för att se hur färgen följer med.

```sh
dunder run -- --document examples/lighting/ljusbrunn.storm.json --effects
```

![Porslinskula ovanför en basaltbrunn med turkost och violett ljus](docs/ljusbrunn.jpg)

Ange `indirect` i ett eget scendokument för att använda samma belysning.
Tvåkammarprovet visar vad som händer när en vägg skärmar av färgstudsen.
[Ljusprober i egna scener](docs/design.md#indirekt-ljus-från-scenen) · [Tvåkammarprovet](examples/lighting/indirect.storm.json)

## Ljusschakt

Två dolda paneler lyser uppåt. Ljuset når porslinet först när det
reflekterats från det matta taket. Byt `indirect.bounces` från `2` till
`1`, gör taket svart eller släck en panel för att se var färgen kommer ifrån.

```sh
dunder run -- --document examples/lighting/ljusschakt.storm.json
```

![Samma porslin i Ljusschaktet med en studs till vänster och två till höger.](docs/ljusschakt.jpg)

## Spara och redigera en Studio-scen

Bygg programmet och starta en lokal Studio-session. Lägg till
`--editor-headless` för en session på en fönsterlös yta.

```sh
dunder build -o build/storm
./build/storm --editor-session .storm-editor
```

Medan sessionen är öppen kan du köra kommandon från en annan terminal.
Exemplet sparar och öppnar dokumentet i reporoten.

```sh
./build/storm --editor-session .storm-editor --editor-command '{"name":"editor_inspect"}'
./build/storm --editor-session .storm-editor --editor-command '{"name":"editor_create","arguments":{"name":"Ny kub","shape":"cube"}}'
./build/storm --editor-session .storm-editor --editor-command '{"name":"editor_undo"}'
./build/storm --editor-session .storm-editor --editor-command '{"name":"editor_redo"}'
./build/storm --editor-session .storm-editor --editor-command '{"name":"editor_save","arguments":{"path":"scen.storm.json"}}'
./build/storm --editor-session .storm-editor --editor-command '{"name":"editor_load","arguments":{"path":"scen.storm.json"}}'
```

Öppna ett sparat Studio-dokument vid uppstart med
`./build/storm --document scen.storm.json`. Efter en lyckad laddning
börjar en ny redigeringshistorik och noderna får nya handtag.
Kör `editor_inspect` igen om du vill fortsätta redigera dem.
Knapptrycken **Undo** och **Redo** använder samma historik som kommandona.

MCP-servern `storm-editor` kopplar till den öppna sessionen och erbjuder
samma verktyg, inklusive sökning, objektval, skapande, transform,
material, synlighet, radering, `.glb`-import (`editor_import_glb`) och
PNG-bild. CLI:t listar verktygen med
`./build/storm --editor-command '{"name":"tools/list"}'`.
[MCP-konfigurationen](.mcp.json) · [Scendokumentets format](docs/design.md#31-scenfiler-och-redigeringskommandon)

## Skapa och redigera 3D-modeller med en agent

Paketet `storm-model` låter agenter skapa och redigera spelklara `.glb`-modeller
via MCP-servern `storm-model` (`./build/storm --model-mcp`) eller direkt via
CLI:t med samma JSON-verktyg.

```sh
./build/storm --model-command '{"name":"tools/list"}'
./build/storm --model kanna.glb --model-command '{"name":"model_batch","arguments":{"operations":[
  {"tool":"model_new","arguments":{"name":"Kanna"}},
  {"tool":"model_create_part","arguments":{"name":"Kropp","primitive":{"type":"lathe","points":[[0.0,0.0],[0.35,0.0],[0.42,0.5],[0.26,0.9],[0.30,1.05]]}}},
  {"tool":"model_subdivide","arguments":{"part":"Kropp","mode":"catmull_clark","iterations":1}},
  {"tool":"model_recenter","arguments":{}}
]}}'
./build/storm --model kanna.glb --model-command '{"name":"model_preview","arguments":{"view":"turnaround","savePath":"kanna.png"}}'
./build/storm --model kanna.glb --model-command '{"name":"model_compare","arguments":{"referencePath":"ref.png","savePath":"kanna-diff.png","yaw":0.6,"pitch":0.25}}'
```

`model_batch` kör multipla steg atomärt som en ångerbar transaktion (inklusive
`sdf`-primitiver med Surface Nets, `model_simplify` med quadric edge collapse,
`model_paint` med 3D-penslar, procedurmönster och normal-/AO-inbakning, samt
`model_set_skeleton` med `hingeX`/`minAngles`/`maxAngles`, `model_auto_skin` med
Dual Quaternion Skinning, `model_pose_ik` för begränsad IK med `pole` och
`keepEndFlat`, `model_set_animation` och `model_pose` från en ren bind-pose).
Med `model_check` (`pose`/`poseTime`) verifieras ledgränser och tasskollisioner,
och med `model_compare` (inklusive `view: "turnaround"`, `pose`/`poseTime` och
`showSkeleton`) får agenten tillbaka både en 2×2-diagnosbild och strukturerad
JSON med silhuett-IoU, färgpoäng och världskoordinater för största avvikelserna. Redigerade
`.glb`-filer laddas direkt med `--glb kanna.glb` eller importeras i Studio med
`editor_import_glb`.
[Dokumentationen för storm-model](packages/storm-model/README.md) · [MCP-konfigurationen](.mcp.json)

## Provspela First light med en agent

```sh
dunder build -o build/storm
./build/storm --play
./build/storm --scene bana.json --watch
```

MCP-servern `storm` kör `./build/storm --mcp`. Agenten kan läsa
scenen med `storm_inspect`, skapa eller ändra en bana, stega med
`storm_step` och hämta en GPU-renderad PNG med `storm_preview`.
`storm_save` skriver den författade banan för `--scene`.
[MCP-konfigurationen](.mcp.json)

## Bygg och verifiera

```sh
dunder check
dunder check --target x86_64-linux       # Typkontrollera Linux från macOS
dunder run tools/check.ddr               # Verktyg, exempel och testsviter
dunder test                              # Kör också i varje packages/*
dunder run tools/build-time.ddr          # Mät på Mikparchy
```

Metals självtest med pixel- och fönsterprov körs från sitt paket.
Vulkans fönsterlösa test provar UI-bufferten och kan även köras mot
en värdägd yta med `-- --surface`.

```sh
(cd packages/storm-metal && dunder run tools/selftest.ddr)
(cd packages/storm-vulkan && dunder run tools/selftest-ui.ddr)
```

På macOS ger `dunder build --app -o build/Storm.app` en app som du
öppnar med `open build/Storm.app`. LaunchServices aktiverar fönstret
för tangentbordet vid öppning. Om Storm startats från ett agentskal
kan du behöva klicka på fönstret först. Texten rastreras i skärmens
pixeltäthet.

En olåst Wayland-session behövs för att inspektera Linux-fönstret och
prova indata. `hyprctl monitors` visar om låsytan ligger över fönstret.
Fönsterlös Linux-QA kan använda `--capture bild.ppm --frames 1` också
över SSH.

Efter en ändring i GLSL kör du `dunder run tools/shaders.ddr` för att
generera SPIR-V. `dunder run tools/shaders.ddr -- --check` jämför
utdata med den incheckade modulen. Efter en ändring i Vulkans
bindningar kontrollerar du genereringen mot Khronos register med
`dunder run tools/vk.ddr -- /tmp/vk.xml --check`.
[Khronos Vulkan-register](https://raw.githubusercontent.com/KhronosGroup/Vulkan-Docs/main/xml/vk.xml)

Storm används för att utveckla Dunder genom ett körbart program.
Språkbristerna bokförs i [dogfoodloggen](docs/dogfood.md).
Byggbudgeten, testerna och reglerna för direkt push till `main`
står i [AGENTS.md](AGENTS.md).
[Storms arkitektur](docs/design.md) · [Nästa steg](docs/next-steps.md)
