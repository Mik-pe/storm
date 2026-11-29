# Storm — design från första principer

> Status: **levande dokument** — uppmätt 2026-11-29 mot trädet efter
> `storm-gfx`, Metal-backenden, Blomsterskogen, materialtexturerna (3b),
> glTF-bilderna med samplare per textur (3c) och de linjära texturerna (3d,
> steg 1–3), efter uppdelningen av Studio, renderare och modellinläsning,
> efter att pipeline.ddr fick förstöra det den skapar (§3b), och efter att
> HUD-adaptern togs bort (§2.1).
> Skrevs efter djupbufferten, av en
> blend-bugg: två pipelines blenda med `ONE_MINUS_DST_COLOR`/`SRC_ALPHA`
> (5/6) i stället för `SRC_ALPHA`/`ONE_MINUS_SRC_ALPHA` (6/7). Någon skrev
> heltalen för hand och läste tabellen baklänges. Det här dokumentet
> beskriver strukturen där det felet inte går att skriva — och där nästa
> fel av det slaget (Metal har andra tal: `SourceAlpha` är 4, inte 6) inte
> heller går.

## 0. Principer

1. **Fel som är omöjliga att skriva behöver inga tester.** Ett `u32`-fält
   bär ingen information om vad det får innehålla. En enum gör.
2. **Raw FFI är en implementation-detalj, inte ett API.** Bindings mot
   libvulkan och mot Objective-C-runtingen översätter mellan två världar.
   Allt som vet vad `5` betyder, eller vad `"setRgbBlendOperation:"` heter,
   bor i det lagret — och ingen annanstans.
3. **Ett paket, ett ansvar.** En backend är binds, tjänster och orkestrering.
   "Vad är VkBlendFactor" och "hur ser tool-chipen ut" hör inte hemma i
   samma kompileringsenhet.
4. **Ägarskap är explicit.** En god-struct med 130 fält betyder att varje
   funktion kan röra allt. Den som skapar en resurs äger den och släpper
   den — i omvänd ordning, och genom att värdet konsumeras (`close(move self)`).
5. **Errors är värden.** `r.stage = 17` + en uppslagstabell är ett outypat
   fel. `Result<T, E>` är typat, testbart och självbeskrivande.
6. **Pixelbevis krävs för grafik.** En capture är ett faktum. Ännu bättre
   är en self-test som läser pixlar och input och kan köras igen.
7. **Plattformsvalet görs i `src/main.ddr`.** Där väljs både det interaktiva fönstret och renderaren för bildexport. Spel, editor och agentprotokoll använder samma scen och renderingskontrakt på båda plattformarna.

## 1. Nuläge (mätt i koden, 2026-11-28)

- **storm-gfx**: tre moduler (`gfx.ddr` kontraktet, `readback.ddr` den
  lästa bilden, `tangents.ddr` MikkTSpace) med `Frame`, `Input` med `Key`
  som bitar i en `u32`, `Mouse` med `scroll`, `Sky`, `Surface`, `Texture`, `Sampler`,
  `Vertex` och `PostProcess`. `Device` beskriver pass, ritning, texturer
  och bildläsning. `FrameSource` beskriver tid och indata. Anrop som kan misslyckas
  returnerar `Result`. **Ramens ljus är en hook, inte ett argument:** `set_sky(&Sky)`
  efter `start_frame → Ready`, en gång per ram, före det första passet; `shadow_begin`,
  `sky` och `mesh` tar varken sol, himmelsfärger eller skuggmatris. Före hooken
  (2026-11-28) levererades samma `Sky` på tre ställen med tre signaturer —
  `shadow_begin(&Sky)`, `sky(&ivp, &sun, &zenith, &horizon)`, `mesh(…, &Sky, …)` —
  och varje backend höll sitt eget "har jag bundit det här reda": Metal en
  `last_light: [f32; 36]` + `scene_globals_bound` (en 36-floats-jämförelse per
  draw), Vulkan en 144-byte-push per draw. Kontraktet lovade att himlen är
  "samma värde varje pass skickar till `sky()`", men ingenting höll det. Nu är
  det sant av konstruktion: backends sparar (`r.sky`, en `@c_layout`-post på
  Vulkan som är uniformens egen layout, 36 floats; `gfx.Sky` direkt på Metal),
  och varje pass läser där. En hook utan effekt är `.Ok(())` som default, så
  en test-backend utan ljus behöver inte skriva den. Geometrihjälparna äger vertexformatet — meshens
  (`Vertex`, `VERTEX_FLOATS`/`VERTEX_BYTES` och offsets, `vertex_at`/
  `put_vertex`) och UI-strömmens (`UiVertex`, `UI_FLOATS`/`UI_BYTES`/
  `UI_COLOR_OFFSET`/`UI_PUSH_BYTES`, `push_ui_vertex`): `storm-ui`:s canvas
  skriver genom den ena, båda backendar beskriver sin layout från den andra,
  och ingen av dem har en stride, ett attribut-offset eller ett antal floats
  av sitt eget (var `8`/`16`/`32` i sju filer i tre paket, räknade
  2026-11-28). Sjutton tester, inga med fönster.
- **0 råa enum-heltal** i pipeline-state (var 135 före steg 2, 3 före 3a).
  Vertexlayouten ägs av `records.vertex_input()` + `records.apply_vertex_input`
  och deklareras identiskt av `pipeline.ddr` och `shadow.ddr`. **0 råa
  `sType`-tal** (var 135 i nio moduler): `layout.ddr` genereras ur `vk.xml`
  och varje post har en `new()`-fabrik som skriver strukturtypen, så talet
  finns på en rad per post i en fil ingen skriver för hand (§6).
- **Enums är ett eget lager, och lagret är ett eget paket:** `storm-vk/enums.ddr`
  (genererad, §6) har 36 `pub enum`, 35 konverterare, `result_name`, `result_of`
  och tre konstanter — inget `unsafe`, ingen import, inget Storm. Storms skrivare av
  C-poster (`apply_blend`, `apply_vertex_input`, `apply_ui_vertices`,
  `transition_image`) och de värden de skriver (`Blend`, `alpha_over`,
  `shadow_max`, `Transition`, `to_present`) står i
  `storm-vulkan/records.ddr`. Inga namngivna `u32`-konstanter lever kvar i
  `layout.ddr`; allt är enums, och registret äger talen
  (`tools/vk.ddr --check`). En image-barriär är ett `Transition`-värde —
  layouter, accesstar och stadier som enums — och `transition_image` den
  enda som spelar in en: sju handskrivna barriärposter i sex moduler (med
  `u32`-parametrar som varje anropare fyllde med
  `enums.x(.Variant)`) blev sju enradersanrop, och de två combined-maskerna
  Storm adderade med `+`/`.bit_or()` på talen är namngivna varianter i
  registret (`TransferReadWrite`, `ColorDepthWriteDepthRead`). Det enda
  talet i ett `Transition` är presentationens layout, en
  extensionskonstant registret numrerar utan att `ImageLayout` har den som
  variant. Sex captures (spel, studio, Fox, utan efterbehandling, utan
  skuggor, `--texture` genom blit-kedjan) AE = 0, räknade per pixel.
- `state.ddr` `Renderer`: **62 fält** (121 före Renderer-uppdelningen; 72
  efter steg 3; mätt 2026-11-28 med två räknare, rader med `:` i strukturen
  minus kommentarer och `namn:` i radens start — båda 62; sedan dess har
  `93baa0a` tagit `meshSetLayouts` och `f6c663a` bytt `last_light`-formen
  mot `sky: Sky`). Åtta Storm-poster ligger hos sin ägare (`depth.Depth`,
  `ui.Atlas`, `ibl.Environment`, `shadow.Shadow`, `texture.Material`,
  `post.Stage`, `headless.Capture`, `Sky`) och sex poster är registrets
  (`api`, `properties`, `memoryProperties`, `window`, `presentation`,
  `pendingPass`); de övriga 48 ligger platt i fyra sorter (§3b),
  de flesta frame-state och swapchain-handtag. Varje modul tar `&mut Renderer`. Ägarskapet är redan
  modulvis (varje modul har sin `create`/`destroy`) — §3b.
- **Setup-fel är ett returvärde, inte ett fält.** Varje setup-funktion
  returnerar `state.SetupStep` (`Ready` eller steget som föll); `device.fail(&mut r, code, step)`
  sätter `r.lastResult` och ger steget tillbaka, så en Vulkan-kod kan inte
  rapporteras utan sin plats. Hjälpare med `&Renderer` (immutable) returnerar
  koden `-> i32` och ägaren med `&mut` binder den: `code := helper(…); if code
  != 0 { return device.fail(&mut r, code, .Step) }`.
- **Beroenden:** `storm-input -> storm-gfx` (ett `Input`-värde, ingen
  backend, inga capabilities), `storm-text -> dunder-skrift` via en låst Git-revision med `filesystem` för att läsa typsnitt,
  `src/main.ddr -> storm-vulkan, storm-metal` (de enda).
- **Spelet är fyra paket under kontraktet, inget över det.** `storm-physics`
  (translaterande rigid bodies i meter och sekunder) beror bara på
  `storm-core`; `storm-play` (autorerade scener, `Session` med fast tick
  60 Hz, `Input`-värde) på `physics` och `core`; `storm-image` (PNG-utdata,
  PNG-avkodning över Dunder-repots `zlib`, och `preview<T>`-omslag) på stdlib
  och `zlib`; `storm-mcp` (JSON-RPC på stdio,
  validerat mot sin egen katalog) på `play` och `image` och tar
  renderaren som **funktionspekare** `fn(&play.Session, string) ->
  Result<(), string>` — sammansättningsroten (`src/main.ddr: preview`) är
  den enda som vet vilken backend som står bakom den. Spelprojekt väljer sitt scenformat och levererar sin scengraf genom `runtime.Project`. Scenbevakaren i `storm-runtime` följer filens sökväg även efter ett atomärt filbyte.
- **Ett gränssnitt, två implementationer.** Materialstudien och provspelningen använder samma renderingskod på macOS och Linux. Varje paketsvit körs från sin egen rot och kontrolleras mot antalet egna `@test`.
  **En rot som inget av dem når är ett program under `tools/`, `examples/`
  eller `packages/*/tools/`** (mätt: `dunder check` utan argument =
  `src/main.ddr`, `--tests` = sviten, `--example` = manifestets exempel, i
  ett paket = dess `root`) — och `storm-metal/tools/selftest.ddr` låg
  trasigt på main i 26 timmar (`496d59b` 11-25 07:28 → rättat 11-26 09:50;
  första felet `E3099 enum variant needs a type` när `mesh` fick sina
  texturer, det andra `E2002 unknown local 'plain'` sedan `5361964`) under
  **45 committer** som alla låg inom `dunder check`:s gröna. Sedan
  2026-11-26 vaktar `tools/check.ddr` dem: den härleder rötterna ur
  katalogerna (ingen tabell), typkontrollerar varje och sig själv, och
  fallerar med namnet (utgång 1; 2 när den inte kan lista eller kompilatorn
  inte startar; kontraktet bevisat i fyra fall). Sedan 2026-11-27 vaktar
  den sviterna likadant — rotens och varje `packages/*/tests/`, med
  `--tests` inifrån sin katalog — för `dunder check` i ett paket når bara
  dess `src/`, och en test-backend som implementerar ett kontrakt är kod
  som ska följa med det (`tests/executor.ddr` stod med den gamla
  signaturen när `mesh` fick occlusion, och vart och ett av paketen
  rapporterade 0 fel; kontraktet bevisat i fem fall). Sedan 2026-11-28
  vaktar den också **registreringen**: `dunder test` samlar `@test` bara
  från moduler sviten importerar, så en testmodul utan sin `import .x as
  _`-rad i `suite.ddr` körs aldrig och sviten blir *grönare*, aldrig
  rödare (dogfood 86). Vakten mot det var ett test som kopierats in i tre
  sviter och inte i de två som behövde det (`storm-render`, `storm-studio`
  med sex moduler) — en regel att komma ihåg. Grinden härleder redan varje
  svit ur trädet, så den äger regeln en gång: varje `.ddr` bredvid en
  `suite.ddr` med `@test` ska vara en importrad där, annars utgång 1 med
  filnamnet (bevisat i sju fall i en full trädkopia). Sedan samma dag
  äger den också **varningarna**: `dunder check` avslutas med 0 fast den
  skrivit en varning, och `--unused-functions` är opt-in, så en privat
  funktion utan anropare (`storm-ui/tests/layout.ddr`:`near`) låg grönt i
  8 committer (dogfood 120). Varje rot kontrolleras med
  `--unused-functions`, kompilatorns båda strömmar läses och skrivs hela
  ut, och en `warning[`-rad fallerar roten likaväl som ett fel — roten
  namnges en gång med sina orsaker (bevisat i fyra fall i en full
  trädkopia). De tre kopiorna är
  borta. 29 rötter (8 program + 21 sviter), 40 s. Renderarens exektor
  (`render.frame.gather`, `vertex_bytes`, `load_model`) är testbar utan
  fönster: vad ett pass får, när mesh-kopian tas (bara när geometrin
  revideras — och aldrig från en främmande värld med samma revisionsnummer)
  och att en delad mesh räknas per instans
  (`packages/storm-render/tests/geometry.ddr`); rotens `tests/app_frame.ddr`
  mäter hur en laddad modell placeras och fyller vyn. Spelets transport
  (`runtime.Transport`) är det med: paus, steg, omstart, studio och
  färgkorrigering besvaras med den enda `play`-anropet ramen ska göra
  (`tests/transport.ddr`).
- **Byggtid på Mikparchy (AGENTS.md:s budget 20 s):** `tools/build-time.ddr`
  mätte **8 980 ms** på `a6e6954`, Dunder **0.13.1** (`compiler=` 7 888 ms,
  `module_load_lex_resolve` 811 ms, **1 710 funktioner**); samma träd på
  `8cc9859` (2026-11-27) mätte 9 648 och 9 633 ms med 1 608 funktioner och
  355 061 MIR-operationer — de 102 funktionerna till är kvaternioner, `Spin`
  och MikkTSpace, som nått `main` sedan dess. Samma träd
  under 0.12.0 var 18,4–19,8 s med 512 017 operationer (fynd 98): kompilatorn
  halverade byggtiden, och med den försvann 157 000 operationer — det är
  kompilatorns mått, inte Storms kod som ändrades. Historiken under 0.12.0
  står i fynd 70, 82, 98 och 100 (`e264590` 18 385/18 395 ms; `9f879c9`
  18 996 ms; `a84ade9` 14 900–15 100 ms med 1 238 funktioner; `54214f3`
  6 850 ms med 0.11.0). En stubb-`main` med hela manifestet bygger på
  207 ms och `shader.ddr`:s inbäddade SPIR-V-ord kostar 70 ms, så nästa
  budgetsänkning finns i koden `main` når, inte i de genererade arrayerna.
  **En siffra i det här avsnittet är en mätning på en kompilator:** står
  ingen version vid den gäller den inte.

Registret är ett eget paket, **`storm-vk`** (2 298 rader, allt genererat ur
`vk.xml` av `tools/vk.ddr`, noll import av `gfx`/`core`): `api.ddr` (347:
82 prototyper + `load()`), `layout.ddr` (1 479: 81 poster — 77 registriposter
med `new()` + fyra par-poster, se §6), `enums.ddr` (472: 36 enums, 35
konverterare, `result_name`, `result_of` och registrets konstanter). Det som är Storms
val står i storm-vulkan `records.ddr` (256): vertexformaten, `Blend` och
`apply_*`-skrivarna, `Transition` och image-barriären,
`DisplayEncoding`/`FrameViewport`, descriptor-orden och vad ett
swapchain-tal betyder Storm.

Lagren i storm-vulkan (4 841 rader + 4 863 genererade i `shader.ddr`), räknade 2026-11-29 med `wc -l` per fil (`surface.ddr` på 19 rader kom med RHI-delningen `09f37a2`; de 75 raderna sedan `dc61f82` är Dunder 1.0-migrationen `76ee3a2`/`d00a16e`, staging-buffer-fabriken `8a69b7f` och ibl-fixen `e161670`):

| Lager | Moduler | Rader |
|---|---|---|
| FFI-bindings | `sdl.ddr` (Storms enda handskrivna FFI; Vulkan ligger i `storm-vk`), `surface.ddr` (en yta från en värd, §2.2) | 293 |
| Storms värden ovanpå registret | `records.ddr` | 256 |
| Backend-tjänster | `device.ddr`, `pipeline.ddr`, `shadow.ddr`, `depth.ddr`, `texture.ddr`, `headless.ddr`, `ibl.ddr`, `ui.ddr`, `post.ddr` | 3 253 |
| Orkestrering | `vulkan.ddr`, `state.ddr` | 1 039 |

`ui.ddr` och `post.ddr` räknades förut som "app-nära kod". De är inte det:
var och en skapar Vulkan-resurser (`VkImage`, `VkPipeline`,
`VkDescriptorSetLayout`, ett render pass med framebuffer) och förstör dem,
och storm-metal har samma två moduler som backend-tjänster (`ui.ddr`,
`pass.ddr`). Det app-nära — vad som ritas — står i `storm-ui` ovanför
kontraktet, som anropar `ui_atlas`/`ui_draw`/`post_process` och inte vet att
modulerna finns.

Lagren i storm-metal (3 240 rader + inbäddad `shaders/storm.metal` via `@embed_file`; `shader.ddr` är `@embed_file`-raden), räknade 2026-11-29 (de 57 raderna sedan `4e67dcc` är en enda commit, Dunder 1.0-migrationen `76ee3a2`):

| Lager | Moduler | Rader |
|---|---|---|
| Runtingen | `objc.ddr` | 737 |
| Ramverkens värden | `enums.ddr`, `records.ddr` | 208 |
| Fönstret och input | `appkit.ddr` | 570 |
| Vad enheten gör, hur ett pass öppnas | `device.ddr`, `pass.ddr` | 390 |
| Backend-tjänster | `ibl.ddr`, `ui.ddr`, `capture.ddr`, `texture.ddr` | 453 |
| Orkestrering | `metal.ddr` | 881 |

`objc.ddr` var 280 rader när den räknades 2026-11-26 och är 737 nu
(`9fa699c`, Mickes omskrivning): selektorer och klasser förregistreras,
C-poster skickas per värde och bindningar batchas — det är runtingen som
växte, inte en ny uppgift som lagts i fel lager.

## 2. Struktur: vad som står, och vad som ska stå

Varje programs `src/main.ddr` väljer plattformens backend. `storm-gfx` beskriver fönsterytan, indata och ritkommandon. Simulering och fysik kan köras utan grafik. `storm-scene` äger noder, geometri och poser, medan `storm-render` översätter den färdiga scenen till bildpass genom `gfx.Device`.

Under kontraktet gäller det samma som förut: `storm-physics`, `storm-play`,
`storm-mcp` och `storm-image` känner varken backend eller fönster: en
`play.Session` stegas med `TICK_RATE` 60 Hz ur ett `play.Input`-värde och
testas utan display; `storm-mcp` tar renderaren som funktion
`fn(&play.Session, string) -> Result<(), string>`, och
`storm-image.preview<T>` är det enda som behöver veta att det finns något
att rendera med. `src/play_view.ddr` är bron: den avbildar en sessions poser
på scengrafer och skriver aldrig tillbaka till fysiken. Beroendena är de
manifests förklarar: `storm-physics -> core`, `storm-play -> physics, core`,
`storm-mcp -> play, image`, `storm-image -> stdlib`, `storm-input -> core,
gfx`, och de två backends `-> core, gfx`. Inget av dem importerar
`storm-vulkan` eller `storm-metal`; det gör bara `src/main.ddr` (två
rader).

Det här står. Kvar till målbilden:

```
storm-vk                Vulkan-registret som eget paket: prototyper, poster,
    ▲                   ENUMS — allt genererat ur vk.xml, inget Storm i sig.
storm-vulkan           Renderer uppdelad i ägda strukturer (steg 3 — klart,
                        §3b). ui/post ur backenden är avskrivet som mål (steg 5).
```

Regler:

- Appen (`src/`, `storm-studio`, `storm-runtime`) och pakagen talar bara med `storm-gfx`.
- Endast `src/main.ddr` importerar en backend. (I målbilden, med flera
  applicitioner, blir sammansättningens rot en egen liten modul per applikation.)
- `storm-ui`/`storm-text`/`storm-input` känner inte till `VkImage`,
  `VkPipeline`, `MTLDevice`, `CAMetalLayer` eller något annat som börjar
  med `Vk` eller `MTL`.
- Inga `u32`-fält i publika API:er där en enum finns.
- Ett gränssnitt som inte går att beskriva utan att nämna Vulkan eller
  Metal är fel designat.

Vad som skiljer backends åt, och var det får synas:

| Skillnad | Var den lever |
|---|---|
| Klippyta: Vulkan y nedåt, Metal y uppåt | `storm-metal/records.ddr: viewport` (negativ höjd) — ingen annanstans, ingen shader |
| Skuggkarta: avstånd med MAX-blending / djupbild | respektive backend + dess skuggshader |
| Konstanter: push constants / `constant`-block per draw | respektive backend |
| Cull och frontface: pipeline-state / encoder-state | `storm-metal/device.ddr: Pipeline { state, cull }` + `pass.bind` |
| Hur en yta skapas: SDL / AppKit + `CAMetalLayer` | `storm-vulkan/sdl.ddr`, `storm-metal/appkit.ddr` |
| Tangentkoder: SDL-scancodes / macOS key codes | en tabell per backend, parar kod med namngiven `gfx.Key` |
| Musknappar: SDL:s nummer (vänster 1, mitten 2, höger 3) / AppKits händelser | en tabell per backend (`sdl.ddr: sdl_button`, `appkit.ddr: button_of`), parar med namngiven `gfx.Button` — biten (1, 2, 4) ägs av kontraktet, inte av plattformen |

### 2.1. Spelprojekt och Studio

- **`storm-runtime`** äger fönsterloopen, scenbevakningen, textatlasen och provspelningens klocka. Spel implementerar `runtime.Project` för scengraf och uppdatering. `runtime.run` bygger fönster och förhandsbilder utan editor. `runtime.drive` kan även ta en arbetsyta genom `runtime.Workspace`.
- **`storm-editor`** visar och ändrar en `scene.Graph`. Hierarki, urval, transform, material och synlighet arbetar med entitetens generationshandtag. Studio komponerar materialstudien och deras provspelning genom arbetsytegränssnittet.
- **`storm-ui`** äger geometri, layout och händelser. `ui.view.View<Action>` beskriver vyn per bildruta. Stabil identitet kopplar ihop ombyggda kontroller med tangentfokus och pågående drag. Motorn returnerar en typad händelse som editorn tillämpar på sitt tillstånd. Layout och träffytor använder samma fönsterpunkter. [Rune och typade handlingar](https://github.com/anomalyco/rune/blob/938ba14f09bb3381946b3486ef8aa36363a3e8b2/examples/hello/src/main.rs) · [Blixts vygränssnitt](https://github.com/Mik-pe/blixt#write-a-native-view)
- **`storm-render`** kan användas direkt med en egen loop. Anropa `render.frame.Renderer::draw_scene` med en propagerad `scene.Graph`, kameramatriser och ljus. `.Ready` betyder att den som vill kan rita skärm-UI med `gfx.Device.ui_draw` och sedan avsluta bildrutan med `end`. `.Skipped` betyder att enheten rapporterade en tillfälligt otillgänglig yta. Vid fel avslutar värden den aktuella renderingen.
- **`storm-assets`** placerar glTF-modeller vid deras författade origo. Värden väljer placering och skala. Studio passar in dem på podiet. Texturer delas mellan material med samma bild, sampler och färgrymd. Uppladdningspaketet äger sina unika handtag och kan frigöras när scenen har slutat använda dem. Ett misslyckat anrop frigör de handtag det skapade.
- **`storm-play` och scenverktygen i `storm-mcp`** ger en liten referens för scenformat och regler. Ett spel kan äga andra regler och exponera egna verktyg via `mcp.protocol`.

Studio äger arbetsytans lokala session. MCP och CLI skickar validerade
kommandon till den öppna arbetsytan. Editorns kommandon muterar samma
`scene.Graph` som inspektören läser. En ändring valideras i sin helhet före
mutation. Runtime behandlar kommandon mellan bildrutorna och levererar en
begärd skärmbild först efter UI-passet. `storm-ui` tar emot text och
tangenthändelser genom ett gemensamt gränssnitt. AppKit och SDL översätter
plattformens indata till det formatet.

Studio och First light använder `View<Action>` med samma tangentnavigering.
`Project.draw_hud` är spelets enda HUD-ingång: värden äger `controls.Hud`
(vy-tillståndet som håller pekarfångst och fokus mellan ramar) och bygger en
`controls.Frame` per ram — storlek, pekare, tangentnavigering, textinmatning,
hjul, paus och om nivån får redigeras. Spelet ritar genom
`controls.draw_view` (spelisten: tillbaka, paus, steg, omstart, status och
tick) eller sin egen `View<Action>` och ger tillbaka en `controls.Action`.
Mätt 2026-11-29: fyra `Project`-implementationer i trädet (`src/app.ddr`,
`tests/executor.ddr`, `storm-runtime/tests/suite.ddr`, `tests/rhi.ddr`),
alla skriver `draw_hud`; den tidigare `Project.hud(&mut widgets.State, …)`
med elva argument och `controls.draw` (tretton) var en adapter från
`95cfac1` mellan den omedelbara widget-formen och vyn — den byggde en ny
`view.State` per anrop och översatte pekarfångsten fram och tillbaka, och
hade ingen implementatör och ingen anropare utöver sitt eget test. Båda är
borta; `Hud` har ett fält, `interaction: view.State`, och `draw_hud` är
obligatorisk i traiten som `graph` och `update` (en default som ingen
överskrider är död kod). Den omedelbara widget-formen — `ui.widgets.State`
med `button`/`slider`/`row`, `Theme`, `theme()` och `hit` — var samma erans
form: en andra implementation av knapp, slider och rad bredvid `view.ddr`,
som inte gör något vyn inte gör (vyn bygger på samma `interaction.Capture`
och `interaction.slide`/`fraction`, och mäter träffar med
`layout.Rect::contains` i stället för en egen `hit`). Den hade noll
produktionsanropare och fyra tester som bara bevisade kopian; borta, med
sina tester. Kvar i `widgets.ddr` är det kontraktet äger: `widgets.Pointer`
(`Frame`-kontraktets pekare) och `decimal2` (vyns sliderformat). Beviset
som bara kopian hade — en slider med tomt intervall håller knappen på
spårets start och avger inget — bor nu i `tests/view.ddr`. Tre captures
byte-identiska (spel, Fox, studio: 0 av 1 024 000), storm-ui 35 → 32 egna tester.

En vy kan infoga en klippt, skrollad eller modal undervy. Klippytorna
skärs samman när vyn byggs. Ritning och pekarträffar läser samma
skärning, och tangentfokus hoppar över kontroller utanför ytan. En
modal undervy begränsar fokus och pekarträffar till sitt eget innehåll.
Studio använder samma behållare i scenträdet och inspektören.

### 2.2. RHI och presentationsytor

- **`gfx.Device`** äger grafikresurser och bildrutans pass. `start_frame`
  får den logiska storleken, pixeltätheten och mängden meshdata. En yta som
  är tillfälligt otillgänglig ger `FrameStart.Unavailable` innan något
  pass skrivits. Ett resurs- eller enhetsfel går tillbaka som `Err`, även
  om värden samtidigt rapporterar en storleksändring.
- **`gfx.FrameSource`** äger tid, storlek, tangenttryckningar, text och
  pekare. Spel kan kombinera en fristående värd och en enhet genom
  `runtime.run_on`, och Studio har motsvarande `studio.run_on`.
  `gfx.Backend` är den sammansatta ingången för inbyggda fönster.
- **Kapabiliteterna** beskriver skuggor, bildbaserad miljöbelysning och
  efterbehandling. Renderaren planerar pass utifrån de funktioner enheten
  erbjuder. En liten backend kan implementera grundritningen och anslutas
  utan dessa tre funktioner.
- **Bildläsning** ger tätt packade RGBA8-pixlar med början i övre vänstra
  hörnet. Runtime äger filformatet. En fönsterlös yta kan även rendera
  utan bildläsning. De sammansatta backendarna exponerar den tidigare
  genvägen `save_capture` för direkta anrop.
- **Nativekopplingen** hör hemma i respektive backend. Vulkan kan sättas
  ihop med en annan ytleverantör genom `open_surface`. Metal kan sättas
  ihop med en värdägd `CAMetalLayer` genom `open_layer`. Värden behåller
  fönster och indata. Grafikpaketet släpper resurserna för ytan innan
  värdfönstret stängs.

`storm-gfx` beskriver Storms scen- och UI-pipeline med ett gemensamt
vertexformat, klippkoordinater och materialparametrar. En port behöver
implementera grafikkommandona och förse backenden med sin nativeyta.
Enhetsval, swapchain eller drawables och shaders stannar i backenden.
Kompositionsroten kopplar ihop enheterna med spelet eller Studio.

Runtime-sviten kör ett projekt med en minnesbackend och en fristående
värd. Metal-provet lånar en yta från ett värdprogram. Vulkan kan prövas
fönsterlöst med `dunder run tools/selftest-ui.ddr` i `packages/storm-vulkan`
och med en värdägd yta genom att lägga till `-- --surface` i en fungerande
grafiksession.

## 3. Enums i FFI-lagret

Dunder har enums med värden, `match`, `i32(x)` och validerande `X(number)`.
Men: **enums får inte vara fält i `@c_layout`** (E5003, verifierat).

Modellen är därför: enums utanför structarna, konverterade vid gränsen.

```dunder
// storm-vk/enums.ddr: genererad ur vk.xml av tools/vk.ddr — den enda
// platsen ett VkBlendFactor-heltal finns. Storm-vulkan har ingen enums.ddr.
pub enum BlendFactor {
    Zero = 0, One = 1, SrcColor = 2, OneMinusSrcColor = 3,
    DstColor = 4, OneMinusDstColor = 5, SrcAlpha = 6, OneMinusSrcAlpha = 7,
    DstAlpha = 8, OneMinusDstAlpha = 9,
}

pub fn blend_factor(f: BlendFactor) -> u32 { u32(i32(f)) }
```

```dunder
// storm-metal: samma tanke, andra tal. SourceAlpha är 4 här.
pub enum BlendFactor { Zero = 0, One = 1, SourceAlpha = 4, OneMinusSourceAlpha = 5 }

pub fn blend_factor(v: BlendFactor) -> u64 { u64(i32(v)) }
```

Endast konverterarna (`enums.blend_factor(.SrcAlpha)`) rör heltalen. Finns
det ingen konverterare kan fältet inte fyllas i — kompilatorn säger ifrån.
**Genomfört** i storm-vulkan (steg 2, sedan flyttat till `storm-vk` 2026-11-25:
varje värde slås upp i registret efter den konstant verktygets urvalstabell
namnger, och `--check enums` fallerar när filen skiljer sig från `vk.xml`) och
i storm-metal från början; där
skrivs vart och ett värde ut av en liten C-program som inkluderar SDK:s
rubriker, och `storm-metal/tests` låser dem mot den tabellen.

Två gränser till har samma regel, om än inte enums:

- **Records som skickas per värde.** `records.ddr` äger C-layouten av
  `CGSize`, `CGRect`, `MTLViewport`, `MTLRegion` m.fl., med storlekar låsta
  mot `sizeof` i samma C-program. På arm64 skickas flyttalsposter i
  register och större heltalsposter som en pekare till en kopia, så en
  metod som tar `MTLRegion` deklareras med `ptr` och får `addr(&mut region)`.
- **Selektorer.** Objective-C:s meddelanden stavas som literaler
  (`cstr("setRgbBlendOperation:")`). De kan inte vara enums (texten är
  namnet), så i stället för att stavas från minne kontrolleras varje
  selektor i storm-metal mot SDK:s rubriker: setter `setFooBar:` kräver en
  property `fooBar`, varje annat nyckelord en deklarerad metod — skiftläges-
  känsligt, vilket är hela poängen. Kontrollen hittade `setRGBBlendOperation:`s
  felaktiga versaler, en `depthAttachments` som är `depthAttachment`, och ett
  `waitUntilAllCommandsCompleted` som inte finns.

## 4. Vad som händer med dagens kod

- `api.ddr`, `layout.ddr`, `enums.ddr` → `storm-vk` (**genomfört** 2026-11-25;
  Storms egen del av dem blev `storm-vulkan/records.ddr`).
- `device.ddr`, `pipeline.ddr` → `Result` och ägda strukturer (ägda
  strukturer: **genomfört i båda backends** — `storm-metal` byggdes så från
  början med en skapare och en förstörare per ägd resurs, och Vulkan-sidans
  sju kluster står i §3b; `Renderer` har **46 fält på Metal** (mätt
  2026-11-29, 46 rader med `:` i strukturen) och **62 på Vulkan** (§1, §3b).
- **`SetupStep` stannar — "`Result` för setup-kedjan" är avskrivet som
  mål (2026-11-27).** Punkten sa först "vulkan.ddr:s 17 setup-steg → en
  `Setup`-kedja med `Result` (kvar)". Mätt mot koden är det målet fel
  riktat. Vulkan och Metal har samma yttre kontrakt (`open` →
  `Result<Window, string>` med *var* det föll i texten), men två inre
  former: Metal:s `prepare` är `Result<(), string>` med `?` (tjugo steg på
  lika många rader), Vulkan:s `initialize` är `SetupStep` — `step =
  x.setup(&mut r)` plus `if step != .Ready { return step }`, **19 gånger i
  tre filer** (`vulkan.ddr` 11, `device.ddr` 5, `pipeline.ddr` 3; mätt
  2026-11-28 — var 17 innan RHI-delningen och capture-steget), för `?`
  kräver `Result` (fynd 105). Det lockande är att ge Vulkan `Result` för
  `?`:s skull. Det vore att välja språkets form framför problemets:
  `SetupStep` bär två saker en sträng inte gör — *var* det föll, som en
  enum med en exhaustiv `name()` (E3006 när ett steg läggs till utan namn;
  18 namn, ett per variant, pinnade i `setup_steps`), och `r.lastResult`, VkResult-koden,
  som `describe` skriver bredvid namnet. Vad som är kvar av punkten är
  inte en omskrivning av Vulkan utan en språklig sak: `?` på en enum vars
  ena variant betyder "ingenting föll" (fynd 105). Tills dess är de två
  raderna per steg det ärliga uttrycket, och de står här så att nästa
  läsare inte "städar" dem till `Result` och tappar koden.
- `ui.ddr` + `post.ddr` ur backend-lagret: **avskrivet som mål.** De skapar
  och förstör Vulkan-resurser och är backend-tjänster (se lagertabellen i
  §1); storm-metal har samma två. Det som steg 5 ville — att appen inte ska
  veta vad en atlas är för implementering — gäller redan: `storm-ui` talar
  med `ui_atlas`/`ui_draw`/`post_process` på kontraktet.
- **`storm-input` slutar bero på backenden: klart.** Handtaget `Window`
  flyttades inte till `storm-core`; i stället är input ett *värde*:
  backenden rapporterar `gfx.Input` per frame, kameran tar det, och
  kameran är testbar utan fönster (två nya tester).

## 5. Migration, stegvis

Varje steg lämnar träd och tester grönt. Capture-filer före/efter måste
vara **pixelidentiska** (AE = 0) om inte steget medvetet ändrar bilden.

1. **Skapa `storm-vk` med enums + bindings.** *Status: klart 2026-11-25.
   `packages/storm-vk` har `api.ddr`, `layout.ddr` och `enums.ddr`, alla tre
   helgenererade ur `vk.xml` av `tools/vk.ddr` (`--check` jämför hela filen;
   det finns ingen markör och inget Storm i dem). Urvalet — vilka kommandon,
   poster och enums — är data i verktyget (`COMMANDS`, `STRUCTS`, `PAIRS`,
   `selected_enums()`). Storms val blev `storm-vulkan/records.ddr`.*
2. **Ersätt de 135 heltalen** med enums via `blend_factor()`-stilens
   konverterare, modul för modul. Pixelidentisk capture som bevis.
   *Status: klart 2026-11-23. 135 → **0** råa enum-heltal i structfält: de
   sista tre var vertexlayouten i `shadow.ddr` (`inputRate: 0`,
   `format: 106` ×2); next-steps 3a tog dem genom att låta
   `layout.vertex_input()` äga beskrivningen och `enums.apply_vertex_input`
   skriva enum-fälten, så det inte finns en andra plats att hålla lika.
   AE = 0 mot baslinjen, inklusive två spec-korrigeringar av layouter
   (fynd 44). `post → ui`-beroendet borta.*
3. **Dela upp `Renderer`** i ägda strukturer. Pixelidentisk.
   *Status: första halvan klar 2026-11-23 — renderpass-, pipeline- och
   skuggpassens handpackade ord är riktiga C-poster i delade wrappers
   (`vk.Dependencies`, `vk.ShaderStages`, `vk.References`, `vk.VertexInput`,
   `vk.UiVertices`, `vk.AttachmentDescription`), fynd 52 löst, fynd 53–55 dokumenterade.*
   *Andra halvan påbörjad 2026-11-24 (§3b): `depth.Depth` är det första
   klustret som flyttade in i en post hos sin ägare (`r.depth.image`
   i stället för tre lösa fält på `Renderer`), med storleken pinnad i ett
   test. 2026-11-25: `ui.Atlas`, `ibl.Environment` och `shadow.Shadow`
   följde, var och en med AE = 0 — `Renderer` hade då **72 fält** (121 före) —
    och 2026-11-26 `post.Stage` och `headless.Capture`: **60 fält**, sju
   poster och 53 platta (§3b). (Talängen är historik; dagens tal står i §3b
   och är mätt: 62.) Tabellens kluster är slut; RHI-delningen
   (`09f37a2`) lade `presentation` och gav **61 fält**, 54 platta.*
4. **`Result` istället för `stage`.** Felflöden testas i displayfria tester.
   *Status: klar 2026-11-23 — `VkResult` är en Dunder-enum med Khronos-värden
   (fynd 57: OUT_OF_DATE hade ett värde som inte finns), och steget är
   returvärdet `SetupStep` i stället för `r.stage = N`: `name()` är en
   exhaustiv match (E3006 när ett steg läggs till utan namn) och
   `describe` sätter ihop `"steg (VK_…)"`. Tester: `fail` ger steget tillbaka
   och sätter koden för varje steg; varje steg har ett namn.*
5. **Dra `ui.ddr`/`post.ddr` ur backenden.** *Avskrivet 2026-11-25: de är
   backend-tjänster (de äger Vulkan-resurser, och Metal har samma två);
   appen talar redan med dem genom kontraktet. Se §4.*
6. **Lås skrift-dependency.** *Status: klart — `storm-text` hämtar skrift
   från Git med full commitidentifierare (`rev = c973a09…`) och incheckad
   låsfil, som AGENTS.md kräver för externa paket; `path` används bara för
   Storms egna.*
7. **`storm-gfx` och Metal.** *Status: klart 2026-11-23 — kontraktet, en
    app generisk över backenden, och den andra implementationen, utan att
    ett paket ovanför backenden rördes utöver att byta namn från
    `vulkan.X` till `gfx.X`. Se §5c.*

## 5b. Editorn och scenen, som den står

Materialstudien och dess provsamlarobjekt hör till `storm-studio`. `storm-editor` hanterar dockning och objektredigering och kan öppna en hierarki från valfri värd. Det kompakta läget visar en sidopanel i taget. Reglagen och panelerna använder vektorgeometri med en mjuk alfakant. Textatlasen anpassas till skärmens pixeltäthet. [Visuell referens från ImageGen](design/storm-editor-mint-reference.png)

ECS-grafen äger geometri, material och transformer. Hierarkin och geometrin har var sin revision. Editorn härleder synliga trädrader ur hierarkin och dess öppna grenar. Renderaren hämtar en ägd kopia av meshströmmarna när geometrins revision ändras. Revisionen identifierar en bestämd version av geometrin inom processen. Det gör att renderaren kan växla mellan grafer och uppdatera poser genom samma anrop. Under en bildruta innehåller varje ritpost en transform, ett material och ett index i den kopian. Skuggpasset och huvudpasset läser samma vertexdata. Bara genomskinliga objekt sorteras.

Ett projekt kan märka upp förgrundsgeometri med `sightline_occluder` på en scennod. Barnen ärver markeringen. Med `gfx.MeshView` kan projektet ange en siktlinje från kameran till sitt motiv. Färgpasset tonar ut blockerande fragment med ett gemensamt skärmfast pixelmönster för alla lager. Skuggpasset använder hela geometrin.

`storm-render` översätter rendergrafens pass till `gfx.Device`. Båda backends inväntar GPU:ns senaste läsning innan CPU:n återanvänder den delade vertexbufferten. Fel från ett ritpass eller en bildexport avslutar körningen med felstatus.

UI-geometrin använder en växande vertexström. När bufferten behöver växa
mitt i en bildruta lever den tidigare bufferten tills GPU:n har läst
klart sina kommandon. En tom UI-ström lämnar färgpasset som det är.
Regressionstesterna kontrollerar pixlar från ritkommandon före och efter
tillväxt över 1 MiB på båda backends. Vulkan-provet körs med
`dunder run tools/selftest-ui.ddr` i `packages/storm-vulkan`.

`begin_scene(filtered)` väljer färgmål för himmel, ogenomskinlig geometri och transparens. När FXAA eller färgtoning och glöd är aktiva skriver scenen till `scene_color`, en åttabitars färgtextur i bildens upplösning. `post_process` läser scenfärgen och skriver till slutbilden i ett fullskärmspass. HUD och editor ritas sedan ovanpå slutbilden i skärmens pixeltäthet. När båda filtren är avstängda skriver scenen direkt till slutbilden. Fönstret, filcapture och MCP-förhandsvisningen kör samma rendergraf.

`storm-play` äger den neutrala exempelbanan och dess fasta speltick. `src/play_view.ddr` avbildar kropparnas positioner på scennoder. Fönstret interpolerar mellan två tick. Vid paus, ensteg och bildexport används den exakta positionen.

`scene.animation` samplar glesa nyckelspår för position, rotation och skala. Splinespåren behåller hastigheten genom mellanposer och runt loopsömmen. Ett klipp kan också stanna i ändposen, och `solve_two_bone` ger en tvåleds-lösning. Externa spel kan använda samma klippmotor för figurer och rekvisita: rävens steghistorik, tass-IK och uttryck bor sedan `849d2da` i Blomsterskogen, inte här. [Klippsampling och IK](../packages/storm-scene/src/animation.ddr)

`storm-mcp` håller en session per klientprocess och tar emot en renderingsfunktion från `src/main.ddr`. Agentens bildexport kör den vanliga rendergrafen mot en fristående textur. Simuleringen kan köras utan GPU. `--watch` låter ett öppet spel ta emot en sparad bana från en agent. Fönstret byter spelvärld när hela filen har validerats.

Förändringar i scenträdet bygger om traverseringsordningen. Mellan ändringar uppdateras världsmatriserna i den sparade ordningen med föräldern före barnet. Rendergrafens kompilerade passordning återanvänds tills behovet av skuggpass, transparenspass eller efterbehandling ändras.

Mätfallen finns i `tools/bench-frame.ddr`. Kör `dunder run tools/bench-frame.ddr` för 300 uppdateringar av 1 024 noder och lägg till `-- --editor` för 4 000 omritningar. Vid isolering av respektive ändring på Apple M5 sjönk medianen för processens CPU-tid från 3,184 till 0,166 sekunder för scenträdet och från 0,624 till 0,553 sekunder för editorn över sju varv. Tre par körningar av 600 visade bildrutor gav 5,95 sekunder före och 6,07 efter.

Texten rastreras med displayens täthet: atlasen vet sin egen
`raster_size` och `ui.Canvas` frågar den, så det inte finns någon täthet att
skicka med och ingen storlek att hålla i samklang. En Retina-display packar
glyferna på 44 px och texten är dubbelt så skarp, lika stor på skärmen.

## 5c. Metal-backenden, som den står

Metal nås genom Objective-C:s runtingen med `std.dl` och `objc_msgSend`
omkastad till metodens egen typ — det enda rätta sättet att anropa den (dess
variadiska deklaration är en lögn som Apples arm64-ABI inte hedrar: variadiska
ord går på stacken, meddelandets går i register). Inget SDL, ingen
bindningsgenerator, inget bibliotek att hitta. Fyra beslut är värda sina namn:

- **Klippytan speglas i viewporten, inte i shaders.** Storms klippyta har y
  nedåt, Metals uppåt. En viewport med origo längst ner och negativ höjd
  avbildar klipp-y = −1 på översta raden. Skillnaden bor i en funktion
  (`records.viewport`); alla pass använder den, och Metal-shaders är
  Vulkan-GLSL:n portad rad för rad. Självtestet bevisar det två gånger: en
  UI-fyrkant ligger där dess punkter säger, och med identisk
  view-projection (där strålen är klippositionen) är horisonten överst.
- **Skuggkartan är en djupbild.** Vulkan-backenden skriver avståndet till
  ljuset i en färgbild med MAX-blending, av historiska skäl. Metal skriver
  en riktig djupbilaga utan fragmentfunktion. En djupkarta är det omvända:
  minst vinner, så en yta är skuggad när dess *större* djup jämförs med det
  minsta, och biasen dras av i stället för att läggas på. Första capturen
  hade hela golvet i sin egen skugga tills det sågs i pixlarna: 55 % av
  bildrutan skiljde sig mot `--no-shadows`, mot 4 % efteråt.
- **En pipeline bär sin cull-mod.** Metal håller cullning och frontface som
  encoder-state, Vulkan i pipelinen. `device.Pipeline { state, cull }` och
  ett enda `pass.bind` som sätter båda gör att de inte kan skilja sig: en
  pipeline som läser mesh-layouten gallrar baksidor, en som ritar en
  fullskärmstriangel eller UI-fyrkanter gallrar ingenting.
- **Shaders som källkod.** Metal-paketet bäddar in `shaders/storm.metal`.
  `newLibraryWithSource:` kompilerar källan när fönstret öppnas. Första
  kompileringen tog 42 ms och följande 0–1 ms med systemets cache.

Ägarskap följer Objective-C:s namn: `alloc`, `init`, `new`, `copy` ger ett
ägt objekt som släpps exakt en gång, i `close`, i omvänd skapandeordning;
allt annat är autoreleasat och lever till ramens pool töms. En command buffer
håller sina resurser vid liv tills den är klar, så inget frigörs under GPU:n.

Dunders aliasregel formade koden: `f(&mut r, r.field)` vägras ("mutable
arguments must not alias another borrow in the same call"), så de funktioner
som *kontrollerar* tar ett delat lån (`require_main(&r)`) och varje draw
binder sitt eget med delade lån, i stället för en hjälpfunktion som tar hela
renderaren mutabelt vid sidan av en pekare in i den.

## 3b. Renderer-uppdelningen, kluster för kluster

Designens princip 4 ("den som skapar en resurs äger den") är redan *sann*
i storm-vulkan — varje modul har sin `setup`/`create` och sin `destroy`,
och tabellen nedan mäter vilka fält de rör. Det som saknas är bara formen: de
fälten som ligger platt på `Renderer` ska ligga i en post hos den modul som
äger dem. Det är inte "1–2 dagars arbete" (§6 sa så); det är en mekanisk
flytt per kluster, och mönstret finns nu fem gånger i trädet:
`depth.Depth`, `ui.Atlas`, `ibl.Environment`, `shadow.Shadow` och
`material: texture.Material` på Vulkan-sidan, `environment: ibl.Environment`
och `atlas: ui.Atlas` på Metal-sidan — samma namn i båda backends.

Mätt 2026-11-25 med ett skript som räknar `r.<fält>` per modul. Kolumnen
"utanför" är de *namn* andra moduler läser — det är gränsen, inte antalet
moduler:

| Kluster | Fält | Ägare | Namn utanför | Post |
|---|---|---|---|---|
| depth | 3 | `depth.ddr` | `view` (`device.color_framebuffer`) | `depth.Depth` (24 byte) — **gjord** |
| ui | 10 | `ui.ddr` | inga | `ui.Atlas` (136 byte) — **gjord** |
| ibl | 25 | `ibl.ddr` | inga | `ibl.Environment` (960 byte) — **gjord** |
| shadow | 17 | `shadow.ddr` | `shadowSet` (ibl ×3, vulkan ×1), `shadowSetLayout` (pipeline ×2) | `shadow.Shadow` (120 byte) — **gjord**; de två namnen stannar på `Renderer` |
| post | 12 | `post.ddr` | `sceneFramebuffer` (vulkan ×1), `scenePass`/`compositePass` (pipeline, device, vulkan) | `post.Stage` (96 byte) — **gjord**; de tre namnen stannar |
| capture | 5 | `headless.ddr` | `captureFramebuffer` (vulkan ×2) | `headless.Capture` (56 byte) — **gjord**; `captureFramebuffer` stannar |

`Renderer` har **62 fält** (mätt 2026-11-28; 61 efter de sex flyttarna och
RHI-delningen, 121 före): åtta Storm-poster (`material`, `depth`, `atlas`,
`environment`, `shadow`, `post`, `capture`, `sky`) och sex registriposter
(`api`, `properties`, `memoryProperties`, `window`, `presentation`,
`pendingPass`), 48 platta. De var 54 när de mättes 2026-11-26 (`presentation`
och `pendingPass` var platta då, `meshSetLayouts` fanns); de är fyra sorter,
omräknade 2026-11-28 mot fältlistan — 22 + 10 + 6 + 10, inget namn i två med samma skript som
tabellen (`r.<namn>` per modul utanför `state.ddr`); 25 + 10 + 6 + 12,
plus `presentation`, som är kärnans (ytan, `surface.ddr` läser den):

- **22 kärna** (`loader` … `renderPass`: instans, yta, enhet, kö, pooler,
  synkronisering, swapchain och dess bilder; `api`, `properties`,
  `memoryProperties` och `presentation` är registriposter och räknas inte
  här): läses av tio moduler —
  `device` (23 av namnen), `vulkan` (15), `post` (7), `headless` (6), `ui`
  (6), `pipeline` (5), `texture` (4), `ibl` (3), `shadow` (3), `depth` (1).
- **10 pipeline-handtag** (`pipelineLayout`, `pipeline`, `skyPipeline`,
  `transparentPipeline`, deras layouter, shadermoduler och `framebuffers`):
  `pipeline.ddr` skapar dem och binder dem i varje draw (`vulkan.ddr`).
  De är *inte* ett ägarkluster — de är orchestringens handtag, samma sort
  som `shadowSet` — så *fälten* stannar på `Renderer`. **Ägarskapet följer
  skaparen, inte fältet:** `pipeline.destroy` är den enda som förstör de
  tolv (tre pipelines, två layouter, fyra shadermoduler, tre renderpass),
  i omvänd `setup`-ordning, och `teardown` anropar den på sin plats (mellan
  `post` och `texture`). Tills 2026-11-28 stod de tolv `Destroy*`-raderna i
  `device.destroy` — splittrad av Renderer-uppdelningen och förklarad som
  "orchestringens handtag", vilket är sant om var namnen bor och inte om
  vem som släpper dem. `pipeline_handles_are_destroyed_by_their_creator`
  läser källorna och håller regeln: en `Destroy` på ett av handtagen i
  annan modul är röd med modulens namn.
- **6 gränsnamn** som klusterflyttarna medvetet lämnade: `sceneFramebuffer`,
  `scenePass`, `compositePass` (post), `captureFramebuffer` (capture),
  `shadowSet`, `shadowSetLayout` (shadow).
- **10 orchestringens egna**: `vertex` och
  frame-state (`current` räknas till kärnan, `window` och `pendingPass` är
  poster; `frameIndex`, `imageIndex`,
  `pass`, `pendingPass`, `pendingClear`, `lastResult`, `captureOn`,
  `resizePending`, `trace`, `vertexCursor` hör hit). Nästan alla läses bara
  av `vulkan.ddr`; undantaget är `vertex` (device, shadow; `vulkan.ddr` läser
  dess kapacitet, laddar upp och binder den) och `pendingPass` (post), läst
  genom sin post; `window` pollas och stängs av `vulkan.ddr` (`sdl.poll`,
  `sdl.close` står bara där, mätt 2026-11-29). `captureOn` är samma form som
  `pass`: ett ord som bara `state.capture`/`state.set_capture` rör. `meshSetLayouts`
  var det elfte:
  skriven och läst på två rader i `pipeline.setup`, aldrig mer — en temporär som
  bodde på `Renderer` för att `addr(&…)` ville ha en lagrad plats. Sedan
  2026-11-28 en lokal som `push_range` bredvid.

Regler som gör att flytten inte blir något att "komma ihåg":

- **Posten deklareras av ägaren, inte i `state.ddr`.** `depth.ddr` äger
  `Depth`, `texture.ddr` äger `Material`; `state.ddr` importerar dem och
  håller `depth: depth.Depth`. Den cirkulära importen (`state ↔ depth`,
  `state ↔ texture`) kompilerar (0.12.0, 105 moduler grönt) — ägaren
  behöver `state.Renderer` för `create(&mut r)`, och `state` behöver posten.
- **Storleken pinnas där den står en gång:** `owned_records_keep_their_size`
  i `tests/suite.ddr` (`Depth` 24, `Atlas` 136, `Shadow` 120, `Environment`
  960, `Material` 152, `Stage` 96, `Capture` 56 — alla mätta, ingen räknad:
  en storlek gissad i huvudet var fel två gånger av tre, och testet var rött
  tills den var mätt; `Renderer` var 6 240 på `e264590` och 5 984 omedelbart
  före `66d248d`, som bytte den gissade `rest: [u64; 128]` i `Properties` mot
  registrets 824 byte). **`Renderer` själv pinnas inte** (taget bort
  2026-11-29, efter 11 committer som bara uppdaterade talet): registret
  allokerar den med `size_of(state.Renderer)` — samma uttryck som pinnen — så
  assertionen jämför kompilatorn med sig själv och kan bara rapportera att ett
  fält flyttade, aldrig att ett är fel. Mätt: ett nytt `u32`-fält landar i
  postens slutfyllning och pinnen ser det inte ens. De sju klusterposterna är
  C-ABI:n mot gcc och är det som ändras när ett kluster flyttar.
  Posten nås bara som `&mut Renderer` genom `ref_at`, så typen håller varje
  skrivning inom den och ingen marginal behövs.
- **Läsningarna utanför är gränsen, inte skälet.** Ett kluster med noll
  namn utanför (ui, ibl) flyttas rakt av med en sök-och-ersätt i en fil; ett
  vars handtag binds av andra moduler (shadow: `shadowSet`,
  `shadowSetLayout`; post: `scenePass`, `compositePass`, `sceneFramebuffer`)
  behåller just de namnen på `Renderer` — det är vad de andra modulerna
  *behöver*, och resten av posten läses bara av ägaren. Dunder har inga
  privata fält i en `pub struct`; överenskommelsen hålls av mätningen
  (`r.<namn>` utanför ägaren = 0), inte av kompilatorn.
- **Varje kluster är en commit med AE = 0** mot capturen före. Ingen
  klusterflytt ändrar bilden; den ändrar bara var namnen bor.
- **`teardown` är skapandet baklänges, och varje modul förstör sitt
  eget.** Skapandeordningen är device → depth → shadow → texture →
  pipeline → post → ui (och ibl i `build_environment` efteråt); `teardown`
  kör headless, sedan ui → post → pipeline → ibl → texture → shadow →
  depth → device. Tills 2026-11-28 stod tolv `Destroy*` för pipeline.ddr:s
  pipelines, layouter, shaders och renderpass i `device.destroy`, och
  `shadow.destroy` (som frigör `shadowSetLayout`) kördes *före* de
  pipeline-layouter som bygger på den. Ingen av dem var ett spec-brott —
  specen säger om `VkPipelineLayoutCreateInfo::pSetLayouts` att
  implementationen inte får komma åt set-layouterna efter skapandet
  ("must not access these objects outside of the duration of the command
  this structure is passed to"), så layouten lever sitt eget liv efteråt
  och `vkDestroyDescriptorSetLayout` har ingen regel om pipeline-layouts
  (mätt i registrets spec-text 2026-11-28) — men princip 4 är omvänd
  ordning och en förstörare per skapare, och det var två regler att komma
  ihåg. `pipeline_handles_are_destroyed_by_their_creator` håller den andra;
  den första står här med sin mätning.

Ordningen efter depth var **ui** (10 fält), **ibl** (25), **shadow** (17,
de två set-namnen stannade) — alla 2026-11-25 — och sedan **post** (12
fält, mätt; `scenePass`, `compositePass` och `sceneFramebuffer` stannar) och
**capture** (5; `captureFramebuffer` stannar, `captureOn` är frame-state och
stannar bland de platta fälten) — 2026-11-26. Sex kluster, sex commit:ar,
AE = 0 på var och en. Tabellens kluster är slut; det som återstår av
`Renderer` är kärnan och orchestringens handtag, som hör där.

**Ett tillstånd som lever i ett fält var nästa `r.stage`.** `Renderer.pass`
var `u32` med sex `PASS_*`-konstanter (`IDLE`, `WAITING`, `SHADOW`, `DIRECT`,
`FILTERED`, `COMPOSITE`), läst av sjutton jämförelser och elva tilldelningar
i fyra moduler (28 referenser, räknade med `grep -o`), och gav fyra
felmeddelanden deras text. Det var formen princip 5 förbjuder och steg 4
ersatte med `SetupStep`. Storm-metal hade redan `pub enum Pass { None, Shadow,
Main, FilteredScene, Composite }` och jämför med `.Shadow`. Sedan
2026-11-26 gör Vulkan-sidan detsamma: en enum får inte vara ett
`@c_layout`-fält (E5003, på nytt mätt på 0.12.0), så fältet är `u32` men
rörs **bara** genom två funktioner i `state.ddr` — `state.pass(&r)` läser
det genom den validerande omvandlingen (`Pass(i32(r.pass))` avbryter med
status 108 på ett tal ingen skrivit, medan en if-kedja bara aldrig matchar)
och `state.set_pass(&mut r, .X)` skriver det. De sex konstanterna är borta;
`r.pass` och `PASS_` finns på noll rader utanför `state.ddr` (mätt), och
`the_pass_state_is_an_enum_behind_its_word` pinner att en nollställd
renderare är `.Idle` (registret calloc:ar hela posten, så 0 måste vara
`Idle`) och att varje variant överlever tur och retur. En enum-variant som
inte finns blir omöjlig att skriva; det är hela skillnaden. En commit,
AE = 0 på fem captures (game, studio, Fox, direkt utan efterbehandling,
utan skuggor).

## 6. Öppna frågor

- **Genererade bindings — ja, för prototyperna.** Att hålla entry points för
  hand är det som orsakade blend-buggen, och det var sant för `api.ddr` också:
  av 80 prototyper var 79 rätt stavade och en ljög
  (`vkGetPhysicalDeviceQueueFamilyProperties` deklarerad `-> i32`, registriet
  säger `void`; fynd 73 visar varför det inte syntes). Nu läser `tools/vk.ddr`
  Khronos `vk.xml` och skriver hela filen — `Api`-posten och `load()` — med
  `--check` som `dunder fmt --check`: utgång 1 om filen inte är vad registriet
  ger. Kommandolistan är Storms (vilka kommandon som laddas), typerna är
  registriets. De tio WSI-kommandona hamnar i `load()`:s `windowed`-gren
  därför att `VK_KHR_swapchain` beror på `VK_KHR_surface` i registriet, inte
  på en handskriven lista. `layout.ddr` är den andra utdatafilen: 77 poster
  ur registriet (81 deklarationer med de fyra paren), varje med
  `impl X { pub unsafe fn new() -> X }` som
  nollställer och skriver `sType` (strukturtypen är en `values=` på
  registriets `sType`-medlem, och en `<enum extends="VkStructureType"
  offset="N"/>` i en extension räknas fram: 1 000 000 000 + (nummer − 1) ×
  1 000 + N). Före det stod 135 strukturtal för hand vid anropsplatserna —
  migreringen verifierade varje tal mot registret innan det togs bort, och
  alla stämde. En union blir sitt största medlemsslag (`VkClearValue` →
  `color: ClearColorValue`, 16 byte). De fyra posterna som är två registriposter
  i rad (`Dependencies`, `Attachments`, `References`, `ShaderStages`) genereras
  från verktygets `PAIRS`-tabell — en post av poster för kontiguitet (fynd 54)
  är ett mönster registret kan ge, inte något att skriva för hand. Ingen av de
  tre filerna har en markör: genererat = genererat, Storms eget står i
  `storm-vulkan/records.ddr`. `enums.ddr` görs på samma sätt:
  registret äger talen, Storm äger urvalet (en tabell i verktyget: Dunder-namn,
  registrets block, varje variant med registrets konstant och Storms kommentar),
  kombinerade flaggor är summan av namngivna bitar, och ett namn registret inte
  känner är exit 2 med namnet. Detsamma gäller bredderna, i posterna och i
  prototyperna: en typ verktyget inte översätter är exit 2 med namnet
  (`VkPost.fält`, `vkCmdDraw.vertexCount`, `vkCreateImage returns …`), inte
  ett tyst `u32`/`i32` — det var tre tabeller med varsin tysta fallback
  (`member_type`, `dunder_type`, `return_type`) och `c_size` med en fjärde
  som räknade byte-storleken. Nu läser alla ur `scalar` (C-bredd → Dunder-typ
  och byte-storlek i samma rad), och registret säger självt vilka namn som
  är enums (`category="enum"`), vilka som är flaggmängder (`category="bitmask"`,
  en typedef av `VkFlags`) och vilka enums som är signerade (ett block med
  ett negativt värde, `dir="-"`: `VkResult` är det Storm binder) — så inget
  av det läses ur tystnad. Att signeraden är ett faktum och inte en detalj
  mättes på vägen: "varje enum är `u32`" skrev om 40 prototyper till
  `-> u32` i en körning, `VkResult` är negativ, och Storm läser den som `i32`.
  Bakom allt ligger en mätt bugg i generatorn: `pipelineCacheUUID` är
  `uint8_t[16]` och översattes till `u32[16]`, 64 byte i stället för 16 —
  byte-storleken räknades rätt av den andra tabellen, så ingen `--check`
  skulle ha sett det, och `limits` hamnade 48 byte fel. Upptäckt när
  `VkPhysicalDeviceProperties` blev en av de 77 posterna (den första med en
  `uint8_t`-medlem), mätt mot gcc innan något var committat; layouten som
  gcc ger är den som pinnas i storm-vk:s svit.
  För Metal behövs det inte på samma sätt: det
  som hålls för hand är 199 unika `cstr`-literaler — 111 med kolon (selektorer)
  och 88 utan (klassnamn, C-symboler, frameworksökvägar, encodings) — och 51
  `extern fn`-fält, och det
  som håller dem ärliga är kontrollen mot SDK:s rubriker (§3) — vilken i sin
  tur vore naturlig som ett Dunder-verktyg i `tools/`, när den ska köras av
  fler än den som skrev den.
- **Safe-lager?** Räcker enums + `Result`, eller ska det finnas builders?
  Förslag: enums + `Result` först (klart på kontraktets nivå), builders när
  vi ser vad som är besvärligt att använda.
- **Tidsram.** Vulkan-paketdelningen (`storm-vk`) och Renderer-uppdelningen
  är klara (§5 steg 1 och 3); det som återstår av §5 är inget.
- **Subagent-orthogonalitet.** Arbetspaketen ska kunna köras parallellt i
  varsin worktree utan att krocka. Textur 3a rör vertexformatet, som nu
  ägs av `storm-gfx` men konsumeras av två backends och två shaderuppsätt-
  ningar: det steget bör köras seriellt och först på den ena backenden,
  sedan den andra.
