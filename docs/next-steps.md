# Nästa steg

Milstolpe 2 är klar: scenträd, rendergraph, himmel och PBR-material, med
interaktion (WASD + mus) i ett riktigt fönster. Djupbufferten är också klar
(avsnitt 0c), miljöbelysningen med (avsnitt 0d), editorn, grafen som faktiskt
styr, glTF-laddning och ECS-frågor (avsnitt 0e), och **gränssnittet och den
andra backenden** (avsnitt 0f): samma editor och spelloop på Vulkan (Linux)
och Metal (macOS), genom `storm-gfx`.

Storm Studio och fysikbanan First light kan köras direkt ur motorrepot. Spelprojekt använder `storm-runtime` och väljer själva regler, kamera, HUD och tillgångar. [Blomsterskogen och spelets provspelade rutter](https://github.com/Mik-pe/blomsterskogen/blob/main/docs/spel.md)

**3b och 3c är landade (2026-11-24, 2026-11-25):** en mesh samplar en materialtextur (`gfx.Texture`, mipkedja via `vkCmdBlitImage`, vit 1×1-fallback, set 1 på mesh-pipelinen), och en glTF-modells `baseColorTexture` följer med in i bilden: `storm-image` avkodar PNG i ren Dunder, `storm-gltf` läser bilder och samplers, varje textur har sin egen `gfx.Sampler`, och FoxFixed.glb renderas med pälsen (bevis i avsnitt 3c). **JPEG är landat (2026-11-26, baseline + progressivt, se "Kvar i 3c").** Kvar i 3c: Metal:s mipkedja, `wrapT`, anisotropi. **3e (b) och (c) är landade
(2026-11-27):** en skinnad tangent följer leden och båda shaderna läser
`normalTexture` med sin `scale` (bevis i avsnitt 3e: Box/Fox/spelscenen 0
pixlar mot `26a7af1`, Lantern och Avokado med bucklorna). **3e är landat (2026-11-28):**
en fil utan `TANGENT` får MikkTSpace i `storm-gfx` (`tangents.ddr`), och `interleave` har en
väg för båda källorna (bevis i avsnitt 3e). **3d, steg 1 är landat (2026-11-25):** materialets fem texturer (`gfx.Textures`: base, metallic_roughness, normal, occlusion, emissive) går genom kedjan — kontrakt → scen → båda backendar → shader → glTF-läsare (`TextureInfo`: bild, sampler) → app — och MR-kartan läses: `metallic = factor × B`, `roughness = factor × G` (glTF 2.0 §3.9.2), varje uppladdning bär sin encoding (bara basen är sRGB). Set 1 skrivs **per draw** ur en pool utan tak (avsnitt 3d beslut 2, rättat). Bevis: Avokado renderas som ogenomskinlig frukt (före: grönt glas — filen saknar `metallicFactor`, specens default 1.0 vann över kartans 0), AE 0 på spelscenen, 18,4 s bygge. **3d, steg 2 är landat (2026-11-26, `5361964`):** emissive — `emissiveFactor` och `KHR_materials_emissive_strength` som `[f32; 4]` (`.w` = styrkan), den emissiva kartan läst (sRGB), och lyktan i Khronos Lantern tänd. Det som gjorde platsen: solen, himlen och fyllnadsljuset (16 ord) flyttades ur push-constants, som bara bar per-draw-värden, in i set 0:s `Light`-uniform (beslut 3, omskrivet). **3d, steg 3 är landat (2026-11-27, `4ec8d3a`):** occlusion — `occlusionTexture` (linjärt, R-kanalen) läses och `occlusionTexture.strength` (default 1,0) förs genom kedjan som en egen push-rad `vec4 occlusion` (ord 48–51, pushen 192 → 208 byte; en ensam float kan inte ligga i std430); formeln är specens `1 + strength × (occ − 1)` på det indirekta ljuset. Bevis: DamagedHelmet 8 765 px (8 516 mörkare, 217 ljusare — en tonemappning som svarar på mindre indirekt ljus), allt i hjälmen; sex scener utan karta bit-identiska. Kvar i 3d: normal (3e). Se avsnitt 3d.
**storm-vk är landat (2026-11-25, design.md steg 1):** registret är ett eget
paket, `packages/storm-vk`, och `tools/vk.ddr` skriver dess tre filer helt
ur `vk.xml` — `api.ddr` (82 prototyper + `load()`; `vkResetDescriptorPool`
kom med 3d steg 1, för set-pooler som frigörs per frame), `layout.ddr` (81
`@c_layout`-poster — 77 registriposter och de fyra par-posterna — med en `impl X { pub unsafe fn new() -> X }`-fabrik per post
som nollställer och skriver `sType`; de fyra par-posterna `Dependencies`,
`Attachments`, `References`, `ShaderStages` kommer från verktygets `PAIRS`-tabell)
och `enums.ddr` (36 enums, urvalet som data i verktyget, talen ur registret).
Ingen fil har en markör och ingen importerar `gfx` eller `core`;
`--check` jämför hela filen (utgång 1 om den skiljer sig från registret;
`--check api`/`--check layout`/`--check enums` för en fil). Anropet är
`dunder run tools/vk.ddr -- /tmp/vk.xml --check` — `--` krävs, annars äter
`dunder run` flaggan själv (`unknown option: --check`). Storms val ovanpå
registret — vertexformaterna, `Blend` och `apply_*`, `DisplayEncoding`/
`FrameViewport`, `binding_word`/`stages_word`, `is_success`/`is_out_of_date`/
`is_suboptimal`, vilka display-format capture läser — bor i
`storm-vulkan/records.ddr` (256 rader, handskrivna). **Vägen in från
drivrutinens `i32` är sedan 2026-11-29 `enums.result_of(code) ->
Option<VkResult>`** (genererad ur samma varianttabell som enumen, fynd 123:s
rekommendation): varje valt tal är sin variant, allt annat — ett tal registret
namnger men Storm inte valt, eller inget VkResult — är `.None`, och
`result_name` stavar det ändå (två frågor, två ägare). De tre swapchain-
frågorna tar `Option<VkResult>` och `.None` är aldrig en success;
`vulkan.ddr` har ingen `== i32(enums.VkResult.X)` kvar (0, var 1). Kvar av
fynd 123: de 150 `code != 0`/`code == 0` i `storm-vulkan` — `fail()`/`describe()` ska ta
`Option<VkResult>` i stället för rå `i32`, ett kluster i taget med AE = 0. Registrets tester (Khronos-tabellerna, C-ABI-storlekar,
paren, `load()` mot riktiga libvulkan) följde med till `storm-vk/tests`.
`state.ddr`:s `MemoryProperties` (förut läst ur ett rått `raw[]`-fältord i
`device.ddr`, med heap *i* på ord `66 + i` där registriet har `66 + 4i`) och
`Properties`/`Limits` (förut en handskriven post vars sista 1 024 byte var en
gissad `rest: [u64; 128]`) är sedan 2026-11-26 registriets poster
(`VkPhysicalDeviceMemoryProperties`, 520 byte, och `VkPhysicalDeviceProperties`,
824 byte, var och en med sina offsets pinnade mot gcc), och generatorn vägrar
en bredd den inte översätter i stället för att skriva `u32`. Det enda i
`storm-vulkan` som fortfarande är Storms egen C-post är `DisplayEncoding`/
`FrameViewport` i `records.ddr` (de har fält registret inte känner), och det
är ett val, inte ett kvarstående: de hör till Storm, inte till registret.
`VkPhysicalDeviceType` är sedan 2026-11-27 i `enums.ddr` med alla fem
varianterna (registriet äger talen; `--check enums` fallerar om de skiljer sig),
och enhetsvalet läser `properties.deviceType` genom `records.device_rank` —
discrete 3, integrated 2, resten 1 — så varken `1` eller `2` står i `device.ddr`.
En typ registret inte numrerar rankas med resten i stället för att döda
processen (fynd 106: `Enum(n)` förbi sista varianten är en tyst 108, och det
här talet kommer från drivrutinen, inte från Storm). Sedan **Renderer-uppdelningen**,
kluster för kluster (design.md §3b): `depth.Depth`, `ui.Atlas`,
`ibl.Environment` och `shadow.Shadow` är gjorda (2026-11-25, `Renderer`
121 → 72 fält), och 2026-11-26 följde `post.Stage` (12 fält mätta; `scenePass`,
`compositePass`, `sceneFramebuffer` lämnas) och `headless.Capture` (5;
`captureFramebuffer` lämnas) — `Renderer` 61 fält, sju poster och 54 platta.
Tabellens kluster är slut; pipelines (10 handtag som `vulkan.ddr` binder i
varje draw) är orchestringens, inte ett kluster, och stannar (design.md §3b).
Instancing (5), fler ljus (7) och input (8) kommer efter det.

Fönsterloopen finns i `storm-runtime`. `storm-editor` äger redigeringen och `storm-studio` bygger materialstudien. Projektgränssnittet för externa spel beskrivs i [designen](design.md#21-spelprojekt-och-studio).

Studio har ett sökbart scenträd, kantutjämnade kontroller och en lokal MCP-
och CLI-session för redigering i samma graf. Spara och läsa tillbaka en
författad Studio-scen och ångra redigeringskommandon återstår.

**Delete på en grupp teleporterar barnen (QA 2026-11-29, mätt i headless-
sessionen: `--studio --glb Fox.glb --editor-session S --editor-headless`,
sedan `editor_delete` på `Fox moved` vid (0,3, 1,0, 0) med skala 0,0564).**
`Graph::destroy` lossar barnen genom `parents.remove(child)` och lämnar
deras `LocalTransform` orörd — men den lokala var *relativ föräldern*, så
världen ändras: `fox1` (lokal identitet) stod vid (0,3, 1,0, 0) × 0,0564
och står efteråt vid origo i filens storlek (155 enheter; syns inte i vyn,
kameran är inuti den). Kontraktet "barn blir rötter" är rätt för en graf;
valet *vilken transform* ett barn har som root är det som är fel. Unity,
Godot (`reparent` med `keep_global`) och Blender bevarar alla världtransformen
vid en unparent, för det är det användaren ser: "ta bort gruppen, inte
barnen". De sju editor-verktygen är i övrigt QA:ade mot den levande
sessionen (`tools/list`, inspect, search, select, edit med namn, position
och material, create, delete, screenshot): alla gröna, valideringen vägrar
med namn (`arguments.shape must be one of […]`, `Object no longer exists`).
**Landat 2026-11-29 (uppgift 3): `core.decompose(&Mat4) -> Trs` och `destroy` bakar barnens värld.**
`Trs { position, rotation: Vec3 (pitch, yaw, roll), scale }`: position ur
kolonn 3, skala ur de tre kolonnernas längder, rotationen ur den
renormaliserade matrisen genom `quat.from_matrix` (Shepperd, fyra grenar —
den största komponenten ur spåret eller en diagonal, aldrig ur en skillnad
av stora termer) och `quat.to_euler`. En nollmatris har ingen ram att
renormalisera (Shepperd läser nollorna som 180° roll) och ger identitetsrotation.
`destroy` räknar förälderns värld ur *locals*-kedjan (`chain_matrix`, samma
produkt som `propagate` cachar) — inte ur `worlds`, som kan vara äldre än
senaste `set_*` eller aldrig beräknats — och skriver `P·L` dekomponerat i
varje lossat barn innan föräldern faller; `visible` och `sightline_occluder`
följer med. Bevis: `destroying_a_parent_keeps_its_children_where_they_stood`
(flyttad ×2-skalad root, barn på (1, 1, 0) → (7, 2, 0), skala 2, *före* varje
`propagate`), `detaching_from_a_rotated_grandparent_bakes_the_whole_chain`
(90° yaw på toppen, tre nivåer: lövets 16 element oförändrade efter
`destroy`, en utomstående orörd, den bakade lokalen bär toppens yaw) och i
`storm-core` `decompose_reads_back_translation_rotation_and_scale` (T·R·S
med tre olika skalor, ombyggt element för element; identitet; nollmatris)
samt `matrix_round_trips_through_quaternion_on_every_shepperd_branch`
(180° pitch/yaw/roll når x-, y- och z-grenen, små vinklar spåret; mot
`matrix_for`:s egen matrislayout, `|dot| = 1` och samma Euler). Alla fyra
röda bevisade: utan bakningen (7,0) ≠ (1,0) och lövet flyttat; Shepperd med
tecknen omvända (min första avskrift från minnet) faller på båda core-testerna.
Captures (spel, `--studio`, Fox) 0 pixlar mot en worktree av `3cca16c` —
`destroy` nås inte av en capture. Bygge 8 983 → 9 053 ms (+8 funktioner, 1 718).
Gränsen är mätt och pinnad (`detaching_under_non_uniform_scale_is_exact_on_the_axes_and_best_trs_between`):
axelaligned rotation under icke-uniform förälderskala (0°, 90°) är exakt;
mellan axlarna (45° roll under skala (2, 1, 1)) är `S·R` en skevhet som ingen
TRS bär — bakningen är närmaste TRS (roll 43,7°, skala 1,581 = RMS av 1 och 2),
positionen exakt, kolonnerna fel med 0,272/0,386/0,321/0,435 per element.
Det är en strukturell gräns i `LocalTransform` (Euler + skala, ingen skevhet),
inte i `decompose`; en motor som vill bära den behöver ett shear-led i den
lokala transformen (`local.shear: Vec3` eller en 3×3-matris per nod) — ett
designval, inte en fix. `editor_delete` på en grupp är QA:ad i den levande
sessionen (2026-11-29, headless `--editor-session` med `Fox.glb`): `Fox`
(roterad 0,0012 rad av turntable) lossades och `fox1` blev rot på
`Ry(0,0012)·(0, 0,487, 0,606)` med skalan 0,0564 bevarad; `Turntable`
(yaw 0,0024) bakades in i alla fem barn — mässingstorusen (0,42, 2,1, −0,54) →
(0,4187, 2,1, −0,541), rotation −0,36 = egen + 0,0024 — och captures före/efter
visar scenen hel (18 objekt, alla rötter). Ett föråldrat id vägras med namn.

**Landat 2026-11-29 (uppgift 6, QA i appen): en spelare som går av världen
startar om playtesten i stället för att falla för evigt.** Mätt över MCP
(`storm_step` i −z): före ändringen y = −2270 efter 22 s, hastighet −211 m/s,
`won` false, och kameran (`play_view.follow` i y) följde med i tomrummet —
fyra captures vid tick 120 och 720 identiska, HUD "Reach the goal" för evigt,
tills R trycktes. Nu härleder `play.floor(&scene)` världens golv ur scenens
egna statiska kroppar (lägsta undersida − `FALL_MARGIN` = 3 m; inget statiskt
eller ingen tyngdkraft nedåt → `.None`, ingen kant), och `play.step` gör om
`s = start(&s.scene)` med `restarts += 1` när spelarens undersida går under
det — samma handling som R och `storm_reset`, på den enda plats alla tre
konsumenter delar (fönstret, MCP, testen). `won` är spelets slut: inget efter
målet är ett fall. `Session.restarts` är en fråga (`play.restarts`),
`state_json` bär den, och `controls.status` skriver "Fell — restarted" i en
sekund efteråt (målet outrankar notisen). Pinnat i storm-play
(`a_fall_off_the_world_restarts_the_playtest_and_a_won_game_is_never_a_fall`:
omstarten vid tick 79, en andra räknas, en vunnen promenad på 600 ticks i −z
är inte ett fall) och storm-runtime (`status`, sex grenar); båda grenarna
röda bevisade isolerat med `if false &&` på omstarten (6 gröna, 1 röd) och
utan `&& !s.won` (samma). `tests/transport.ddr` gick 120 ticks i −x och
ramlande omstarten vid 72 (spelaren lämnar plattformen vid 22); 20 ticks nu,
med mätet i kommentaren. Bevis i binären: MCP 79 + 1 tick → `restarts 1`,
spelaren på (−2,7, 0,4, 0), grounded; 120 till → `restarts 2`, tick 40;
`storm_preview` visar "● Fell — restarted", "Tick 0", allt på startplattformen.
`--play --capture` byte-identisk mot gårdagens (AE 0). Byggtid 962 ms.
Dunder-fynd 129 (`dunder test` visar aldrig assertionens text).

**Landat 2026-11-29 (uppgift 4): tre feltexter i `storm-vulkan` som ljög om vad som föll, och tre kopior av staging-bufferen.** Mätt med en genomsökning efter `return .<Variant>` utan `device.fail(`: 25 träffar i `storm-vulkan/src` på `9ddea9e`, varav 6 sväljde en VkResult eller en händelse och 19 var äkta vägranar utan kod (SDL, presentation, tomma mått). De sex: `ibl.setup` returnerade `.Environment` ("föll") när miljökartorna *redan stod*, och `build_environment` skrev `could not build the environment maps at environment maps` — mätt med en prob mot `open_preview`: `Ok`, `Err(…)`; nu `Ok`, `Ok`, `Ok` (bygger om som Metal, `destroy` först, och `destroy` skriver hela posten till `nothing()` så `iblPass != 0` håller som "är det byggt?"). `ibl.create_cube`/`stage_lut` returnerade en nollbild och kastade koden; båda är `-> i32` med handtagen genom ut-parametrar. `ui.setup` skrev om `create_atlas`/`create_pipeline`:s steg till `.Ui` med texten `ui: no atlas` — vidarebefordrar nu steget. `ui.upload_atlas` är `Result<(), string>` som `ui.draw`: Storms egna vägranar (mått, pixellängd) med talen i texten, drivrutinens som `at … (VK_…)`; `describe` bor nu i `device.ddr` bredvid `fail`, den enda skrivaren av `lastResult`. Staging-bufferen (create → allocate → bind → map) stod i `texture.ddr`, `ibl.ddr` och `ui.ddr`, var och en läckande på sin egen felväg: en fabrik, `device.staging_buffer`, med en städning per väg och `record_atlas_copy` med en enda städväg. Bevis: tre captures (spel, Fox, DamagedHelmet) 0 pixlar mot basen, mätt mot `9ddea9e` (0.13.1, 9 013 ms, 1 719 funktioner) och igen efter rebase på `d00a16e` (Dunder 1.0.0, 697 ms, grind 29 rötter 4,5 s, 265/265 tester i 14 sviter). Fynd 128. Kvar av formen: `texture.ddr`:s `create_image` (allocate-fel lämnar `image`, bind-fel lämnar `image` + `memory`) och `depth.ddr`/`shadow.ddr`/`post.ddr` skapar sina bilder på samma sätt — nästa pass tar dem en i taget med AE = 0, eller en `device.image_2d(…)` i fabrikens stil.

**Design mot kod 2026-11-29 (uppgift 7, andra passet): HUD-adaptern togs bort.** Mätt mot `docs/design.md` §2.1 ("Det tidigare `Project.hud` går genom en kompatibilitetsadapter"): fyra `Project`-implementationer i trädet, noll skrev `hud()`; `controls.draw` (13 argument) hade en anropare — sitt eget test — och byggde en ny `view.State` per anrop, så designens "adaptern delar pekarfångst" inte var sant. Borta: traitens `hud`-default, `controls.draw`, `Hud.legacy` och testet av adaptern (ersatt av ett test av `draw_view` som bevisar samma tre saker: action en gång, fångst på press, släpp på release — fyra grenar röda bevisade). `draw_hud` är obligatorisk i traiten. 1 710 → 1 708 funktioner, tre captures AE = 0. Övriga mätta tal i design §1/§3b/§4 rättade (storm-vulkan 4 743, storm-metal 3 183, `metal.ddr` 881, "66 på Vulkan" → 62 som §1 redan sade, `window` pollas av `vulkan.ddr` inte `device`). **Design mot kod 2026-11-29 (uppgift 7, tredje passet): (a) och (b) mätta, (b) rivet.** (a) §2.1 `storm-render`/`render.frame` håller: `Renderer` äger `FrameGeometry`, `Primitives` och `plan` plus tre flaggor, översätter den färdiga scenen till pass, och `gather`/`vertex_bytes`/`load_model` nås bara av tester utöver `draw_view` — inget att riva. (b) Den omedelbara widget-formen i `storm-ui/widgets.ddr` rivs: `State` (+ `new`/`active`/`begin`/`end`/`button`/`slider`/`row`), `Theme`, `theme()`, `hit`, `SLIDER_HEIGHT`, `ROW_HEIGHT` — **0 produktionsanropare** (mätt: `grep -rn 'widgets\.' src packages/*/src tools --include=*.ddr` utom modulen själv ger bara `Pointer` (59 träffar: `runtime`/`editor`/`studio`/`controls.Frame`) och `decimal2` (`view.ddr:242`)). `view.ddr` är den fullständiga vyn (knapp, toggle, slider, fält, fokus, klipp, modal) på samma `interaction.Capture`; `hit` är `layout.Rect::contains` som redan har två egna tester. Kvar i `widgets.ddr`: `Pointer` och `decimal2`. Fyra tester som bara bevisade kopian borta; `decimal2` fick ett eget test och beviset om tomma intervallet flyttade till `tests/view.ddr` (knob på x = 120,0 = spårets start; 972 verticer; inget `Event` vid press, `Increase` eller `Activate` — första mätningen läste 40,0: hover-fyllnaden, inte knappen; kolonnregeln). storm-ui 35 → 32 egna tester (`@test` i `tests/*.ddr`), `fns` 2 819 / `bodies` 2 086, tre captures byte-identiska. design §2.1 omskrivet. **Kvar:** (c) `Renderer` på Vulkan är mätt (62 = 22 + 10 + 6 + 10 + 6 + 8, §3b) och ska inte mätas igen förrän ett kluster flyttar; (d) nästa pass tar §5b "Reglagen och panelerna" mot `view.ddr` + `paint.ddr` (vad "vektorgeometri med mjuk alfakant" är i koden: `smooth_rounded_rect`) och §6 mot `storm-studio`/`storm-editor` — mät först, rita om designen efter.

**Städmätning 2026-11-29 (uppgift 8, döda scripts och ostabila tester): trädet är städat — inget att riva, och de mest churnade testfilerna är förklarade commit för commit.** Mätt med `git log --format=%h -- <path> | wc -l` (330 committer, `rev-list --count HEAD` = 330 = `git log --oneline | wc -l`): de mest churnade filerna är docs (96/87/77), README (66), `storm-vulkan/tests/suite.ddr` (52), `storm-vulkan/src/vulkan.ddr` (46), `src/app.ddr` (37), rotens `tests/suite.ddr` (32), `storm-vulkan/src/state.ddr` (32) och `storm-scene/tests/suite.ddr` (16). Vulkan-svitens 52, klassade per commit med `git show <hash> -- <file>` och en `^[+-].*size_of\(…\)`-match: **14** är `size_of(state.Renderer)`-pinnen som fynd 125 tog bort (`2ad4f0f`), **5** är klusterpins som ändrades *i sin ägares commit* när klustret skapades eller flyttade (`ibl.Environment` i `a780bb4`, `ui.Atlas` i `aa275d0` 128 → 136, `post.Stage` i `2518cd0`), **24** lägger till ett `@test`, **2** är merges (`7f53e42`, `b605071`) och **7** ändrar en kommentar eller ett påstående åt gången i en commit som ägde kod (push-blocket 52 → 56 ord i `f192829`, vertexformatet 8 → 12 i `39b74dd`, `float_bits`-pinnen i `2d9fff8`, enums-genereringen i `54f4aa7`). Summan 14 + 5 + 24 + 2 + 7 = 52. Klusterpinsen har en extern domare och är inget kvar att göra: mätt i en fristående post att en `u32` till i `texture.Slot` ger 48 → 56, så `size_of(Slot) == 48` faller, och `Table = [Slot; 64]` faller med den. Rot-sviten: varje commit på ≤ 4 rader är en `import .x as _`-registrering (`app_load`, `launch`, `transport`, …) — fynd 86:s form, som `tools/check.ddr` vaktar nu. `tools/` (5 program), `examples/` (1) och `packages/*/tools/` (2) har alla en läsare i README/design.md eller varandra; `tools/bench-frame.ddr` körs grön (300 uppdateringar av 1 024 noder: 698 ms) och är design §5b:s mätfall. Fixtures: 0 döda — men en literal-grep över filnamn ger 21 nollor i `storm-image`, för namnen byggs av `png.fixture(name + ".png")` och en loop (`"helmet_cut_" + n.str()`); räkna `fixture(`-anropen, inte filnamnen. Ospårat skräp (inte i git, `.gitignore` täcker det) är borttaget lokalt: 5 probe-binärer i `build/x86_64-linux/` och `tests/out_cut_01.ppm` från 2026-11-26. Två false leads som mättes och lades ifrån sig: `./build/storm` i README och `.mcp.json` är *inte* en död sökväg (`dunder build -o build/storm` skriver dit, en egen kommandorad), och `editor_tree`/`gallery`/`fox_leg`-registreringarna i rot-sviten togs bort med spelet till Blomsterskogen (`849d2da`). **Tre mätfällor som kostade en omgång var:** (1) `git log -G'size_of(state.Renderer)'` ger **0** fast `f6c663a` ändrade pinnen — `(` och `)` är regexp-grupper i `-G`, inte literalparenteser; `-G'size_of\(state\.Renderer\)'` ger 14. Kontrollen som avslöjde det: `-G'size_of'` generiskt gav 29 medan varje enskild pin gav 0 — samma form som fynd 124, en nolla måste bevisa att den frågade, och kontrollen var en pin som *säkert* hade ändrats. (2) `git log --name-only | sort | uniq -c` gav 50 för vulkan-sviten där `git log -- path` ger 52, 15 för storm-scene mot 16 och 92/83/74/61 för docs och README mot 96/87/77/66 — merges delas upp annorlunda, så ett tal som en mening ska citeras kommer från `-- path`. (3) Ett första utkast av detta stycke skrev 50/9/»resten testtillägg» och 15 från name-only-räknaren och -G-träffar; klassificeringen per commit ovan gav 52/14+5+24+2+7/16. Design §1:s radräkning rättades i samma pass (storm-vulkan 4 766 → 4 841, storm-metal 3 183 → 3 240, båda enbart 1.0-migrationen `76ee3a2` plus staging-fabriken `8a69b7f` och ibl-fixen `e161670` på Vulkansidan; `records.ddr` stod 256 i prosan och 242 i tabellen — 256 är mätt, 242 ett skrivfel som aldrig mättes).

## Byggtid på Mikparchy

Senaste mätning: **685 ms** på trädet efter widget-formens borttagning (`tools/build-time.ddr`, 2026-11-29), Dunder **1.0.0**, Mikparchy: `parse` 35 ms, `lower` 116 ms, `mono` 15 ms, `mir2` 56 ms, `emit` 225 ms, `total` 448 ms; `types` 4 238, `fns` 2 819, `bodies` 2 086. 1.0 bygger om trädet på en tredjedel av 0.13.1:s tid och bytte samtidigt måtten (`--timings` är en rad på stdout, inga `compiler=`/`module_load_lex_resolve`-fält), så siffrorna under är historik och inte jämförbara med dagens. Senaste mätning under **0.13.1**: **8 972 ms** på trädet efter HUD-adapterns borttagning (2026-11-29): `compiler=` 7 888 ms, `module_load_lex_resolve` 806 ms, **1 708 kroppar** (1 710 före: `controls.draw` och traitens `hud`-default nådde `main` och är borta). Föregående mätning, **8 980 ms** på `a6e6954` (2026-11-29): `compiler=` 7 888 ms, 811 ms, **1 710 funktioner**; och **9 648 och 9 633 ms** på `8cc9859` (två `tools/build-time.ddr` + en `dunder build --timings`, 2026-11-27): `compiler=` 8 482 / 8 459 ms, `module_load_lex_resolve` 902 / 893 ms, **1 608 funktioner och 355 061 MIR-operationer** — de 102 funktionerna till är kvaternioner, `Spin` och MikkTSpace. Budgeten är 20 s. Trädet är detsamma som mätte 18,4–19,8 s under 0.12.0 (512 017 operationer, fynd 98): kompilatorn halverade tiden och tog bort 157 000 operationer — inget i Storm ändrades för det. **Alla siffror nedanför i det här avsnittet och i "Kvar i 3c" (18 557 → 18 776 ms, 94 % av budgeten) är 0.12.0-mätningar**: de är jämförbara med varandra, inte med ett 0.13.1-bygge, och det som är sant av dem är fortfarande det *relativa* (PNG kostade 1 100 ms och JPEG 220 ms när de nådde `main`; under 0.13.1 mätte fynd 98 PNG till 42 ms och JPEG till 27). En ny mätning skriver alltid kompilatorversionen vid talet.

Historik under 0.12.0 (för jämförelse med äldre commits, inte med dagens träd): **18 509 och 18 513 ms** på `460c428`, **18 540 ms** på `6a4e683`, 18 385/18 395 ms på `e264590`, 18 200/18 244 ms på `9f879c9`, 16 249 ms med `depth.Depth`, 16 197–16 523 ms på `1a7f0e2`.

Med molnbanan, animationssystemet och den riggade räven byggde `a9c8087` på **15,245 s** med Dunder 0.11.3 på Mikparchy. Mätningen gjordes i en ren klon med beroendena hämtade och föregående binär borttagen. Trädet på `a84ade9` med Dunder 0.12.0: **14 926–15 076 ms** (`--timings`: 1 238 emitterade funktioner, 386 871 MIR-operationer; `--profile-compiler`: `mir_pipeline` 10,4 s av 14,6 s).

`tools/build-time.ddr` mätte tidigare **15 079–15 700 ms** på
`77d9b0c`. Dagen innan var trädet 6 850 ms. Halva ökningen är kompilatorn
(samma commit `54214f3`, Dunder 0.11.0 → 0.11.3: 6,9 → 9,1–10,3 s, fynd
70); den andra halvan är spelets +496 emitterade funktioner (680 → 1 176)
och +115 000 MIR-operationer. Det finns inget enkelt offer: en stubb-`main`
med hela manifestet bygger på 207 ms, `shader.ddr`s inbäddade SPIR-V-ord
(16 982 ord i 28 shaderfunktioner) kostar 70 ms, och `--timings` visar
`mir_pipeline` = 10,0 s av 14,1 s utspridda på allt.

Beslut tills vidare:

- **Ingen ny kod läggs i `main`:s nåfång utan att byggtiden mäts.** Ett
  paket som bara står i manifestet och inte anropas kostar inget: en
  stubb-`main` med alla femton paket bygger på 207 ms. Kostnaden kommer
  när `app.ddr` kallar det. Nästa funktion som drar in ett helt subsystem
  i bildrutan mäts med `tools/build-time.ddr` före och efter.
- **Växer trädet förbi 16 s (80 % av budgeten) är nästa steg i Dunder-repot,
  inte här.** Det hände en gång: 0.12.0 tog trädet till 19,8 s och pushen
  stannade (fynd 98); 0.13.1 gav det tillbaka till 9,6 s. `--timings`
  räknar funktioner och operationer för hela bygget, inte per modul eller
  funktion (fynd 70–71, 98); utan den siffran är varje sänkning en
  bisektion. Rekommendationen står i dogfood.md.
- **`--incremental` är inte vägen runt.** Budgeten gäller från-scratch, och
  den är definierad som kompilatorns väggklocka på Mikparchy.

Varje steg som rör vad en backend ritar vidrör nu **två backends och två
shaderuppsättningar**: `packages/storm-vulkan/shaders/*.glsl` och
`packages/storm-metal/shaders/storm.metal`, och bakom dem
`tools/shaders.ddr`, som har `--check` sedan 2026-11-24 (utgång 1 när
`shader.ddr` skiljer sig från vad källorna kompileras till; en include som
`display.glsl` räknas, eftersom verktyget kompilerar om allt) — regeln
"kör om verktyget" är därmed ett kommando som fallerar, inte en att komma
ihåg. Beviset är en
capture på den backend maskinen har, och `dunder check --target x86_64-linux`
från en Mac håller den andra typgrön.

## 0. Klart: skuggor, transparens och dynamisk graf

Skuggpass med MAX-blending i en R32-bild, transparent pass med egen blend-pipeline
och en rendergraf som återanvänder passföljden tills scenens aktiva pass ändras.

Scenfärgen kan filtreras på GPU:n på både Metal och Vulkan. FXAA och färgtoning med en diskret glöd delar ett fullskärmspass före HUD och editor. Metoden används även för bildexport. När både FXAA och färgeffekter är avstängda går scenen direkt till slutbilden. [Jämför kantutjämningen](kantutjamning.png)

## 0b. Klart: textrenderingen

Textatlasen samplar: UI-vertexen matar `vec4(x, y, u, v)` på location 0 (offset 0) och
`vec4(r, g, b, a)` på location 1 (offset 16), descriptor-layouten deklarerar binding 0 som
`COMBINED_IMAGE_SAMPLER`, och UI-shadern räknar NDC med Vulkans y-ned-konvention.
Felen och deras orsaker står i [dogfood.md](dogfood.md#uppföljning-editor-ui-overlay-effekter-och-textatlasen)
(fynd 34–36).

Editorn mäter och ritar text i fönsterpunkter. Glyfatlasens upplösning följer pixeltätheten och båda grafikvägarna samplar den linjärt. Panelbredd, textmått och träffytor använder samma koordinater. Se [dogfood.md](dogfood.md#uppföljning-textåtergivningen).

## 0c. Klart: djupbufferten

Renderpasset har två bilagor: färg och en `D32_SFLOAT`-djupbild (OPTIMAL,
`DEPTH_STENCIL_ATTACHMENT`), som rensas till 1.0 varje frame och återskapas med
swapchainen. Mesh-pipelinen kör `depthTestEnable`/`depthWriteEnable` med `LESS`;
glaspipelinen testar men skriver inte, så glas döljer inte geometrin bakom sig.
Himmeln rör inte djupet. Painter's algoritmen är borta ur `main.ddr`: opaque
ritas i deklarationsordning, bara glaset sorteras bakifrån-fram för blendingens
skull. Beviset står i [dogfood.md](dogfood.md#uppföljning-djupbufferten).

## 0d. Klart: miljöbelysning (IBL)

Metallerna speglar nu himlen i stället för att se ut som pastellplast. Tre
kartor byggs en gång vid start av `ibl.ddr`, alla från samma himmelmodell som
`sky.frag` ritar (samma sol, zenit och horisont som `main.ddr` skickar in):

- **Miljökub**, 64 × 64 per yta, `R16G16B16A16_SFLOAT`, sex mipnivåer. Nivå 0
  är himlen renderad från origo med en fullskärmstriangel per yta (`env.vert`
  återskapar riktningen ur ytans bas, `env.frag` ritar kurvan). Under horisonten
  finns en markton som är ljusast vid horisonten; det är den som ger metallen
  en ton skillnad mellan ovansida (himla) och sidor (mark).
- **Prefiltrad spegel**, nivå *i* är en GGX-importancesamplad konvolution av
  nivå *i − 1* med roughness *i* / 5 (`prefilter.frag`). `mesh.frag` samplar
  med `textureLod(env, r, roughness * 5)`, så guld (0.10) får en skarpare
  spegling än stål (0.28).
- **Diffus irradians**, 16 × 16 per yta, cosinusviktad konvolution av nivå 0
  (`irradiance.frag`). Diffus ambient är `irradians * kd * albedo / π`.
- **BRDF-LUT**, 64 × 64 `R32G32_SFLOAT` med (skala, bias) per (N·V, roughness),
  beräknad på CPU:n i `storm-core.brdf_lut` (UE4:s `IntegrateBRDF`, 512 sampel
  per texel) och uppladdad via en staging-buffer. Spegelambient blir
  `prefiltrad * (F0 * skala + bias)`.

Kartorna binds på mesh-pipelinens descriptor set 0 som binding 2, 3 och 4;
`shadow.ddr` äger setet och deklarerar bindingarna. Push constants var vid
landningen oförändrade (då 60 ord = 240 byte; blocket är sedan 3e 56 ord =
224 byte, `MESH_FLOATS`). Solens direkta term och skugguppslaget är orörda.
Matematiken (kubytornas baser, projektionen och BRDF-integralen) ligger i
`storm-core` och har sex tester utan display (två kubbas-, fyra BRDF-tester i
`tests/suite.ddr`, räknade 2026-11-29). Felen på vägen står i
[dogfood.md](dogfood.md#uppföljning-ibl) (fynd 46–50).

## 3. Texturer (UV i strömmen, sampling, glTF-bilder)

En vertexström delas av kuber, plan, glTF-modeller och skuggpasset. Sedan
3a äger `storm-gfx` vertexformatet. Vulkan beskriver det med `layout.vertex_input()` (post med en binding
och fyra attribut, `VERTEX_FLOATS = 12`, `VERTEX_BYTES = 48`) och
`enums.apply_vertex_input` skriver dess enum-fält; `pipeline.ddr` och
`shadow.ddr` deklarerar samma post, och `mesh_pass`/`shadow.mesh` validerar
`len % VERTEX_FLOATS`. Stride, offset och format finns inte på någon annan
plats i paketet.

### Beslut inför 3a–3b (researchad 2026-11-23)

- **Ett ställe äger vertexformatet.** Inte två pipeline-beskrivningar som
  hålls lika "för hand". `pipeline.ddr`:s `Vertices` namnger layouten en
  pipeline deklarerar (`.Mesh`, `.Ui(stride)` eller ingen), och `describe`
  skriver varje forms post från en enda fabrik + skribent per layout
  (`vk.vertex_input` + `enums.apply_vertex_input` för meshens fyra attribut,
  `vk.ui_vertices` + `enums.apply_ui_vertices` för UI:ts två); `shadow.ddr`
  deklarerar `.Mesh` som alla andra (shadern läser bara location 0, men
  pipelinen måste fortfarande deklarera allt bufferten innehåller — annars
  läser skuggpasset 24-byte-stride ur en 32-byte-ström och hela skuggkartan
  blir fel *utan något felmeddelande*).
  Det är det enda sättet "ändra på alla platser eller ingen" upphör att vara
  en regel man kommer ihåg: det finns en plats. `stride` och `% 8`-valideringen
  i `mesh_pass`/`shadow.mesh` härleds ur samma konstant (`VERTEX_FLOATS`).
- **Ingen V-flip. Någonsin.** glTF 2.0 §3.8.3: UV (0,0) är bildens **övre
  vänstra** hörn. Vulkan, D3D och Metal har alla samma konvention — bara
  OpenGL (och WebGL via `UNPACK_FLIP_Y`) har nedre vänstra. Storm samplar i
  Vulkan: `texture(base_color, uv)` rakt av, bilden laddas som den ligger i
  PNG:n (rad 0 = överst). OpenGL-reflexen `v = 1 - v` är fel här; den ska
  inte ens finnas som kommentar i koden, bara här som förklaring.
- **UV saknas → `(0, 0)`, inte fel.** Khronos `Box.glb` har bara `POSITION`
  + `NORMAL` (verifierat mot filen), FoxFixed har `TEXCOORD_0`. Filament gör
  samma val (en dummy-buffert för UV0 när materialet inte kräver den).
- **`R8G8B8A8_SRGB` för `baseColorTexture`, `UNORM` för allt annat.** Spec
  §3.9.2: "The base color texture MUST contain 8-bit values encoded with the
  sRGB transfer function … decoded to real linear values before any
  computations; SHOULD be decoded before linear interpolation" — hårdvarans
  sRGB-avkodning vid sampling uppfyller exakt det, och Storms `mesh.frag`
  räknar redan linjärt och tonemappar med ACES. `metallicRoughnessTexture`
  (G = roughness, B = metallic), normal- och occlusion-kartor är **linjära**
  (UNORM). PNG:ns egen ICC/gamma ignoreras (spec: "MUST be ignored").
  `enums.Format` har båda (`R8G8B8A8_SRGB = 43`, `_UNORM = 37`).
- **Mipmap från dag ett.** En 1024²-textur utan mipmaps skimrar på avstånd;
  `blit`-kedjan finns i `ibl.ddr` (`create_cube` med mipnivåer). Kedjan
  byggs med `vkCmdBlitImage` per nivå (inget `vkGenerateMipmaps` i Vulkan 1.0
  utan `VK_KHR_maintenance5`/1.3) — eller först med `mipLevels = 1` och
  `maxLod = 0` som bevis, mipmaps som 3b:2.

### 3a. Klart: ett vertexformat — position, normal, uv

Tolv floats per vertex, 48 byte sedan 3e(a) (position, normal, uv, tangentram); `gfx.cube`/`plane` bygger sina ytor med
`gfx.vertex`/`push_quad` och bär uv (0,0)..(1,1) per yta (v = 0 är
bildens överkant, glTF-konventionen — ingen flip i shadern), `gltf.interleave`
läser `TEXCOORD_0` och ger `(0,0)` när primitiven saknar den, `mesh.vert`
skickar `uv` vidare på location 9. Bevis: `interleave`-tester mot Khronos
`Box.glb` (36 index × 8 floats, alla uv = 0) och `FoxFixed.glb` (464
verticer, 1728 index, `TEXCOORD_0` men ingen `NORMAL`; uv (0.5287, 0.6786)
för index 0, utläst ur filen med Python innan testet skrevs);
`vertex_input_declares_the_whole_stream` pinner C-ordningen (storlek 48,
16 byte mellan attributen, råorden `[0,0,0,0][1,0,0,12][2,0,0,24]`).
Capture med uv som färg (`out = vec4(uv, 0, 1)`, sonder, inte committad):
kubyta (214,83) → (127,159) från övre-vänster till nedre-höger, himlen
(180,200,227) oförändrad; tillbaka till PBR: **AE = 0** mot baslinjen för
både standardscenen och `--glb FoxFixed.glb`. De tre sista råa enum-heltalen
i `shadow.ddr` är borta (design.md steg 2: 3 → 0).

### 3b. Sampling (landat 2026-11-24)

En materialtextur samplas i `mesh.frag`: `albedo = base_color.rgb * texture(base_texture, vertex_uv).rgb`. Kontraktet står i `storm-gfx`: `Texture { id: i64 }` är ett värde (aldrig en pekare; `no_texture()` är id 0), `Backend::upload_texture(pixels, width, height)` tar RGBA8 och bygger mipkedjan, `free_texture` och `mesh(…, texture, surface)`. Scenen och appen känner inte till Vulkan: studions golv bär `--texture FIL.ppm` (en P6-capture, läst av `image.read_rgba`), valt efter nodens identitet (`Study.floor`), inte efter namn.

Fakta som blev kvar av researchen ovan och gäller fortfarande: mipkedjan byggs med `vkCmdBlitImage` LINEAR (specen filtrerar sRGB i linjärt rum), `BLIT_SRC | BLIT_DST | SAMPLED_IMAGE_FILTER_LINEAR` frågas vid uppstart (`GetPhysicalDeviceFormatProperties`) och saknas de faller det tillbaka på **en** nivå — `r.material.blit` är 0 då och shadern samplar ändå. Två val skiljer sig från planen, båda för att grunden skulle bära:

- **Texturerna har en egen tabell, `texture.ddr`, i stället för att byggas på `device.sampled_texture`.** `SampledTexture` äger en layout, en pool och *en* sampler per bild — rätt för post-passet och UI-atlasen, som har en textur var, men en materialtextur är en av många. Sedan 3d steg 1 (`e264590`) gäller: **en** delad set-layout för set 1 med **fem** bindings (0 bas, 1 metallic/roughness, 2 normal, 3 occlusion, 4 emissive — alla `COMBINED_IMAGE_SAMPLER` i fragmentstadiet), **ett set per draw** och pooler utan tak: den första rymmer `INITIAL_SETS` = 256 draw, en som tar slut följs av en dubbelt så stor (upp till `POOLS` = 8 st), och `begin_frame` frigör dem alla efter stängslet. Tabellen (`Table` i `state.Renderer.material`) har 64 slotar (`CAPACITY`), var och en med image, memory, view, **sin egen sampler**, generation och en linjär-flagg; slot 0 är en vit 1×1-textur som skapas vid uppstart, så `no_texture()` och ett frigivet handtag binder samma vita fallback och shadern behöver ingen gren. Undantaget är normalmappningen: dess identitet är den platta normalen (pixeln `(127, 127, 255)` i en egen textur, `r.material.flat`), för vit skulle peka ut ur ytan. Handtaget är `generation << 16 | slot + 1`: en frigiven och återanvänd slot svarar inte på det gamla handtaget (`texture_handles_survive_a_slot_being_reused`), och 0 är alltid ogiltigt. Push constants är oförändrade.
- **Anisotropi och `wrapT` är kvar i 3c; samplarparametrarna (`wrapS`, filter) läses sedan 3c.** Varje uppladdning får sin `gfx.Sampler` och sin `gfx.Encoding` (bara basen är sRGB), och `storm-gltf` översätter glTF:s samplerobjekt till den. Läget är mätt: `mesh.frag` deklarerar `set = 1` binding 0–4; anisotropi saknar fält i `gfx.Sampler` och sätts ingenstans.

På Metal är det samma kontrakt (`storm-metal/src/texture.ddr`): en lista `[]Texture` med slot 0 vit, samma handtagaritmetik, `RGBA8Unorm_sRGB` för en färg och `RGBA8Unorm` för en karta, den platta normalen `(127, 127, 255)` för ett material utan normalmapp. Metal har inga descriptor sets: en draw binder alla fem kartor direkt (`metal.ddr`, `texture(4 + b)`/`sampler(2 + b)` för b = 0..4), och `mesh_fragment` deklarerar bara de två den läser — basen (`texture(4)`) och MR-kartan (`texture(5)`, `sampler(3)`), för `metallic = factor × B`, `roughness = factor × G` — vilket är giltigt: en funktion får deklarera en delmängd av det som bundits. Metal har ingen mipkedja här (`replaceRegion` fyller nivå 0, och paketet har ingen blit-kodare): **1 nivå** tills 3c. Den är typkontrollerad (`dunder check` når den från roten) men har inte setts i en bildruta — det är selftestets jobb på Macen.

Bevis (Mikparchy, låst session, `--capture --frames 1`): utan `--texture` är capturer **AE = 0** mot baslinjen både i spelet (`f9fcc23`-binären, 1280×800) och i studion — vit fallback × basfärg = basfärgen, och set 1 binds för varje mesh. Med `--texture` (en 2×2 PPM med fyra färger) på `--studio`: golvet bär texturen och ingenting annat (pixelprover: golv `(92,124,124) → (65,86,76)`, kub `(188,169,139)` oförändrad; AE 72 802 mot studions baslinje). Med en 256×160 capture som textur (9 nivåer, blit-kedjan): bilden syns på golvet och cyclorama-väggen, mjuk på avstånd — mipkedjan fungerar. Kvar av beviset i planen: en 1024²-textur på avstånd mot `mipLevels = 1` (skimret) — det hör till 3c, när en riktig glTF-textur finns.

### 3c. Klart: glTF-bilder och material (landat 2026-11-25)

Tre committer: `2c0c33c` (PNG-avkodare), `496d59b` (`gfx.Sampler`), `05a0250`
(gltf → scene → app). Bevis: FoxFixed.glb renderas med pälsen — medelvärdet
över rävens kropp gick från neutralgrå (124,121,112) till varm pälsbrun
(114,91,69), pixel (640,600) = (71,33,8) — och avkodningen av `images[0]`
ger de pixlar Pillow läser (tre prober: (67,63,30) vid (0,0), (219,135,41)
vid (512,512), (255,250,242) vid (541,694)). Box.glb, som inte har några
texturer, ger AE = 0 mot 3b-capturen, liksom spelscenen och `--texture`.
DamagedHelmet avkodas sedan 2026-11-26: baseline- och progressiv JPEG (den har en progressiv bild av fem; se "Kvar i 3c").

**Vad filerna innehåller** (uppmätt med en chunk-läsare över de elva
Khronos-/Katla-filerna, 2026-11-25): färgtyp 2 (RGB) och 6 (RGBA) dominerar,
typ 0/1/3/4 finns i fixturerna men inte i modellerna; bitdjup 8 överallt,
ingen interlace; DamagedHelmet är den enda med `image/jpeg`. FoxFixed:s
sampler har `magFilter 9729`, `wrapS/T 10497` och **ingen `minFilter`** —
specens default ("When magFilter or minFilter are undefined, a sampler with
repeat wrapping and LINEAR/LINEAR_MIPMAP_LINEAR filters SHOULD be used") är
alltså det vanliga fallet, inte undantaget.

**Vad som landade, och två beslut som ändrades mot planen:**

- **Avkodaren är `storm-image`**, inte `storm-gltf`: `image.decode_png(data)
  -> Result<Image, string>` ger samma `Image { width, height, pixels }` som
  `image.rgba` (RGBA8, rader uppifrån och ned, ingen padding). Bitdjup 16 och
  Adam7 vägras med meddelande; fem färgtyper och fem radfilter; gräns 256 MiB
  räknad i `i64` innan något allokeras; zlib som `git`-beroende med `rev` och
  låsfil. Femton tester med PNG:er skrivna av Python/zlib och Pillow, och
  referenspixlarna är *Pillow*s, inte skriptets.
- **`storm-gltf` läser bilderna men dekodar dem inte** — *ändrat mot planen*
  (`Part.texture: image.Image`). En bild i glTF-paketet är `Image { mime,
  data }`: mime-typen och bufferView:ns bytes, och `Part.texture` är indexet i
  `Asset.images` (−1 = ingen). Skäl: storm-gltf ska inte bero på storm-image
  (avkodaren kostar 1,1 s kompilering, dogfood 82, och avkodning hör hemma
  där en backend finns); en MCP-förhandsvisning dekodar `asset.images[i].data`
  själv. Appens `load_model_into` dekodar varje bild och laddar upp den.
  Formatet väljs på **filens signatur** (`image.decode(data)`: `89 50 4E 47`
  är PNG, `FF D8` är JPEG), inte på mime-typen — *ändrat 2026-11-26*: en
  glTF:s mime-typ är ett påstående om bytena, bytena är fakta, och med
  signaturen som vägledning finns det ingen "kom ihåg vilken avkodare mime
  kräver" att glömma. En oläsbar bild vägras med vad som är sant om den:
  `image N is not a readable image: JPEG has no scan`.
- **Samplern följer texturen vid uppladdning, inte ritposten** — *ändrat
  mot planen* (`Material.sampler: gfx.Sampler`). `gfx.Sampler { mag, min,
  mips, wrap }` med `Filter { Nearest, Linear }`, `MipFilter { None, Nearest,
  Linear }` (`None` = ingen mipkedja alls) och `Wrap { Repeat, MirroredRepeat,
  ClampToEdge }`; `gfx.sampler()` är specens default. `upload_texture` tar
  den, båda backends bygger en sampler per textur (Vulkan: `samplers: [ptr; 64]`
  i tabellen, förstörd med bilden; Metal: `MTLSamplerDescriptor` per textur,
  `sampler_of(textures, id)`), och den delade `Material.sampler` i Vulkan är
  borta. Skäl: en `VkSampler` är en resurs per textur, och planen sa det själv
  ("samplern hör till texturen i glTF") men placerade den på ritposten — ett
  värde på `Material` som backenden får bygga om varje frame. En textur är
  bild + sampler; det är vad en `gfx.Texture` nu är.
- **Ett okänt filter- eller wrap-tal är `Err`, inte default** (som planen,
  Filament och glTF-SDK): `sampler 0: magFilter 97 is not a glTF filter`.
  glTF:s tal är `pub const` i `storm-gltf/src/textures.ddr`, inte en enum —
  och översättningen är en if-kedja, för en `const` kan inte vara ett
  `match`-mönster (dogfood 83).
- **`storm-scene.Material.texture: gfx.Texture`** (kontraktets värde, inte en
  backend), satt av `scene.textured(material, texture)`; `set_material`
  kopierar det och `record_mesh` binder `item.material.texture`. Appens
  specialfall "golvet bär `--texture`" är borta: golvet sätter texten i sitt
  material som alla andra, och `--texture` utan studio säger det med text i
  stället för att indexera ett golv som inte finns (exit 103, tyst).

**Kvar i 3c:**

- **JPEG: baseline och progressivt är landade (2026-11-26).**
  `packages/storm-image/src/jpeg.ddr` (770 rader) avkodar SOF0 och SOF2 med
  varje sampling upp till 2×2 (4:4:4, 4:2:0, 4:2:2, grå), med och utan
  restart-markörer, till samma `Image` som PNG. Formen är PNG:s: markörgång,
  vägran med namn, Pillow/libjpeg-turbo 3.2.0:s pixlar som referens i
  femton tester (sju handgjorda baseline-fixturer, DamagedHelmet 512²,
  `progressive16`, `helmet_mr_256` med tio trunkeringar, och
  `helmet_prog_restart` med DRI = 4). Tre beslut, alla mätta mot Pillow i
  stället för gissade: (1) **IDCT är den exakta separabla DCT:en i `f64`**
  (T.81 A.3.3, ingen AAN-tabell att komma ihåg; resultatet skiljer sig från
  libjpegs heltals-IDCT med ≤ 1 per kanal); (2) **chroma hålls flytande genom
  upsamplingen in i färgmatrisen** — att avrunda chroma till 8 bitar före
  matrisen (libjpegs ordning) är *sämre* på varje fixtur (444: 256 kanaler
  över 1 mot 0; Helmet: 98 026 mot 2 384); (3) **triangel-upsampling**
  (h2v1/h2v2 "fancy", 3/4 : 1/4 i 2·step-delar), bevisad mot Pillow på
  4:2:0, 4:2:2 och udda 9×9. Tolerans ±1 på de små fixturerna; Helmet 512²
  har worst 3 / 2 384 av 786 432 kanaler / medel 0,14, så dess tolerans är 3
  med kravet medel < 0,5 (ett logikfel ger medel ≥ 5: mätt 37 för fel
  upsamlingsmodell). Huffman är den kanoniska formen (första kod per längd
  + startindex, T.81 F.2.2.3), vilket gav 7,5 → 5,9 s på 2048² mot en
  linjärsökning per bit. **Kostnad: 220 ms byggtid för baseline** (18 557 →
  18 776 ms; PNG kostade 1 100, dogfood 82); den progressiva delen når
  `main` bara genom `jpeg.ddr`, som redan var med, och mättes till +25 ms
  (9 603 → 9 644/9 616 ms, inom bruset). 5,9 s för 2048² (varav IDCT 2,0 s,
  Huffman 2,7 s, pixlar 2,8 s).
  *Den progressiva designen, som koden nu är:* en **koefficientbuffert per
  komponent i naturlig ordning** (`Component.coefficients`, `[]i32`, 64 per
  block, råa — dekvantifiering sker i IDCT:n), dit varje scan skriver via
  T.81 G:s fyra MCU-procedurer (`dc_first`, `ac_first`, `dc_refine`,
  `ac_refine`, 90 rader) och baseline-`block` (27 rader) som femte fall
  (Ah=0, Ss=0..63, en scan). `decode` går markörerna igenom och kör varje SOS
  genom `decode_scan` (flera SOS med DHT emellan; icke-interleaved scannar
  har *sin egen* MCU-grid — blockgridden, ett block per MCU), och dekvant +
  IDCT + upsampling körs en gång efter sista scan. `EOBRUN` är
  scan-tillstånd som nollställs vid varje scan-start och varje restart
  tillsammans med prediktorerna; en AC-first-EOB `r` betyder `2^r +
  appended` **plus nuvarande block** (`eobrun − 1` returneras), i AC-refine
  **minus nuvarande block** (libjpeg `jdphuff.c` rad 424 mot 562–568 —
  asymmetrin är den vanligaste buggen i nya dekodare och är testfall i sig
  genom `helmet_mr_256`). Validering per scan enligt
  `start_pass_phuff_decoder`: DC-band ⇒ `Se == 0`; annars `Ss ≤ Se < 64` och
  **exakt en komponent**; refine (`Ah ≠ 0`) ⇒ `Al == Ah − 1`; `Al ≤ 13`;
  ZRL är **15 + loopens steg**, inte 16 (libjpeg rad 414 — den buggen gav
  fyra felaktiga block av 1 024 på `helmet_mr_256`, alla efter ett ZRL, och
  hittades genom att varje block jämfördes koefficient för koefficient mot
  en oberoende Python-dekodare). Fixturer och mätverktyg:
  `tests/fixtures/jpeg_tools.py` (`scans`, `census`, `glb`, `trunc`);
  `helmet_cut_NN.jpg` är filen avklippt efter scan N + EOI (en *verklig*
  trunkerad progressiv fil — libjpeg avkodrar den till N-scan-bilden och
  våra tio avkodas alla, den tionde exakt lika med hela filen). En
 varning för den som jämför de nio första mot libjpegs PNG:ar: libjpeg
  **utjämnar DC-bilden** (`jdcoefct.c decompress_smooth_data`, default på
  för ofullständiga progressiva bilder), så deras pixlar är inte
  `128 + DC·q/8` och skillnaden (±4–8 spridda, vid kanter 60+) är inte ett
  dekoderfel. **Kvar:** hastighet — 5,9 s för 2048² är en laddningsskärm;
  nästa mätpunkt är bit-läsaren (ett `receive`-anrop per bit, ~10 M anrop
  per 2048²-bild; en 32-bitarsackumulator med korrekt invariant är den
  uppenbara formen, men det första försöket var fel och togs bort: mät,
  antag inte). Ingen av de elva modellfilerna har 16-bitars, aritmetisk
  kodning, eller en progressiv fil med DRI utöver testfixturen.
- **Metal:s mipkedja.** `storm-metal/src/texture.ddr` fyller nivå 0 med
  `replaceRegion` och har ingen blit-kodare: en textur på Metal har **en**
  nivå, och `mips != None` mappas idag till `NotMipmapped`. Vulkan bygger
  kedjan med `vkCmdBlitImage`; Metal behöver `MTLBlitCommandEncoder` i samma
  upload, och det syns bara i en bildruta på en inloggad Mac
  (`tools/selftest.ddr`).
- **`wrapT` och anisotropi** läggs till när en fil ber om dem: `gfx.Sampler`
  har `wrap` (en) och ingen anisotropi; ingen av de elva filerna skiljer
  wrapS från wrapT eller har `KHR_texture_transform`. Vulkan kräver
  `samplerAnisotropy` påslaget på enheten innan `anisotropyEnable` (dogfood
  25: Intel Iris Plus har `maxSamplerAnisotropy = 16.0`).
- **`KHR_materials_pbrSpecularGlossiness`.** Tiger.glb är den enda av de elva
  som använder det (QA 2026-11-25): `diffuseTexture` och
  `specularGlossinessTexture` i en extension, inga
  `pbrMetallicRoughness`-fält, och filen listar den i **båda**
  `extensionsUsed` och `extensionsRequired`. Extensionens egen tabell
  säger "fail to load" för en klient utan stöd när den är required — Storm
  laddade den och ritade vit, ett svalt fel. Nu vägrar `storm-gltf` varje
  `extensionsRequired`-namnet med namnet (glTF 2.0 §4, testat). Extensionen
  är **arkiverad** av Khronos ("Superseded by KHR_materials_specular",
  2021), och three.js tog bort sitt stöd 2022 till förmån för
  `gltf-transform metalrough`. Beslut: Storm läser den inte.
- **Byggtiden:** 16,4 s → 18,2 s när `decode_png` + zlib nås från `main`
  (dogfood 82), → **18,8 s** med JPEG-avkodaren nådd från `main`
  (2026-11-26, mätt före och efter med `tools/build-time.ddr`: 18 557 →
  18 776 ms, alltså 220 ms för 506 rader) — 94 % av budgeten. Ett nästa
  paket på den här vägen mäts på samma sätt före och efter, och om det
  hamnar över 19 s hör det till Dunder-repot att mäta vad som är dyrt,
  inte till Storm att hoppa över funktionen.

### 3d. De linjära texturerna — researchat och beslutat (2026-11-25)

En yta har i dag en textur (`Material.texture`) och två skalärer
(`metallic`, `roughness`). glTF låter en yta bära fem texturer, och Storm
läser en. **Vad det kostar, mätt i pixlarna på Katlas filer:** Avokadon och
Lanternen har båda en `metallicRoughnessTexture` och en `normalTexture`
(PNG, 2048², 8 bitar, RGB) men ingen `metallicFactor`/`roughnessFactor` i
materialet — så Storm ritar dem med specens default **metallic 1.0,
roughness 1.0**, medan kartorna i genomsnitt säger metallic **0** (B-kanal)
och roughness **0.86** (G) för avokadon, 0.20/0.61 för lanternen. En
organisk avokado ritas som matt metall (F0 = albedo i stället för 0.04).
Det är samma sortens svalda fel som Tiger hade (3c): filen ber om något
Storm inte läser, och bilden ser ut som något annat. Lanternens
`emissiveTexture` (`emissiveFactor` = [1,1,1], ingen
`KHR_materials_emissive_strength`) är nästan svart i medel (8,7,4) — ljuset
sitter i ljusan och hänget, som därmed är släckt. DamagedHelmet har alla fem
men vägras (JPEG). Box, FoxFixed, Fox, FoxBlender och Regular_plane har
inga av de fyra och påverkas inte.

**Fakta från specen (glTF 2.0 §3.9.2–3.9.3) som är oföränderliga:**

- *"If a texture is not given, all respective texture components MUST be
  assumed to have a value of 1.0"* — Storms vita 1×1-fallback är exakt
  den regeln, redan. *"the factor value acts as a linear multiplier for
  the corresponding texture values"* — shaderns form blir
  `metallic = params.x * mr.b`, `roughness = params.y * mr.g`; faktor utan
  textur är oförändrat (1 × faktor), textur utan faktor är texturen.
- **Kanalordningen är G = roughness, B = metallic.** R lämnas där (se
  nästa punkt), A ignoreras. Den äldre 2.0-utkastet (2017) sa R = metallic,
  G = roughness — det är fällen varje tredje implementation går i, och
  Filaments shader bär kommentaren om det
  (`material.roughness *= mr.g; material.metallic *= mr.b`).
- **Occlusion läses ur R — men bara från den textur `occlusionTexture`
  pekar på.** Khronos (donmccurdy, glTF#1982): *"an implementation should
  not attempt to treat it as occlusion information unless indicated by an
  occlusionTexture pointer"*, även när `metallicRoughnessTexture` har data
  i R. Den vanliga ORM-packningen (en bild, `occlusionTexture` och
  `metallicRoughnessTexture` pekar på samma `textures[i]`) är giltig, men
  det är *pekaren* som säger det, inte kanalen. En genväg som läser R ur
  MR-kartan är alltså förbjuden av specen.
- `occlusionTexture.strength` och `normalTexture.scale` är valfria med
  default **1.0**; `1.0 + strength * (occlusion − 1.0)`, och `scale` skalar
  X och Y **före** normalisering. Ingen av de elva filerna sätter dem.
- Normal-kartan: `rgb * 2 − 1`, OpenGL-konvention (+Y upp). Båda
  Katla-kartorna har medel (127,127,255) = platt +Z, som förväntat.

**Tangenter är den stora frågan, och mätningen avgör den.** En normal-karta
behöver ett tangentbasrum (T, B, N) per vertex. Vid mättillfället var
Storms vertexformat åtta floats (position, normal, uv) utan tangent och
ingen rad läste `TANGENT`; sedan 3e(a) (`39b74dd`, 2026-11-27) är den tolv
och `interleave` läser filens tangent. Avokado, Lantern och Tiger har `TANGENT` i filen,
DamagedHelmet har den inte. **Spegglade UV:er finns** (mätt på
triangelns UV-Jacobian `det = (u1−u0)(v2−v0) − (u2−u0)(v1−v0)`, per fil
med `TANGENT` och per triangel i Helmet): Lantern har 128 av 5 394
trianglar med `det > 0` och Tiger 3 av 27 386, Avokado 0 av 682;
DamagedHelmet har **7 783 av 15 452** med `det > 0` mot 7 659 med
`det < 0` — dess vänsterhalva (tyngdpunkt x = −0,40) är en spegling av
högerhalvan (x = +0,40) som delar samma UV-ö, plus 10 degenererade
UV-trianglar (`det = 0`). Den tidigare meningen här, "ingen av de elva
har spegglade UV:s", var ett antagande och var fel.

Vad filens `TANGENT` egentligen innehåller, mätt i f64 mot geometrin
(Lengyel per triangel: `t ∝ (e1·dv2 − e2·dv1)/det`, `b ∝ (e2·du1 −
e1·du2)/det`, dvs. `t = +dp/du` och `b = +dp/dv`):

- Filens `t` är `+dp/du` i praktiskt alla hörn (vinkeln mellan filens
  `t` och den per triangel deriverade `+dp/du`: median 1,8°/2,3°/1,8°
  och 99:e percentil 13,8°/17,1°/22,0° för Avokado/Lantern/Tiger —
  skillnaden är smoothning över sömmen, inte riktning).
- Filens bitangent enligt specen, `b = cross(n, t)·w`, pekar längs
  **`+dp/dv` där `det < 0` och `−dp/dv` där `det > 0`** — mätt per
  hörnförekomst (en vertex räknas en gång per triangel den tillhör):
  `+` på 2 043 av 2 043, 15 780 av 15 780 och 81 938 av 82 149 med
  `det < 0`, `−` på 3 av 3, 384 av 384 och 9 av 9 med `det > 0` —
  dvs. `w = −sign(det)`. Per vertex: Lantern har `w = −1` på exakt
  de 104 vertexar som tillhör `det > 0`-trianglarna (384
  hörnförekomster) och på ingen annan (0 av 2 359); Tiger har 43
  sådana (3 på `det > 0`, 42 på `det < 0` — en liten blandad ö),
  Avokado 0. `sign(+det)` summerad per vertex mot filens `w` stämmer
  på 1 av 406, 0 av 4 145 och 42 av 15 133. **Ingen triangel i någon av de tre filerna
  har blandat `w`** (0 av 33 462), för exportören har splittat
  vertexarna vid sömmen — så filens `w` är en funktion av *triangeln*,
  och en per-triangel-derivation kan återge den exakt.
- `(t, +dp/dv, n)` är rätthänt oberoende av `det` (mätt: `(t ×
  dp/dv)·n = +0,111 = n·(e1×e2)` på Lanterns trianglar), så
  `cross(n, t) = +dp/dv` **alltid** — även på en speglad triangel.
  En bas byggd enbart på winding (`b = cross(ng, t)`, Khronos
  referensform) är därför filens ram där `det < 0` och **motsatsen**
  där `det > 0`: den kan inte se speglingen, för den läser varken
  UV-orienteringen eller `w`. Samma gäller Katlas generator
  (`compile.rs:225–232`: `sign = −1 om cross(n,t)·b_uv < 0`, dvs.
  `b = +dp/dv` alltid), som dessutom aggregerar per *vertex* utan att
  splitta vid en sömm — så Katla lyfter inte filens `w` utan sin
  egen. Mätt med referensformeln (`t_ = (dv2·e1 − dv1·e2)/det`, `t = normalize(t_ −
  ng·dot(ng,t_))`, `b = cross(ng, t)`): överens med filens `b` på 2 043
  av 2 043, 15 780 av 15 780 och 82 055 av 82 149 hörnförekomster där
  `det < 0`, och **på 0 av 3, 0 av 384 och 6 av 9** där `det > 0`.
  (De 94 på Tiger där `det < 0` och ändå motsats är hörn där filens
  `t` är smoothad mer än 90° från sin egen triangels — en UV-sömm,
  inte en spegling.) Det är inte en konventionsskillnad — det är
  exakt vad en speglad ö är.

Specen (§3.7.2.1): *"When tangents are not specified, client
implementations SHOULD calculate tangents using default MikkTSpace
algorithms"*, *"Vertices of the same triangle SHOULD have the same
tangent.w value… its tangent space is considered undefined"* och *"The
bitangent vectors MUST be computed by… `cross(normal.xyz, tangent.xyz) *
tangent.w`"*. MikkTSpace kräver **oindexerad** geometri och måste
indexeras om efteråt — en lastningsalgoritm, inte en shader. Khronos
referensshader (`material_info.glsl`), Filament och Cesium gör i stället
en skärmderiverad bas (`dFdx`/`dFdy` av position och uv) när `TANGENT`
saknas; den är per-fragment, följer alltid winding och kan därför inte
se en spegling, men det är vad DamagedHelmet är authorad för (filen
har ingen tangent och Khronos referensbild är renderad med den).
Tre.js valde MikkTSpace (PR #23802) efter samma kvalitetsproblem.
Katla (`katla_app/src/mesh_asset/compile.rs:181–241`) läser `TANGENT`
och genererar med exakt Lengyel-receptet när den saknas, men aggregerar
per *vertex* utan att splittra vid en sömm — det fungerar för
DamagedHelmet (ingen sömm i Katlas pipeline: den genererar om allt) och
är rätt grund för Storm att låna, med skillnaden att Storm behåller
filens egna tangenter.

**Beslut:**

1. **Fem texturer på materialet, som en post: `gfx.Textures`.** `base`,
   `metallic_roughness`, `normal`, `occlusion`, `emissive` (`gfx.Texture`,
   `no_texture()` = saknas), `no_textures()` = alla fem. En textur är
   **bild + sampler + encoding** (landat): bara basen är sRGB, de fyra
   kartorna är linjära — mätt på Lanterns MR-karta: metallic 0,196 läst
   som sRGB blir 0,032 (6× fel), och en platt normal (128,128,255) blir
   (−0,45,−0,45,0,78). Därför delas ett handtag mellan platser som pekar
   på samma *trippel*, inte samma (bild, sampler): ORM i en fil är en
   trippel, och bas + MR i samma bild är två uppladdningar. `emissive`-
   faktorn är steg 2 och blev `[f32; 4]`, inte `core.Color`: styrkan
   (`KHR_materials_emissive_strength`) är specens fjärde värde och hör
   till faktorn — en `core.Color` hade krävt en separat styrka att
   "komma ihåg".
2. **Set 1 har fem bindings (0–4) och skrivs per draw, inte per slot.**
   Forskningens första beslut — ett set per slot med alla fem bindings —
   gäller bara när alla fem kartor är samma bild (ORM-filer där basen
   också ligger där); med bas och MR som olika bilder finns inget enskilt
   handtag som äger setet. Ett `VkDescriptorSet` är en bindning av
   resurser i en draw (Filament: "a descriptor set per draw"), så
   `mesh()` binder set 1 efter `CmdBindPipeline`. Poolen kan inte växa i
   Vulkan, och den ska inte heller uppskattas: `bind` skapar en ny pool
   med dubbla storlek när den tar slut (`Material.pools`, en lista per
   frame), `begin` frigör alla efter fence-väntet och skapar en ny. Inget
   tak, ingen kapacitetsparameter i kontraktet, ingen regel att komma
   ihåg. Fel propagerar (`BeginResult`, inte ett svalt `VkResult`).
   Slot 0 (vit) är identiteten för MR (faktor × 1), occlusion (1) och
   emissive; normalens "saknas" är den **platta** normalen (128,128,255),
   en egen post i `Material` utanför tabellen (inget handtag namnger
   den, och tabellens slot 1 ska vara första lediga). Metal binder fem
   `setFragmentTexture`/`setFragmentSampler` vid 4..8 / 2..6 per draw —
   redan per draw, inget pool-begrepp. `gfx.Backend::mesh` tar
   `textures: &Textures`. Shadern deklarerar bara de bindings den läser
   (0 och 1 i steg 1); en layout med fem är ett giltigt superset.
   Vulkan garanterar `maxDescriptorSetSampledImages` ≥ 16, så fem är
   inom garantin.
3. **Push-constants bär bara per-draw-värden; det som är samma för varje
   draw i en frame bor i set 0:s `Light`-uniform.** (Omskrivet
   2026-11-26; det tidigare beslutet, "inga nya fält", mätte rätt och
   drog fel slutsats.) Mätningen då: 60 ord, 0–15 mvp, 16–31 model,
   32–35 base, 36–39 params, 40–42 kamera med **43 som enda lediga
   float**, 44–47 sol, 48–50 solfärg + 51 `diffuse_fill`, 52–55 zenit,
   56–59 horisont — och 240 var taket (fynd 25), så ett fält till var
   omöjligt. Men de sista 16 orden var **per frame**: samma sol och
   himmel för varje draw, skickade i per-draw-minne. Det var grunden
   som inte bar, och inte ett block som var "fullt". Sedan `5361964`:
   `LIGHT_BYTES` 80 → 144 (`light_vp`, `light_dir_c`, `sun`, `sun_color`
   med fill, `zenith`, `horizon`), skrivet av `state.set_sky` — kontraktets
   per-frame-hook, en gång per frame sedan 2026-11-28 (§7). Före hooken
   skrevs den av `shadow.set_light(sky)` från mesh-passet, det enda stället
   som hade himlen varje frame (skuggpasset är valfritt: den första capturen
   utan skuggor var en himmelslös scen). Push är
   **224 byte**: mvp 0–63, model
   64–127, base_color 128–143, params 144–159, camera_pos 160–175,
   emissive_factor 176–191, occlusion 192–207 och motivets siktlinje 208–223 — **32 byte
   luft** under enhetens 256 (fynd 25; 16 under det beprövade 240). Kvar där som tekniskt är per-pass men utan
   hook: kamerans läge och skuggflaggan (`params.w`); de stannar tills
   hooken bär dem med (§7, nästa steg där). LJUSET ÄR PER FRAME SEDAN
   2026-11-28: `set_sky(&Sky)` en gång efter `start_frame → Ready`, skriver
   `r.sky` (en `@c_layout`-post i uniformens egen layout, 36 floats) och
   uniformen i en kopia; skuggpasset och himelpasset läser `r.sky` (de
   binder inte set 0), mesh-passet läser uniformen. `shadow_begin`, `sky`
   och `mesh` bär inte längre honom. `aoStrength` är i pushen sedan steg 3
   (`occlusion.x`; 1.0 i alla elva filer), `normalScale` ryms i `occlusion.y`
   när en fil ber om det; en per-yta-
   uniform (§7) är fortfarande rätt form när de blir fler.
4. **Tangentbas: läs `TANGENT` när filen har den, MikkTSpace annars —
   och shadern räknar `b = cross(n, t)·w`.** (Omskrivet 2026-11-27;
   det tidigare beslutet, "shadern deriverar och `TANGENT` läses inte
   in än", vilade på att ingen fil hade spegglade UV:er, vilket
   mätningen ovan motbevisar.) Fakta: en winding-deriverad bas
   (`b = cross(ng, t)`) är filens ram på alla `det < 0`-hörn och
   **motsatsen på varenda `det > 0`-hörn** (Lanterns speglade del:
   128 trianglar, 104 av 2 463 vertexar = 4,2 % av lyktans kropp) —
   normalmappens G-kanal vänder tecken där, och belysningen på den
   delen blir inverterad, inte lite fel. Filens `w` är `−sign(det)`
   per triangel och exportören har splittat vid sömmen, så en
   lastningsalgoritm som räknar per triangel återger `w` exakt:
   MikkTSpace för en fil utan `TANGENT` (specens SHOULD), filens egna
   för en med (Katlas recept, `compile.rs:181–241`, är referensen för
   Lengyel-steget — med skillnaden att Storm splittar vid en sömm
   istället för att aggregera per vertex).
   **Shaderns form är densamma i båda fallen** — tolv rader GLSL
   och Metal, `t = normalize(in_t − n·dot(n, in_t))`, `b = cross(n, t)
   * w` — och inget i den vet var `t` och `w` kom ifrån. Det gör
   frågan "derivera eller läsa" till en fråga om *vilket vertexattribut
   som matas in*, inte om två shaderformer. Kostnaden är det
   **fjärde vertexattributet** (`TANGENT`, 4 floats: `gfx.Vertex` 8 →
   12 floats, 32 → 48 byte) genom `vertex_input()` → `interleave` →
   båda shaders. Det blir 3e, i tre steg: (a) `gfx.Vertex` får
   `tx ty tz tw` och båda backenders vertexlayout följer (AE = 0 på
   en scen utan normalmapp: attributet lämnas oanvänt av shadern);
   (b) `storm-gltf` läser `TANGENT` och MikkTSpace-genererar när den
   saknas, med filens `w = −sign(det)` som test på Lantern
   (384 hörn, exakt de på `det > 0`); (c) shadern läser normalmappen
**Landat i 3e, steg (a) (2026-11-27):** `gfx.Vertex` är 12 floats
   (`tx ty tz tw` efter `u v`; `VERTEX_FLOATS = 12`, `VERTEX_BYTES = 48`),
   offsets ägda på ett ställe i `storm-gfx`. En triangel som byggs med
   `push_triangle` härleder sin ram ur uv-jacobianen (Lengyel: `t = dp/du`
   ortogonaliserad mot facenormalen, `w = −sign(det)`), och när determinanten
   är 0 (`gfx.vertex(…)`, en ytplan utan uv) står `gfx.normal_tangent(n)`
   (Frisvad) för ramen — ingenstans finns ett `(1,0,0,1)`-standardvärde kvar.
   `storm-gltf` läser filens `TANGENT` när den finns (`with_tangent`) och
   `nodes.bake` transformerar den med matrisens linjära del, renormaliserad.
   `storm-vulkan` deklarerar fyra attribut ur posten (`records.vertex_attributes()`,
   inte en siffra) och `mesh.vert` tar `location = 3` utan att läsa den;
   `storm-metal` har `[[attribute(3)]]` på samma sätt. Kontraktet har nu en
   enda läsare och en enda skrivare av formatet — `gfx.vertex_at`/`put_vertex`
   — och de handskrivna formatläsarna i trädet går
   genom dem (mätt 2026-11-28 med `grep -l vertex_at\|put_vertex`: i källan
   `gltf.nodes.bake`, `scene.skinning.deform` och `vulkan.pipeline.ddr`; vid
   tillfället också `particles.ddr`, `model_rig.ddr`, `app_frame.ddr`:s slab,
   `scene.bind_skin` och rävens söm, som följde med spelet till
   Blomsterskogen, `849d2da`, eller slutade läsa formatet). Bevis: 0 ändrade pixlar på åtta captures (spel, studio, Fox,
   Box, utan efterbehandling, utan skuggor, FoxFixed, `--texture`), räknade
   i Python, inte med `magick`-AE. `INITIAL_VERTEX_BYTES` är 6 MiB
   (5 898 240 byte för en full nivå av 480 sfärer × 48 byte × 2 × 128;
   budgeten läses av testet från kontraktet, inte som en siffra). Bygge
   9,7 s; tester 359 egna.
   **Landat i 3e, MikkTSpace för en fil utan `TANGENT` (2026-11-28):**
   `storm-gfx/src/tangents.ddr`, `mikk_tangents(positions, normals, uvs,
   indices, vertex_count) -> []f32` — fyra floats per *filvertex*, samma
   form som filens accessor, så `interleave` har **en** väg: `tangents_of`
   (filens om de finns, annars MikkTSpaces) och en enda gren på `len > 0`.
   Algoritmen är mikktspace.c's: hörn svetsas på (position, normal, uv)
   som bitmönster, varje triangels UV-jacobian (eq 18/19, tecken av
   orienteringen), grupper enligt de fyra reglerna (svetsad kant + samma
   orientering), vinkelviktad summa mot vertexnormalen, `w` negerad för
   glTF. Vinkeln är `atan2(|v1×v2|, v1·v2)` — samma tal som `acos` utan
   dess clamp vid avrundning (`std.math` har ingen `acos`). En fil utan
   NORMAL eller TEXCOORD_0 ger en tom tabell och `interleave` går till
   `push_triangle` som förut (Fox.glb är en sådan: en läsning förbi en
   kort slice är en tyst död, status 103). Bygge +111 ms, +32 funktioner
   (7 773 → 7 884 ms). Bevis, Dunder mot en Python-transkription av
   samma algoritm, per vertex: DamagedHelmet 14 544/14 544 `w`, maxvinkel
   0,03° (f32 mot f64); Lantern 926/926; FoxBlender 1 728/1 728; Avokado
   404/406 (de två är nålspetsen, där referensen själv ger två ramar åt en
   vertex — hörn i grupper med båda orienteringarna, sista skrivningen
   vinner, och mikktspace.c tiger om ordningen). Captures: Lantern och
   FoxBlender (har `TANGENT`) AE 0 mot HEAD; DamagedHelmet 4 166 px av
   1 024 000 (0,41 %), alla inom hjälmen (bbox x 452–828, y 98–536) —
   normalmappens belysning i MikkTSpaces ram i stället för per-triangel-
   ramen, som skiljer > 5° på 14,8 % av Helmets hörn (mätt före
   implementationen). Sju tester i `storm-gfx/tests/tangents.ddr`: kvadrat,
   spegling, vinkelviktad blandning, 4-regeln, degenererad triangel,
   svetsning, tom tabell utan normal/uv; ett i `storm-gltf` för kopplingen.
   **En grund som var fel och rättades innan landning:** svetsningen sorterade
   på en hash av bitarna och grupperade på bitarna — och `sort_by` lägger
   *inte* lika hash-nycklar med olika bitar i någon ordning som håller lika
   bitar intill varandra; tre hörn med hash 0 kom som (A, B, A) och
   grupperingen svetsade ingenting. Sorteringen är på bitarna själva
   (lexikografiskt), hashen finns inte längre: det enda som garanterar att
   varje svetsgrupp ligger samlad.

**Research inför 3e (b) och (c) (2026-11-27).** Fyra frågor ställdes till
koden, till filerna och till andra motorer; det första svaret ändrar vad
(b) är.

1. *Vad kostar det att föra tangenten genom leden?* Fyra rader. Filament
   skinar tangenten med **samma kofaktormatris som normalen**
   (`shaders/src/surface_getters.vs`, `skinNormalTangent`:
   `t = Σ wᵢ · mulBoneNormal(t, idsᵢ)`, där `mulBoneNormal` är
   `normalize(cof · v)` — kofaktorn av jointens linjära del; PR #4939 gjorde
   leden till en matris från en kvaternion just för att skevheten ska
   följa med normalen). Storms `skinning.deform` räknar redan de tre
   kolumnerna `co`, `cross(c, a)` och `cross(a, b)` för normalen; tangenten
   är samma viktning av `(tx, ty, tz)`, renormaliserad, med `w` oförändrad.
   Det är alltså **inte en egen timme** — det är fyra rader i en funktion
   som redan har allt. `w` är en handedness och ingen riktning: den roteras
   inte.
2. *Vad ger MikkTSpace för `w`, och stämmer det med Storms `−sign(det)`?*
   Ja, efter en teckenvändning. MikkTSpace returnerar
   `fSign = bIsOrientationPreserving ? 1 : −1` med
   `bitangent = fSign · cross(vN, tangent)` — det är MikkTSpaces egen
   readme (citerad hel i FlaxEngine `6f16195b`). För glTF ska det negeras:
   `mikktspace-wasm`:s readme säger *"you will want to flip the sign of the
   tangents (`tangent.w *= -1`) before storing them in the glTF file"*, och
   three.js `computeMikkTSpaceTangents(geometry, MikkTSpace, negateSign =
   true)` negerar som standard — donmccurdy bekräftar i three.js #25263 att
   *"the tangent inversion is correct"* för glTF. Storms befintliga
   `w = −sign(det)` i `gfx.triangle_tangent` är därför *samma konvention*,
   och det är den som mäts på filerna nedan. En implementation som glömmer
   tecknet får en normalmapp som är inverterad på **varje** yta, inte bara
   på de speglade — och det är ett test värt att pinnna: Lanterns 384 hörn.
3. *Är `w = −sign(det)` filens regel eller exportörens?* Exportörens — och
   den håller på 99,9 %. Ommätt på elfil med två läsare (en per triangel i
   f64, en per hörnförekomst med `struct.unpack('<f')`; enligt överens på
   vartenda tal sedan den andra rättats från `'<d'`):

   | fil | `det > 0` | `det < 0` | `det = 0` | hörn `w ≠ −sign(det)` |
   |---|---|---|---|---|
   | Avokado | 1 | 681 | 0 | 3 |
   | Lantern | 128 | 5 264 | 2 | 0 |
   | Tiger | 3 | 27 383 | 0 | 48 |
   | DamagedHelmet (inget `TANGENT`) | 7 783 | 7 659 | 10 | — |

   De tre avvikelserna är varsin sak och ingen är en spegling. Avokado
   triangel 550 har **geometrisk area 7,4·10⁻⁸** (en spets på avokadons
   svarta prick) med `det = +1,3·10⁻⁵` och filens `w = +1`, men filens
   `b = cross(n, t)·w` pekar **med** `+dp/dv` där (`−0,0000`): filen är
   *internt konsistent* och det är bara regeln som inte håller på en
   nålspets. Lanterns två `det = 0` är tre hörn på **samma punkt**
   (stroppens topp, p = (0, 2,1653, 0), area 10⁻¹²) — inget att härleda.
   Tigers 48 hörn (triangel 308, 622, …) är en **skarp kant**, där de tre
   hörnens normaler pekar åt olika håll (n₀ = (0,67, 0,66, 0,34),
   n₁ = (−0,70, −0,04, 0,71)) och exportörens smoothade tangent vänder —
   en UV-söm, inte en spegling. **Slutsatsen för shadern är densamma i
   alla tre fallen:** `b = cross(n, t)·w` med filens `w` är specens
   MUST-form och fungerar, för den läser `w` och aldrig `det`. Regeln
   `−sign(det)` hör hemma i *genereringen* (MikkTSpace-steg (b) och
   `triangle_tangent`), aldrig i shadern.

   En fjärde mätning väcker en fråga men kräver inget svar: **Fox har
   `det > 0` på 576 av 576 trianglar** (FoxBlender och FoxFixed likadant) —
   hela kroppen är UV-mappad med omvänd orientering mot Khronos övriga
   modeller. Ingen av dem har normalmapp, så ingen pixel hänger på det
   idag; men en framtida normalmapp för Fox måste bakas med filens UV
   rakt av, och `triangle_tangent` ger då `w = −1` på vartenda hörn —
   vilket är rätt om bakaren gjorde det.

4. *Vad är kvar i kedjan när (b) är fyra rader?* Bara shadern — och det är
   mätt, inte antaget. *(Mätningen nedan är från före (c); luckan den beskriver
   stängdes när (c) landade — `mesh.frag` deklarerar `binding = 2` och
   `storm.metal` `texture(6)`/`sampler(4)`, mätt 2026-11-29. Texten står kvar
   som beviset för varför shaderns form är tolv rader och inget mer.)*
   Dunder-sidan är klar: `storm-vulkan`:s
   `texture.ddr` skriver **fem** deskriptorer till set 1 per draw
   (`for b in 0..BINDINGS`, `ids` i bindingsordning) och ger `binding = 2`
   den **platta normalen** `(127,127,255)` när kartan saknas
   (`NORMAL_BINDING`, `live(…)`); `storm-metal`:s `metal.ddr:500` binder
   samma fem ids till `texture(4..8)` (normal på 6) med samplers på
   `2..6` (normal på 4). Det är shaderna som har luckan: `mesh.frag`
   deklarerar set 1 `binding = 0, 1, 3, 4` och **inte 2**; `storm.metal`
   deklarerar `texture(4, 5, 8, 7)` och **inte 6**, `sampler(2, 3, 6, 5)`
   och **inte 4**. `gfx.Textures.normal` går genom kedjan sedan 3d steg 1,
   och `mesh.vert` (`location = 3`) och `storm.metal` (`[[attribute(3)]]`)
   tar emot tangenten utan att läsa den. Steg (c) är därför: deklarera
   luckan (`layout(set = 1, binding = 2) uniform sampler2D normal_texture`
   / `texture2d<float> normal_texture [[texture(6)]]`,
   `sampler normal_sampler [[sampler(4)]]`) och tolv rader i varje
   shader: `t = normalize(in_t − n·dot(n, in_t))`, `b = cross(n, t) · w`,
   `n = normalize(t·nt.x + b·nt.y + n·nt.z)` med `nt = kartan · 2 − 1`
   (OpenGL-konvention, +Y upp — båda Katla-kartorna har medel
   (127,127,255) = platt +Z). Det är Filaments form
   (`surface_shading_parameters.fs`: `b = cross(n, t) * sign(w)`,
   `shading_tangentToWorld = mat3(t, b, n)`) och Khronos referensshaders
   och Cesiums. MikkTSpaces readme vill att `t`, `b`, `n` **inte**
   normaliseras efter interpolation i vertex-shadern (*"the most efficient
   transformation … using the unnormalized interpolated tangent,
   bitangent and vertex normal"*); Filament normaliserar `n` före
   `mat3` men varken `t` eller `b`, och det är den formen som väljs.
   **En konsekvens för beviset:** utan `TANGENT` får filen Frisvads ram
   (`gfx.normal_tangent`) och en normalmapp utan genererade tangenter
   avbildas i ett basrum som inte är kartans — så DamagedHelmet (har
   normalmapp, saknar `TANGENT`) är **inte** ett bevis för (c) förrän
   (b):s MikkTSpace har landat. Beviset för (c) är Lantern och Avokado
   (båda har `TANGENT`; Tiger vägras av läsaren, se 3c, och DamagedHelmet
   väntar på MikkTSpace).

**Kvar i 3e efter landade (b) och (c):** inget av MikkTSpace — det landade
2026-11-28 (`gfx.tangents.ddr`, bevis ovan under 3e). `gfx.normal_tangent` (Frisvads axel, ur normalen
ensam) står kvar som ramen för en hörn utan användbar uv-triangel
(`push_triangle`); en fil utan `TANGENT` går genom `mikk_tangents`
(`dce9700`, anropat från `gltf.ddr`).

5. **Occlusion påverkar bara indirekt ljus**, som specen säger: `ao` skalas
   med `strength` och multiplicerar `diffuse_ambient` och
   `specular_ambient`, inte `direct`. Shaderns befintliga
   `ambient_occlusion = mix(0.55, 1.0, shadow)` (`mesh.frag:153`) är
   skuggans kontaktmörkning och lämnas ifred; de två multipliceras.
6. **Ordningen inom 3d är MR → emissive → occlusion → normal**, efter
   vad filerna ber om och vad som är billigast att bevisa: MR är två
   kanaler och en capture på Avokado (matt metall → dielektrisk frukt),
   emissive är svart-utöver-ljus (Lantern), occlusion är en multiplication
   (DamagedHelmet, när JPEG finns), normal är tolv rader plus beslut 4.
   Varje steg: `AE = 0` på Box/Fox/spelscenen (inga av de fyra — inget
   ändras), och en capture på filen som har kartan.
7. **`storm-gltf` läser varje texturplats som en `TextureInfo`** (bild,
   sampler, −1 = saknas), samma `textures[i].source → images[source]`-väg
   som basen, `Err` på ett ogiltigt index eller en textur utan `source`.
   Landat för bas, MR (steg 1) och emissive (steg 2); normal och occlusion
   samma form.
   `emissiveFactor` läses som `[f32; 4]` i steg 2 (landat: tre
   komponenter, `.w` = `KHR_materials_emissive_strength`, 1.0 som
   default; fyra komponenter vägras). Appens
   `upload_model_textures` delar upp arbetet efter vem som behöver
   backenden: `upload_or_refused` (icke-generisk) avgör och avkodar, och
   det enda `window.upload_texture`-anropet står inline i den generiska
   funktionen — en generisk funktion som bara vidarebefordrar till en
   annan generisk över samma `B` kostar 1,8 s byggtid (dogfood 89). En
   vägran namnger del och roll: "part helmet: metallic-roughness map
   names image 1 which does not exist".

**Vad som mättes och inte gissades (2026-11-25):** vilka av de elva
filerna som har de fyra kartorna (chunk-läsare i Python över GLB-JSON
och IHDR/SOF), kanalmedelvärden i MR-kartorna (Pillow: avokado
(0,219,0), lantern (0,156,50)), push-constant-ordningen i
`vulkan.ddr:mesh_pass` (60 ord, 43 ledig), set 1:s bindningstal
(`bindingCount = 1`), `TANGENT` i fyra av elva filer och i **ingen** rad
Storm, sRGB-fel på en linjär karta (metallic 0,196 → 0,032; platt normal
→ (−0,45,−0,45,0,78)), och en `@c_layout`-post inuti en fast array av
poster i en annan (mätt i `/tmp`: 48 byte per `Slot`, stride 48, 64
slots = 3 072 byte — den gamla kommentaren "E5003" var från en äldre
kompilator). Spec-citaten är ur §3.9.2–3.9.3; occlusion-regeln ur Khronos
glTF#1982; MikkTSpace-kravet ur MikkTSpace:s egen readme och three.js
PR #23802.

**Landat i 3d, steg 1 (2026-11-25):** kedjan genom kontrakt (`gfx.Textures`,
`gfx.Encoding`, `mesh(&Textures)`, `upload_texture(…, encoding)`), scen
(`Material.textures`), båda backendar, shaders (GLSL och Metal: binding 1 =
MR, `metallic = params.x × B`, `roughness = params.y × G`, clamp),
glTF-läsare, app och inspelartest. Bevis: Avokado är en ogenomskinlig
frukt (före: grönt glas). Captures mot en baslinje byggd från `3c2ed7c`
i en ren worktree med samma kompilator (den första "baslinjen" var en
capture från en äldre binär — Fox skilde sig 2 328 px tills båda byggdes
om; skillen: mtime på binären mot källan): AE = 0 på spelscenen,
`--studio`, Box.glb och Fox.glb (ingen MR-karta, oförändrade — vit
fallback × faktor = faktor), 8 009 px på Avokado (bbox 533–745 ×
423–717: bara modellen), 2 026 px på Lantern (metallens roughness;
emissive är steg 2). Bygge 18,4 s; tester gröna: rot 65 `N passed` (63 egna + Skrifts 2),
storm-vulkan 20, storm-gltf 14.

**Landat i 3d, steg 2 (2026-11-26, `5361964`):** `gfx.Backend::mesh` tar
`emissive: &[f32; 4]` (rgb = `emissiveFactor`, w =
`KHR_materials_emissive_strength`), `scene.Material` bär den och
`emissive_mapped(surface, factor)` sätter den; storm-gltf läser
`emissiveTexture` (sRGB), `emissiveFactor` (3 komponenter, default noll;
fyra vägras) och strength (default 1,0). Shadern adderar
`texel(emissive) * factor.rgb * factor.w` till `albedo * params.z`:
handgjorda ytor är oförändrade (vit fallback × noll). Push-constants
208 byte (192 när emissive landade; occlusion tog de sista 16), `Light`
144 byte (beslut 3). `set_material` på en befintlig
yta kopierade fält för fält och tappade tyst det nya fältet; nu är
hela raden `Pool.insert` (test:
`an_emissive_material_keeps_its_factor_through_set_material`). Bevis mot
worktree-baslinjer av `28665c4`: spelscenen, `--studio`, Box, Fox,
Avokado AE = 0; Lantern skiljer sig i 501 pixlar (räknade i Python; `magick`
säger AE 264 352, som inte är ett pixelantal — dogfood QA 2026-11-26),
alla i lyktans glas, 22×67 px vid (698–719, 471–537), +316 pixlar R>200 —
lyktan är tänd. Bygge 18,3 s; tester: rot 67 egna `@test`, storm-gltf
18, storm-scene 24.

**Landat i 3d, steg 3 (2026-11-27, `4ec8d3a`):** `gfx.Backend::mesh` tar
`occlusion: f32` — `occlusionTexture.strength`, en siffra om materialet
(kontraktet säger vad som är sant, inte hur en backend lägger det i
minnet); varje backend bär den som en egen push-rad `vec4 occlusion`
(y bär `normalTexture.scale` sedan 3e, zw = 0). `scene.Material` bär
`occlusion: f32`, `occlusion_strength(surface, strength)` sätter den  (samma form som
`emissive_factor`), och
`scene.material`/`emissive_material` börjar på 1,0 — specens default, som
med den vita fallbacken lämnar en yta utan karta orörd. storm-gltf läser
`occlusionTexture` (samma `TextureInfo`-väg: bild, egen sampler, −1 =
saknas; linjärt, för kartan är en mask) och `strength` ur
texture-infot (den är medlem där, inte i materialet), och vägrar en
styrka utanför [0,1] med namn (§3.9.3). Shadern (GLSL och Metal, samma
formel; GLSL läser `vertex_occlusion.x` via `in`, Metal `push.occlusion.x`):
`occluded = 1.0 + strength * (occlusion_texture(uv).r - 1.0)`,
multiplicerad in i `(diffuse_ambient + specular_ambient) * ambient_occlusion`
— bara det indirekta ljuset (beslut 5), `direct`, `fill` och emissivt är
orörda. Det som gav platsen: push-blocket växte med en egen `vec4` från
192 till 208 byte (ord 48–51; `MESH_FLOATS` 48 → 52) i stället för
`camera_pos.w` (ord 43, ledig men kamerans — en materialegenskap i en
kameravektor är två begrepp i ett värde) eller en tolfte positionell
skalär; 208 byte ligger under det beprövade taket på 240 (fynd 25).
Fixture: `tests/fixtures/occluded_triangle.glb` (genererad av
`make_occlusion_fixture.py` bredvid den — en triangel, `occlusionTexture`
med strength 0,6 och egen sampler 9729/33071; talen lästa tillbaka ur
filen med Python). Tester: storm-gltf +3 (kartan och styrkan, Box utan
karta = −1/1,0, strength 1,5 vägras), storm-scene +1 (`set_material`
behåller styrkan, båda konstruktorerna default), rot +1
(`tests/executor.ddr`: inspelaren får kartan och styrkan genom
`record_list`; test-backenden följde kontraktet — och det var *den*
som avslöjade att `dunder check` i ett paket inte når dess svit, se
dogfood 94:s uppföljning). Bevis mot baslinjer från `75ff019` (samma
kompilator, trädet rent): DamagedHelmet 8 765 ändrade pixlar, bbox
x563–715 y558–748 (bara hjälmen), 8 516 mörkare och 217 ljusare på
kanalsumman; spelscenen, `--studio`, Box, Fox, Avokado och Lantern 0
pixlar (ingen occlusion-karta: vit × 1,0). Ingen av de elva filerna sätter
`strength`, så styrkans väg är bevisad av kontrakts- och kedjetesten, och
kartans av pixlarna. Bygge 9,7 s; tester: rot 120 egna `@test`,
storm-gltf 21, storm-scene 26.

**Landat i 3e, steg (b) och (c) (2026-11-27):** `skinning.deform` väger
tangentens `(tx, ty, tz)` med normalens tre kofaktorkolumner, renormaliserar
och låter `w` passera (Filaments `skinNormalTangent`); testet mäter en
tangent på 45° mot leden: `(0.4472136, 0.8944272, 0)`, `tw = 1.0`. Kontraktet
får `normal_scale: f32` på `mesh()` (`occlusion.y` i push-blocket, 224 byte
oförändrat), `scene.Material` bär den, storm-gltf läser `normalTexture`
och `scale` — **`scale` får sin egen regel, `nonnegative_scalar`: specen
säger `>= 0.0`, inte `[0, 1]`** (det är `occlusionTexture.strength`; en
`unit_scalar` här vägrade en giltig fil med `scale = 2`). `storm-assets` laddar
kartan linjärt i sjätte sloten, båda backender härleder `scale = 0` för en
yta utan karta (`texture.live`), och shaderna (Vulkan och Metal) bygger
`t = normalize(world_tangent − n·dot(n, world_tangent))`, `b = cross(n, t)·w`
och `n = normalize(t·nt.x + b·nt.y + n·nt.z)`. Två shader-fynd på vägen,
båda mätta: **tangenten transformeras som en riktning** (modellmatrisens
linjära del — invers-transposen, som normalen får, vrider den fel), och
**`t` måste normaliseras i fragmentet**: `--glb`-laddaren skalar Khronos
0.063-enheter ×10, och en `t` av längd 10 förstärker kartans xy 10× (27°
fel, svarta band över Avokadon; mean|Δ| 86 → 6.3 av fixen). Skuggbiaset tar
den **geometriska** normalen (`shadow_factor(world_position, n_geo, …)`,
Filaments princip) — kartan får inte flytta en yta in i sin egen skugga;
Lanterns skugg-acne försvann (5 696 → 3 189 px före normaliseringen).
Bevis enligt regel 6: Box **0**, Fox **0**, spelscenen **0** pixlar (ytor
utan karta, AE = 0); Lantern 12 150 px och Avokado 62 720 px, mean|Δ| 6,0
och 6.3 — bucklor i skalet och kärnan, godkända i parbild. Tester: sex
nya (skinning: en roterande led för tangenten, `w` behållen; gltf-läsaren
fyra — `scale` 0.5 når `Part`, 2.0 läses, −0.5 vägras, Avokados `index
2`/`scale 1.0`; kontraktet ett: `normal_scale` når backenden genom
`mesh()`), alla bevisade röda när deras länk bryts. Bygge 6,7 s; tester: rot
50 egna, storm-gltf 27, storm-scene 27, storm-render 11, storm-assets 1.

**Kvar i 3d efter besluten:** `texCoord` ≠ 0 (ingen fil använder det; beslut 1
i 3c:s research gäller: Storm läser `TEXCOORD_0`). MikkTSpace för en fil utan
`TANGENT` är landat (3e, 2026-11-28).

## 0e. Klart: grafen som styr, editorn, spelloopen, glTF-laddning, ECS-frågor

Render-grafen äger ordningen (`PassKind`, `Compiled.steps`), skuggpasset är
ett pass bland de andra och huvudpasset öppnas lat; `storm-editor` listar
ECS:et, väljer och skriver material/transform via reglage; studions
provsamlarobjekt (`storm-studio/game.ddr`, åtta i en ring, poängen i HUD:en)
plockas genom `is_orb`; `--glb` laddar en modell in i studion (på pallen,
skalad så den fyller vyn, `studio.fit_scale`), och parsern läser riktiga
filer (fynd 59); ECS:t har frågor (`join2`/`join3` med dense-index;
`scene.Graph.drawables` och orbsystemen använder dem). Repots regler står i
`AGENTS.md`. Texturerna är avsnitt 3 (landat), glTF-scenerna §4 och
byggtiden avsnittet ovan.

## 0f. Klart: gränssnittet och Metal

`storm-gfx` är kontraktet: `Frame`, `Input` med `Key`, `Sky`, `trait Backend`
med `Result` för anrop som kan fallera, och geometrihjälparna som äger
vertexformatet. `storm-render` kör rendergrafen genom `B: gfx.Backend`.
Paketets moduler `editor`, `game` och `gallery` äger panelerna, studions interaktion och materialstudien.
`src/main.ddr` väljer backend för fönster och bildexport.
`storm-input` tar ett `Input`-värde och importerar ingen backend.
`storm-metal` är den andra implementationen: AppKit-fönster och `CAMetalLayer`
genom Objective-C:s runtingen, med upplägg och beslut i design.md §5c.

Den signerade macOS-appen har provats på Apple M5, med objektval, materialändringar, fokusläge och panelväxling i ett 720 punkter brett fönster. Metals självtest läser både pixlar och indata. På Mikparchy har samma scen renderats med Vulkan på Intel Iris Plus.

Kvar efter 0f, i den ordning värde:

- **Muslook med en hand.** `storm-metal` vänder AppKit:s `deltaY` (positiv
  uppåt) till Storms y-nedåt. Riktningen är resonerad, inte mätt: AppKit
  räknar ett drags delta ur verkliga musrörelser, så self-testet kan
  syntetisera klick men inte drag. Den första människan som drar med höger
  knapp i fönstret bekräftar eller vänder ett tecken i
  `appkit.ddr` (`on_pointer`).
- **`tools/selectors.ddr`.** Kontrollen av Metal-selektorer mot SDK:s
  rubriker är i dag ett skript utanför repot (dogfood.md *Grafikobservationer
  på macOS*). Som Dunder-program i `tools/`, kört när `storm-metal` rörs, gör
  den samma sak för nästa person. Fortfarande öppet 2026-11-28: `tools/` har
  `bench-frame`, `build-time`, `check`, `shaders` och `vk`, inget för rubriker.
- **`storm-gfx`-exempel.** `examples/` visar ECS, glTF och text utan fönster
  (bara `scene.ddr`, 2026-11-28);
  ett minimalt "öppna ett fönster och rita en fyrkant" mot kontraktet är det
  som låter nästa backend börja på fem rader.

## 4. glTF-scener

Studion och Blomsterskogen läser den aktiva glTF-scenen med nodtransformer, triangelprimitiver, PBR-material och bildtexturer (`baseColorTexture`, 3c). **Skelett läses sedan `b5bce9b` (2026-11-27)** — `gltf.skin_bindings` (`skins`, `JOINTS_0`/`WEIGHTS_0` som `core.Influence`) och `storm-scene` `bind_skin` + `skinning.deform` i båda pass — men bara av Blomsterskogen (`src/art_asset.ddr:37`, `woodland.ddr:165`, via git-rev `46a5c93`): inget program i Storm-repot anropar dem och inget test i `storm-gltf` täcker `skin_bindings`. De är publik kontrakt för ett nedströmsprojekt och får inte raderas som "döda" (fynd 64: `W1003` ser bara privata funktioner, och en `pub fn` utan anropare i trädet varnar aldrig). Importerade animationsspår läses sedan 2026-11-28 (`animations.ddr`, se "Landat 2026-11-28 (uppgift 3, steg i + iii)" nedan). Blomsterskogens rävrörelser är egenbyggda spår i scengrafens leder (`storm-scene` `animation.ddr`: `Clip`, `sample`, `mix`, `solve_two_bone`), inte importerade: `vallmo.glb` har **0** animationer (mätt), så spelet behöver dem inte idag — det är Katlas `Fox.glb` som visar vad en export faktiskt innehåller.

**Research: importerade animationer (2026-11-28).** Fyra frågor ställdes till filerna, till specen och till Filament och Bevy. Tre mätningar gjordes i Python (`~/tmp-emis/fox_*_probe.py`, scratch — en mätning vid ett tillfälle, inte ett verktyg): Euler round-trip, fel för tre interpolationsvägar, och slerp→Euler.

*Vad filen innehåller, mätt* (Katla `Fox.glb`, 26 noder, 1 skin med 24 leder): **tre klipp — `Survey` (3,42 s, 83 nycklar per spår), `Walk` (0,71 s, 18), `Run` (1,16 s, 25) — var och ett med 21 kanaler: 20 `rotation` + 1 `translation` (roten); `scale` och `weights` förekommer aldrig.** Alla samplers är `LINEAR` på **24 nycklar/s**; inget `STEP` eller `CUBICSPLINE`. Rotation är quaternion (specen §3: XYZW, enhet); ingen nod har `matrix` i stället för TRS. Ledernas vila är roterad (`b_Hip_01` vila `q = (0,128, −0,695, −0,128, 0,695)`, `b_Root_00` = −90° om x), så ett spår är en **absolut** lokal rotation, inte en delta mot vilan (§3.7.3: kanalen ersätter egenskapen). FoxFixed, FoxBlender och alla tolv fixturer i `storm-gltf/tests/fixtures` har **0** animationer — repot har ingen fixture med en animation.

1. **Storms Euler-ram bär filens quaternioner exakt — mätt.** `scene.LocalTransform` är `(rotation_x, rotation_y, rotation_z)` och `matrix_for` bygger `Ry·Rx·Rz`. Var och en av filens **2 520** rotationsnycklar dekomponerades med samma ordning (`pitch = asin(−m₂₁)`, `yaw = atan2(m₂₀, m₂₂)`, `roll = atan2(m₀₁, m₁₁)`), byggdes tillbaka och vinkeln mellan matriserna mättes: **störst fel 0,0000°**, **0** nycklar inom 1° från gimbal lock (`|pitch| = 90°`), största `|pitch|` **27,3°** (Survey), 5,5° (Walk), 27,2° (Run). Det är ett faktum om *den här* filen, inte om formatet: en led som passerar ±90° i pitch (gimbal lock — yaw och roll hänger ihop) eller ett varv mellan två nycklar kan Euler inte bära, och det är grunden till beslut 2:s vägran. Indexläggning, bekräftad 2026-11-28 mot `matrix_for` (rad 184–188; kolumnmajor `m[16]` med `M[row][col] = m[col·4 + row]`): `m₂₁ = m[9] = −sin(pitch)`, `m₂₀ = m[8]`, `m₂₂ = m[10]`, `m₀₁ = m[1]`, `m₁₁ = m[5]` — dvs `pitch = asin(−m[9])`, `yaw = atan2(m[8], m[10])`, `roll = atan2(m[1], m[5])`. **Ombekräftat mot filen med den formeln:** alla **2 520** rotationsnycklar i `Fox.glb` dekomponerade och byggda tillbaka med `matrix_for`:s aritmetik — största elementfel **8,9·10⁻¹⁶**, 0 nycklar vid gimbal lock, största `|pitch|` 27,3° (Survey), 5,5° (Walk), 27,2° (Run) (`~/tmp-emis/anim/fox_euler.py`, scratch). `asin` finns inte i `std.math` och skrivs `atan2(x, sqrt(1 − x²))` (mätt lika). **En varning från samma timme, för den som skriver steg (ii):** en avskrift av formlen med indexen `m[2]`/`m[4]` (transponeringen av `m[8]`/`m[1]`) gav största elementfel 2,000 mot samma nycklar och lästes först som att forskningens formel var fel — avskriften var fel. Skriv indexen från `matrix_for`:s rader, och mät mot filens nycklar innan slerp-spåret bygger på dem.

2. **Beslut: Euler stannar i `LocalTransform`; läsaren slerp:ar i kvaternion och dekomponerar per frame — och vägrar det Euler inte kan bära, med namn.** Oföränderligt: filens tal, specens slerp, att kanalen ersätter egenskapen, och att `scene.Graph` redan har `set_angles`/`set_position` och `animation.sample`/`mix`/`apply` över `Pose`. Val: var kvaternionen blir Euler. (a) *Quaternion i `LocalTransform`* (Filaments `TrsTransformManager`, Bevys `Transform.rotation: Quat`): rätt för en generisk motor, men den rör `matrix_for`, `animation.ddr`, `storm-editor/commands.ddr` och blomsterskogens 819 rader procedurell animering som alla läser `rotation.x/y/z` — för en fil vars nycklar Euler bär exakt. (b) *väljs*: `storm-gltf` läser varje rotationspår som **quaternion-nycklar** (`[f32; 4]`, slerp vid sampling), och skrivaren av `Pose` dekomponerar till `(pitch, yaw, roll)` per frame — mätt **0,024°** mot slerp (f32 mot f64, inte formatet). Vägranstexten är formatets: `animation Walk: rotation key 4 of b_Head_05 is 90.0° in pitch, which (pitch, yaw, roll) cannot carry` — kontrollen körs **per nyckel efter dekomponeringen** (`|pitch| ≥ 89,9°`), inte på kvaternionen — **och per segment, i sluten form: mätt 2026-11-28 når slerp-bågen mellan två representerbara nycklar pitch 90,0° i 91 av 99 999 slumpade par, så en vägran per nyckel läcker.** Längs bågen q(u) = cos u·a + sin u·c är sin(pitch) = 2(xw − yz) en sinusoid i 2u, K0 + R·cos(2u − φ), och extremumet står i sluten form (`quat.arc_pitch_extreme`, `900f2ac`: 0 underskattningar mot en 1024-samplingars svepning på 99 997 bågar, störst överskattning 1,1e-6); nästan-parallella nycklar (cos θ > 0,9995, 80 % av Fox.glb) tar ändpunkterna, mätt: bågens interior överstiger ändarna med högst 1,04e-4 i sin(pitch) och nlerp avviker från slerp med 5,1e-7 rad vid tröskeln. Så vägrar `spin()` (nedan) varje segment vid laddning och samplern kan inte fallera. Mot Fox.glb: 0 av 2 460 segment korsar, närmaste 27,23°. Två saker en framtida fil kan begära och som då får sin egen mätning: gimbal-lock-leder (en arm rakt upp — i Fox vilar rotleden `b_Root_00` i exakt pitch −90°, men den har ingen rotationskanal i filen; det är bind-posens fråga, inte spårets) och varv > 180° per nyckelintervall (i Euler följer de en kontinuerligt upplåst vinkel; i kvaternionen är korta vägen alltid rätt — men Euler kan inte *avgöra* vilket som var meant; tre av Fox benspår korsar ±180° i roll, och `to_euler` ger atan2-intervallet — en poserare som *adderar* Euler-vinklar, som blomsterskogen, möter ett språng där).

3. **Bakning är mätt och förkastat: tre interpolationsvägar mot sann slerp, störst fel per fil.** Euler-lerp mellan filens egna nycklar (vad `animation.sample` med `.Linear`/`.Spline` gör med ett rotationspår): **180,0°** — Run har ett par som passerar ±180°, och Euler går då bakvägen; med vinkeln upplåst per spår: **3,30°**. Kvaternion-slerp bakad till 60 Hz och sedan lerp mellan bakade nycklar: **8,14°** (Walk, nyckelpar 22–23: huvudet rör sig **1 482 °/s**, och en halv tick vid den hastigheten är 12°; 2 520 nycklar → 6 440). Slerp per frame: **0,024°** (beslut 2). Så klippmotorn behöver ett **rotationspår som slerp:ar i kvaternion** — `animation.Track` över `[f32; 4]` med slerp i stället för lerp, och `Pose.rotation` skrivs som Euler efteråt. Det är en fjärde spårtyp i `clip()` (`rotation_quat`), inte en ändring av hur `Pose` ser ut; `.Spline` på ett Euler-rotationspår (blomsterskogens egenbyggda klipp) lämnas orört. `STEP` och `CUBICSPLINE` finns inte i filen och vägras med namn tills en fil har dem (`CUBICSPLINE` på rotation är Appendix C:s Hermite på fyra komponenter följt av normalisering — en egen mätning, glTF #1386/#2008). Duration är `max(input.accessor.max)` över samplers; speltickens tid (`play.TICK_RATE`) skalar in i den, samma form som `fox_animation.clips()`.

4. **Nyckel till led: namn, inte index.** En kanal pekar `target.node` (ett index i `nodes`), och `skin_bindings` binder redan lederna **vid namn** (`SkinBinding.joints`, `procedural rig needs named joints`). Samma regel: `storm-gltf` läser `animations[i]` till en spårlista med `target: string` per spår (ledens `name`), och den som poserar letar upp noden i `scene.Graph` vid namn (`g.name(e)`). En kanal mot en namnlös nod vägras med kanalens index. Blomsterskogens `storm_rig`-leder har prefixet som nyckel (`model.attach`), så en importerad spår kan spelas på samma hinge/mount-leder som de procedurella klippen — och `animation.mix` blandar dem som i dag. *Varför det inte är en patch på `skin_bindings`:* den binder *vikter* (vilka leder påverkar en vertex) — geometri; en animation binder *tid* till en leds transform. De möts bara i att båda talar om leder vid namn.

**Landat 2026-11-28 (uppgift 3, steg i + iii): `storm-gltf` läser animationer.** `packages/storm-gltf/src/animations.ddr`: `gltf.animations(doc, j) -> Result<[]Animation, string>` med `Animation { name, duration, tracks }`, `Track { target, path, interpolation, times, values }`, `Path` som enum (`Translation`/`Rotation`/`Scale`) vid JSON-gränsen och `Interpolation` som enum (`Linear`/`Step`/`Cubicspline`). En `Track` bär filens råa nycklar (`times` samt `values` med 3 eller 4 per nyckel) och `segment(time) -> Option<int>` — ingen interpolation, inget beroende på `storm-scene` (riktningen är gltf → fil, scene → graf; en `[]Clip`-signatur hade vänt den). `duration` är `max(input.accessor.max)` över samplers, mätt mot filen. VägransTEXTEN är formatets: namnlös nod (`animation 0 channel 1: targets node 1, which has no name`), `CUBICSPLINE` (tills en fil har det), sampler/accessor/index utanför räckvidd — var och en med index. Fixture: `tests/fixtures/make_animation_fixture.py` skriver `animated_triangle.glb` (tre spår på en namngiven nod: translation LINEAR 3 nycklar, rotation LINEAR 4 nycklar, scale STEP 2 nycklar; duration 3,0) plus två vägransfiler; **BIN-chunken paddas till 4 byte** — läsaren vägrade den första versionen (`invalid GLB container`) och hade rätt (spec 4.4.1). Tester: `tests/animations.ddr`, 5 st (läsning, segment, tom fil, två vägransvägar), 33 i paketet = 33 `@test`. Mätning mot Katla `Fox.glb` med läsaren själv: 3 klipp, Survey 3,4167 s / Walk 0,7083 / Run 1,1583, 21 spår varje (20 rotation + 1 translation), nycklar 1 743 = 83·21 / 378 = 18·21 / 525 = 25·21 — samma tal som researchen, oberoende bekräftade. Byggtid opåverkad (1 705 funktioner före och efter: läsaren nås inte från `main` än).

**Landat 2026-11-28 (uppgift 9): `storm-core` har kvaternioner — grunden under steg (ii).** `packages/storm-core/src/quat.ddr`, nått som `core.quat` (`import core.quat as quat` — ett paketalias är rotmodulen, syskonet importeras själv): `Quat { x, y, z, w }`, `identity`/`make`/`normalize` (en nollkvaternion blir identiteten, aldrig NaN), `dot`, `multiply` (Hamilton: `a·b` roterar först med `b`, sedan med `a`), `from_axis`, `from_euler(pitch, yaw, roll)` och `to_euler(q) -> Vec3` i grafens `Ry·Rx·Rz`-ordning, `pitch_is_representable` (vägrar inom 0,1° från gimbal lock, `|pitch| < 1,5690510`), `slerp` (kortaste bågen, `q` och `−q` samma rotation; nästan-parallella tar en normaliserad lerp) och `rotate`. Formlerna är researchens ovan, med indexen lästa ur `matrix_for`:s egna rader — och det är den avskriften researchen varnade för som hände igen: probens jämförelse indexerade `matrix_for`:s array radvis (`m[r·4+c]`) mot en radvis rotationsmatris och gav störst fel **2,0** med fel tecken på tre element; arrayen är `Rᵀ` radvis (= `R` kolumnvis, vad Vulkan vill ha), så `m[c·4+r] = R[r][c]` och rätt index ger **2,98·10⁻⁷**. Mätning med Dunder mot filen (`~/tmp-emis/quat/probe`, scratch): alla **2 520** rotationsnycklar i `Fox.glb` dekomponerade med `quat.to_euler`, byggda tillbaka med `scene.matrix_for` och jämförda element för element med nyckelns rotationsmatris — störst fel **2,98·10⁻⁷** (ett f32-ulps; Python i f64 på samma formler: 8,9·10⁻¹⁶), 0 nycklar vid gimbal lock, största `|pitch|` 0,4767 rad = 27,3°; slerp till mittiden mellan första och sista nyckeln, max över alla 60 rotationspår, ger `|dot − 1| = 1,19·10⁻⁷` (enhetlig längd). Proven är röd med fel tecken i `yaw` (störst fel 2,0), grön med rätt. Tester: `tests/quat.ddr`, 6 st (axelrotationer → Euler-vinkel, `from_euler` mot Shepperd-talen och tillbaka, en Fox-nyckel, multiplikationsordning på två vektorer som skiljer den, slerp:s båge och ändpunkter och `−q`, nollkvaternion och gimbal-vägran), 15 i paketet = 15 `@test`; fyra av sex faller när `roll`-indexen avskrivs med `y` i stället för `z`. Byggtid opåverkad (9,0 s; `quat` nås inte från `main` än). Namnbindingen och glTF→Spin-översättningen är kvar, se nästa rad.
**Landat 2026-11-28 (uppgift 3, steg ii): `storm-scene` har samplern — `Spin`.** `packages/storm-scene/src/animation.ddr`: `Spin { target, times, keys }` med `[][f32; 4]`-nycklar, `spin(target, times, keys) -> Result<Spin, string>` och `sample_spin(s, time, playback, duration) -> Vec3`. Det är **inte** en fjärde spårtyp i `clip()`, som punkten ovan först skrev: ett importerat klipp har 21 spår mot 21 noder (beslut 4: leden vid namn), ett `Clip` är en nods tre kanaler — två former, och `Spin` är sitt eget spår. `spin()` vägrar vid laddning, med namn: tom eller olika längd (`rotation track needs as many times as keys, and at least one`), ej växande tid, ej ändlig/negativ tid, nyckel som inte är enhetskvaternion, **nyckel vid gimbal lock** (`rotation key 0 is -90° in pitch, which (pitch, yaw, roll) cannot carry`) och **segment vars båge passerar gränsen** (`rotation segment 0 passes 90° in pitch, …`), båda enligt beslut 2. `sample_spin` gör en binärsökning, en slerp och en `to_euler` per frame och tar klippets `duration` för sömmen med samma regel som `track()` (`duration − last + first`), så ett importerat spår och ett egenbyggt loopar i takt; wrappningen över duration är klippets, som i `sample()`. Interpolation finns inte som parameter: LINEAR är det enda samplern läser, och `STEP`/`CUBICSPLINE` på rotation vägras där `storm-gltf`-spåret översätts. Tester: `tests/animation.ddr`, 2 st — vägranarna (per nyckel med filens egen `b_Root_00`-nyckel `(−0,707108, 0, 0, 0,707105)`, per segment med ett par vars ändar är 20,5°/9,2° och bågen 90,0°, varje formatvägran) och samplingen (yaw 0°→90°→60° i sju punkter där slerp på en axel är vinkeln själv, sömmen i fyra, Clamp, icke-ändlig tid, en nyckel) — 28 i paketet = 28 `@test`; alla tre vägransgrenar röda när de bryts. Två lärdomar ur testet: ett par 0,06° från marginalen accepteras av design (gränsen är 0,1°), och ett första utkast skrev −90° på `y` (yaw) och accepterades — rätt beteende, fel test; x är pitch-komponenten. Byggtid 8 987 ms (1 710 funktioner). **Landat 2026-11-29 (uppgift 3, steg ii a+b): översättningen och namnbindingen.** Två delar. (a) `storm-scene`: `Graph::find(name) -> Option<Entity>` (en scan över `names`-poolen — hör hemma vid laddning, aldrig per frame) och `BoundSpin`, en `Spin` vars target är *löst* till en `Entity` en gång: `animation.bind(spin, &graph) -> Result<BoundSpin, string>` vägrar med namnet (`spinner: no node by that name to pose`), `BoundSpin::pose(&mut graph, time, playback, duration) -> bool` skriver spårets Euler-vinklar med `set_angles` och ger `false` för en nod som förstörts efter bindningen (annars no-op:ar `set_angles` den — den vaktar med `contains`). (b) `storm-assets`: `spins(&animation, &graph) -> Result<[]BoundSpin, string>` (`import assets.spins as model_spins`), som översätter varje `path = .Rotation`-spår till en `Spin` och binder det; ett `STEP`-rotationspår vägras med klippets och nodens namn (CUBICSPLINE vägras redan av läsaren), translation/scale-spår läses inte (nedan). Det bor i `storm-assets` och inte i appen: det är paketet där glTF och scene möts (`place_model`, `skin_bindings`-konsumenten), och `storm-gltf` importerar inte `storm-scene`. Tester: `storm-scene/tests/animation.ddr` (bind hittar, vägrar okänt namn, poserar 15°/75°/90° om y med samma sample som `sample_spin`, `false` efter destroy — 29 i paketet = 29 `@test`), `storm-assets/tests/suite.ddr` mot `animated_triangle.glb` (filens egna nycklar: 0,5 s = 15°, 2,5 s = 75°, clamp 90°; saknad nod och STEP vägras med namn; clip utan rotationsspår binder inget — 5 = 5 `@test`); varje vägran bevisad röd (exit 104) när kontrollen togs bort. **Mätt mot Fox.glb med Storms egen läsare:** 1 part (`fox1`), 3 klipp (`Survey` 3,42 s, `Walk` 0,71 s, `Run` 1,16 s), 21 spår var — 20 rotation (path 1) mot leder `b_Head_05` … `b_Hip_01`, 1 translation (path 0) mot `b_Hip_01`. **Inget target-namn finns bland part-namnen**, så `spins` på en `place_model`-graf vägrar alla 21 med namn: rotationsspåren binder till *skelettets leder*, och Storm läser ingen ledhierarki från glTF — `skin_bindings` ger (joint-namn, `Influence`-par) per part, ingen scengraf. **Kvar i steg (ii), i ordning:** (c) en ledhierarki i grafen från `skin.joints` med bind-pose-transformen per led (`nodes.transform`-formen, redan i läsaren) — då har `spins` något att binda till för en skinnad modell, och det är först då (a)+(b) syns i appen; translation/scale-spåret är därefter en egen, symmetrisk form (ett Vec3-spår bredvid `Spin`, samma bind/pose) — ett klipp med bara translation binder inget idag, utan fel. Bind-poses med en led i gimbal lock (`b_Root_00`): `set_angles` på en `Pose` med pitch −90° går inte att skriva — det är importens fråga, inte spårets, och får sin egen mätning när ledhierarkin finns.
## 5. Instancing

**Researchad 2026-11-29.** Frågan var vilken backendmetod som bär instancing.
Mätningen svarade på en annan fråga först: vad kostar en draw idag, och vad
skulle en instansväg spara? Siffrorna kommer från en Dunder-probe som bygger
scenen med appens egna anrop (`play.start`, `play_view.build`,
`scene.Graph::drawables`) och räknar som `render.frame.vertex_bytes` räknar.

**Vad en draw kostar idag.** Kontraktets `mesh(vertices, …)` tar hela geometrin
som en `&[]f32`, och båda backends *kopierar* den in i framebufferten per draw:
Vulkan `copy_bytes` till `r.vertex.mapped` + `CmdDraw(vertexCount, 1, 0, 0)`
(`vulkan.ddr` `mesh_pass`), Metal `append_vertices` + `pass.triangles(count)`.
Det är **ej indexerade draws med `instanceCount` hårdkodat till 1**, en
modellmatris per draw i push-constants (`MESH_FLOATS` = 56 → 224 byte, under
240-byte-gränsen men inte med marginal). `Drawable.mesh_index` pekar redan på
ägarens mesh-rad (`share_mesh`), så geometri delas i *scenen* — det som inte
delas är uppladdningen och draw call:en.

**Mätta scener** (per pass = shadow + opaque + glass räknat ×2 per frame):

| Scen | Draw:er | Unika former | Uppladdat/pass | Unikt | Sparat med instancing |
|---|---|---|---|---|---|
| Studio-galleriet | 8 | 8 | 1 111 104 B | 1 111 104 B | 0 % |
| Spelets demobana | 5 | 2 | 157 248 B | 77 760 B | 50 % bytes, 5 → 2 draws |
| Värsta banan (128 sfärer) | 128 | 1 | 2 949 120 B | 23 040 B | **99 % bytes, 128 → 1 draw** |

Demobanans sfär är `gfx.sphere(24, 12)` = 1 584 verticar = 76 032 byte; med
över 32 sfärer byter `play_view.sphere_geometry` till `sphere(16, 6)` = 480
verticar = 23 040 byte. `INITIAL_VERTEX_BYTES` (6 MiB) rymmer värsta banan
(2,95 MB/pass) — den är dimensionerad för dagens per-draw-kopiering, inte för
en instansbuffert.

**Hur andra motorer gör.** Bevy batchar per (mesh, material) och skriver
instanserna som en `MeshInputUniform` per entity till en GPU-buffert, en
indirect draw per batch; objekten måste dela shader och mesh, instansdata är
position/rotation/skala (bevy #89, `batching::gpu_preprocessing`). Godot har
två vägar: automatisk instancing i Forward+ för `MeshInstance3D` med samma
mesh *och* material (opaques/alpha-test; alfa-blendade instanseras aldrig),
och `MultiMesh` — en draw för tusentals, med avståndet att frustum-culling
blir hel-eller-inget och den egna AABB:n måste ges av användaren. Samma
mönster i båda: **en buffert med en instans-record per objekt, en draw per
(mesh, material)-grupp, culling per grupp — aldrig per instans.**

**Beslut.** Tre fakta avgör: (1) samma draw är billig redan vid 128 objekt
(2,95 MB per pass ≈ 5,9 MB per frame att kopiera på CPU:n); (2) när
objekten delar mesh är det enda som skiljer dem modellmatrisen och materialet
— båda ryms i dagens push-record plus ett instans-index; (3) `Drawable` bär
redan `mesh_index` och `material`. Grunden är därför **sortera `drawables` i
(mesh, material)-grupper och rita varje grupp med ett indexerat draw med
`instanceCount = gruppens längd`** — inte ett draw per objekt. Det finns inget
att instansera i studion (8/8 unika) och demobanan vinner bara 50 % — den
värdiga scenen är den med många likadana (spelets 128 sfärer, ett gräs-
eller partikelfält). Kontraktet blir en systermetod till `mesh` i
`storm-gfx`: `instanced(vertices, instances: &[]Instance, …)` med
`Instance { model: Mat4, material: … }`, och `render.frame` samlar grupperna
bredvid `gather`. Vulkan: `CmdDrawIndexed` med `instanceCount`; Metal:
`drawIndexedPrimitives:…instancerange:`. Culling per grupp (en AABB över
alla instanser), aldrig per instans — det är avvägningen både Bevy och Godot
gör, och den är rätt för en motor med ≤ 128 objekt.

**Uppföljning 2026-11-29 (research, uppgift 1): indexbufferten är mätt, och den föregår instanserna.** Vad splattningen kostar idag, mätt med en Dunder-probe genom läsaren själv (`gltf.load_mesh` + `gltf.interleave` på de åtta Khronos-/Katla-filerna; `~/tmp-emis/probe_splat`, scratch):

| Fil | Filens verticer | Soup-verticer (idag) | Index | Byte: fil / soup |
|---|---|---|---|---|
| Box | 24 | 36 | 36 u16 | 1 152 / 1 728 |
| FoxFixed | 464 | 1 728 | 1 728 **u32** | 22 272 / 82 944 |
| Avokado | 406 | 2 046 | 2 046 u16 | 19 488 / 98 208 |
| Lantern (3 primitiver) | 926 + 756 + 2 463 = 4 145 | 2 616 + 3 744 + 9 822 = 16 182 | 16 182 u16 | 198 960 / 776 736 |
| DamagedHelmet | 14 556 | 46 356 | 46 356 u16 | 698 688 / 2 225 088 |
| Regular_plane | 289 | 1 536 | 1 536 u16 | 13 872 / 73 728 |
| Tiger | 15 133 | 82 158 | 82 158 u16 | 726 384 / 3 943 584 |
| Fox, FoxBlender | 1 728 / 1 728 | 1 728 / 1 728 | **inga** / 1 728 u16 (1:1) | 82 944 / 82 944 |
| **Summa (8 filer med index)** | **36 745** | **151 770** | | **×4,13 verticer och byte per uppladdning** (×2,87 utan Tiger: 20 121 → 57 774) |

Tre fakta ur mätningen som styr designen: (1) en indexerad fil laddar upp **4,1× mer** än den innehåller (Tiger 3,9 MB i stället för 0,7 MB, Helmet 2,2 MB i stället för 0,7 MB) — *per pass*, och skuggpasset läser samma ström; (2) **Fox.glb saknar index-accessorn helt** (§3.7.2.1: "when `indices` is not defined … the implied values from range `[0..count)`"), så "inga index" är en riktig fils form och inte bara `cube`/`sphere`/`plane`:s — `Geometry` med tom lista är rätt; (3) **9 av 11 filer har `componentType` 5123 (u16)**, bara FoxFixed 5125 (u32), och fixturerna 5121 (u8). Index *bredd* är därför filens, och kontraktet bär en bredd: `Geometry.indices: []u32`, läsaren breddar u8/u16 vid inläsning, och backenden väljer `VK_INDEX_TYPE_UINT32`/`Uint32` — att spara 2 byte per index på Vulkan-vägen är ett senare, mätbart val (se steg 4), inte något kontraktet ska veta.

**Hur andra motorer formar det.** Filament (`RenderableManager.h`, `RenderPrimitive.cpp`): indexbufferten är *frivillig* — "When `entry.indices` is null, the primitive is configured for non-indexed rendering: offset/count are interpreted as vertexOffset/vertexCount", `mIsIndexed = (indexBuffer != nullptr)` — och `IndexBuffer::IndexType` är `USHORT` eller `UINT`. wgpu (`render_pass.rs`): en indexbuffert i taget, `set_index_buffer(slice, IndexFormat)` + `draw_indexed(indices, base_vertex, instances)`; "`draw` ignores the index buffer … make sure you use the number of indices, not vertices". Bevy (`RenderMeshBufferInfo`): en enum `Indexed { index_format, count } | NonIndexed`, och `Indices::U16(Vec<u16>) | U32(Vec<u32>)` som uppgraderar sig själv när ett index överskrider `u16::MAX`. Alla tre: *en* typ som är "indexerad eller inte", indexantalet — inte vertexantalet — driver `draw_indexed`, och bredden är data. Vulkan (§drawing, `vkCmdBindIndexBuffer`): `offset` + basadressen ska vara en múltippel av indexstorleken (4 för `UINT32`), bufferten ska ha `VK_BUFFER_USAGE_INDEX_BUFFER_BIT`, och ett index utanför vertexströmmen är "a data error that can produce validation messages or undefined results" — därför finns `Geometry::valid` (redan landat, med indexvakten) och backenden kör den före uppladdningen. glTF §3.7.2.1: ett index får aldrig vara komponenttypens maximum ("The maximum values trigger primitive restart in some graphics APIs") — Storm har `primitiveRestartEnable` av (default), och vakten i `valid` är `< vertex_count`, som inte träffar 65535 förrän en fil har 65 536 verticer; läsa `max`-fältet behövs inte.

**Beslut (ersätter "Kvar innan koden"):**

1. **`Device::mesh` tar `&Geometry`, inte `&[]f32` — en signatur, ingen systermetod.** Filaments och Bevys form: "indexerad eller inte" är en egenskap vid värdet, inte två metoder. `geometry.indexed()` väljer `CmdDrawIndexed(indexCount, 1, 0, vertexOffset=0, 0)` mot `CmdDraw(vertexCount, 1, 0, 0)` på Vulkan, `drawIndexedPrimitives:…indexCount:` mot `drawPrimitives:` på Metal; wgpu:s regel att räkna *index*, inte verticer, är `Geometry::corner_count` (landat). En `mesh` till är en metod att hålla lika och en gren att glömma vid nästa parameter (sist: `normal_scale`, 11 argument). `soup()` är vad en primitiv och en skinnad kopia redan är.
2. **Layouten i framebufferten: verticer först, index efter, 4-byte-padning emellan.** Idag skriver `mesh_pass` `vertices` vid `r.vertexCursor` och binder `offset`. Med index: skriv verticer vid `offset`, runda upp till 4, skriv index där, bind `CmdBindIndexBuffer(handle, index_offset, UINT32)` — samma buffert, samma mappning, en allokering (Vulkan tillåter index- och vertexdata i en buffert; bara *usage*-flaggorna skiljer: `VertexBuffer | IndexBuffer`). `geometry_bytes` (landat) räknar båda; `vertex_bytes` i `render.frame` räknar idag `vertices.len` och ska fråga geometrin. Vulkan-kravet "offset en múltippel av indexstorleken" uppfylls av padningen; u16-vägen (steg 4) kräver 2, och samma padning täcker den.
3. **Scenen bär `Geometry` i sin meshtabell, och `interleave` blir `geometry(mesh) -> Geometry`.** `scene.Mesh { shape, vertices: []f32 }` får `geometry: gfx.Geometry` (en post, inte ett fält till: `set_mesh(entity, geometry)`, `meshes[i].geometry.vertices` för en läsare utan indexväg). Mätt omfattning: `set_mesh` har fyra anropare utanför scenen (`storm-assets/assets.ddr:27` från `Part.vertices`, `storm-studio/gallery.ddr:71` och `:136`, `storm-studio/game.ddr:55`) och `interleave` en enda (`gltf.ddr:413`); `vertex_bytes` i `render.frame` räknar `meshes[i].vertices.len` och ska fråga `geometry_bytes` — den äger redan talet (verticer + index, 4 byte var). `gltf.interleave` splattar inte längre per triangel: den bygger en vertex per *filvertex* (`with_tangent(mesh_vertex(mesh, v), …)` för v i 0..vertex_count) och lämnar filens index (`mesh.indices`, breddade till u32) som `Geometry.indices`; en fil utan index (Fox) får en tom lista och en 1:1-groundsoup — samma verticer, samma draw. MikkTSpace läser redan `mesh.indices` (oförändrat). `push_triangle`-grenen (en fil utan `NORMAL`/`TEXCOORD_0`, Fox.glb) är fortfarande en soup — en triangel utan uv har ingen vertex att dela.
4. **Indexbredden är backendens val, mätt innan det väljs.** Kontraktet bär `[]u32`; en Vulkan-backend som ser `max_index < 65536` kan skriva u16 och binda `UINT16` (Helmet 46 356 index: 185 KB som u32, 93 KB som u16 — 13 % av filvägens Helmet, därutöver; 4,1×-vinsten ovan är på verticer, inte index). Bevy gör motsatsen (uppgraderar när ett index är för stort) av samma skäl: bredden är data. Landas först som u32 överallt (steg 1–3, ett tal i varje backend), mäts, och väljs sedan om det syns — det är samma regel som §3c:s mipkedja: ett val med ett tal bredvid.
5. **Instancing kommer efter indexvägen, inte före.** `CmdDrawIndexed(indexCount, instanceCount, 0, 0, firstInstance)` är den enda Vulkan-form som bär både delad geometri (index) och delad modellmatris-per-instans — ett icke-indexerat `CmdDraw` med `firstInstance` kräver att *instansbufferten* är det som delas, inte geometrin, och `Drawable.mesh_index` delar geometri. Ordningen är därför: (i) kontrakt + båda backendar på `&Geometry` med AE = 0 på åtta captures (souper oförändrade — `as_soup` är identiteten på dem) och en Helmet-capture **pixelidentisk** mot dagens (index och soup ger samma hörn i samma ordning; det är beviset på att indexordningen är filens, inte triangelns); (ii) `gltf.geometry` och scenens post — Helmet 2,2 MB → 0,7 MB per pass, `vertex_bytes` pinnat i `tests/executor.ddr`; (iii) `Instance`-posten och gruppsorteringen i `gather` (§5 ovan). (b) i gamla texten — skuggpasset har samma form — är sant och löses av (i): `shadow_mesh(&Geometry)` är samma signaturbyte.


## 7. Fler ljus

Push constants räcker för en sol. Nästa steg är en uniform buffer per frame
(per-frame descriptor set) med en ljusarray, kameraposition och tid.

**Påbörjad (2026-11-26, 3d beslut 3):** solen, himlen och fyllnadsljuset
bor sedan `5361964` i set 0:s `Light`-uniform (144 byte) i stället för
push-constants. **Hooken är landad (2026-11-28):** `gfx.Device::set_sky(&Sky)`
  med default `.Ok(())`, anropas en gång per frame av `draw_view` efter
`start_frame → Ready` och före det första passet (aldrig på en `.Skipped`
ram — `an_unavailable_target_skips_the_frame_before_any_pass` mäter att
inget pass och ingen himmel når en backend vars target saknas). Vulkan
skriver `r.sky` + uniformen i en 144-byte-kopia (`state.set_sky`); Metal
sparar `gfx.Sky` i `Renderer.sky` och laddar upp den när scenpasset öppnas
(`record_scene`), en gång per pass i stället för en 36-floats-jämförelse
per draw (`last_light` och `scene_globals_bound` är borta; 48 → 46 fält).
Tre signaturer slanknar: `shadow_begin()`, `sky(&ivp)`, `mesh(…)` utan
`&Sky`. Bevis: fyra captures (spel, studio, Fox, `--eye 7 3 6`) byte-identiska
mot en worktree-byggnation av `f706dbe`; rot 59, render 21, vulkan 30 tester
gröna; `size_of(Renderer)` 5 736 → 5 880 (+144). Nästa:
kamerapositionen och skuggflaggan (`params.w`) in i hooken/`r.sky` ur
mesh-pushen, sedan ljusarrayen.

## 8. Input

`gfx.Input` har `down(key)` för hållna tangenter, `hit(key)` för
engångshändelser (används av spelet och studion för Q, R, E, T, G, F, Esc)
och `mouse.scroll` (inspektorn rullar med hjulet). `storm-input` har
scancodes och en fly-kamera. Textinmatning landade `b6adb9b` (2026-11-28):
`take_text` på `gfx.FrameSource` (värden) och `gfx.Backend` (fönstret)
bär varje bildruta:s text, SDL läser `SDL_TEXTINPUT` och AppKit
`characters`, och `storm-runtime`:s `Events`-port (`host_text`/`native_text`)
lämnar den till spelet. Kvar: tangenthändelser som händelsekomponent i ECS (idag läses
`hit` direkt i `storm-runtime`/`storm-studio`/`src/play_view.ddr`) och
gamepad via `SDL_GameController`.

**Att verifiera i ett olåst fönster (QA, steg 6): vänster- och högerklick
på Linux.** Tills `6a4e683` (2026-11-26) skiftade `sdl.ddr`:s `poll` SDL:s
knappnummer rakt (`1 << button`), och SDL numrerar vänster 1, mitten 2, höger
3 medan kontraktet äger bitarna 1, 2, 4: vänsterklick satte `MOUSE_RIGHT` och
högerklick en bit ingen läste. Nu parar `sdl_button` nummer med `gfx.Button`
och testet pinnar de tre numren ur `SDL_mouse.h`. Buggen satt i `poll`, som
inte går att testa utan SDL (dogfood 93), så det som återstår är det som
alltid återstår för input: att klicka. Vänsterklick ska träffa widgets i
studion (`storm-ui`:s vy tar pekarträffarna), högerklick hålls för muslook
(`storm-studio/studio.ddr`, `camera.update(…, keys.button_down(.Right))`), och
`--frames` kan inte visa det. Från AppKit-sidan var översättningen rätt från
början (`button_of`).

## 9. Klart – fast speltick

`storm-play` driver fysik och spelregler vid 60 Hz. Fönstret ackumulerar förfluten tid och interpolerar positioner mellan uppdateringarna. Agenten kan stega samma session exakt en tick och läsa resultatet. [Spel och agentverktyg](https://github.com/Mik-pe/blomsterskogen/blob/main/docs/spel.md)

## Klart: headless capture

`--capture fil.ppm` renderar 1280 × 800 pixlar utan fönster. Vulkan skriver till en textur och kopierar bilden till en läsbar buffer. Metal använder en egen färgtextur. MCP använder samma grafikväg för att leverera en PNG av den aktuella simuleringsticken. [Grafikobservationerna](dogfood.md#grafikobservationer-på-mikparchy)

## Kända begränsningar i dag

- `--texture` lägger **en** bild över varje yts hela UV-område, inte ett
  mönster som repeteras per meter: golvet är ett svep på 90 m med UV 0..1,
  så en 4×4-schackbrädestextur ger en jämn medelfärg (en ruta = 22 m,
  mätt 2026-11-28: golv (48,30,42) → (39,28,51) utan en enda ruta) och en
  256²-bild med en röd cirkel ger en röd remsa närmast kameran. En capture
  som textur *syns* (syftet), en tile gör det inte; en UV-skala per yta är
  en materialegenskap som inte finns i kontraktet.
- Djupbuffert finns men inget reverserar det: glaset skriver inte djup, så två
  glaspaneler som överlappar varandra blandas i sorteringsordning, inte per pixel.
- Max 8 swapchain-bilder och 8 image views (`state.Renderer`).
- Vertexbufferten börjar på 6 MiB (`gfx.INITIAL_VERTEX_BYTES`) och växer med
  50 % över högsta använda mängden (`gfx.frame_vertex_capacity`); den är
  mappad permanent och rymmer en mesh-ström per draw.
- Meshpasset skickar 224 byte konstanter per draw (`state.MESH_PUSH_BYTES`:
  56 ord, varav den sista raden bär occlusion-styrkan och `normal_scale`
  sedan 3e). På Vulkan är de push
  constants och enhetsvalet kontrollerar `maxPushConstantsSize`; på Metal är
  de ett block per stage (`setVertexBytes:`/`setFragmentBytes:`, högst 4 KB
  var).
- Ett fönster i taget per process. Vulkan håller det i `Registry.active`;
  Metal i att view-klassens eventmetoder skriver en statisk post. Ett andra
  fönster kan öppnas efter att det första stängts, inte bredvid det.
- Miljökartorna byggs en gång vid start och följer inte solen om den flyttas,
  och de innehåller bara himlen och en markton, inte scenens geometri: kuberna
  speglar varandra inte.
- Miljökuben är 64 × 64 med sex mipnivåer; den skarpaste nivån blurar solskivan
  till några grader, så solens skarpa höjdpunkt kommer från den analytiska
  soltermen och inte från miljökuben.
- Platta kubytor ger en plan spegling per yta (samma reflektionsriktning över
  hela ytan); en horisontlinje *inom* en yta syns först på krökta ytor.
- Marktonen under horisonten är en fast gradient (ljusast vid horisonten), inte
  en rendering av golvet, så golvet syns inte i kuberna.
- Valideringslager aktiveras inte automatiskt.
- En modell laddad med `--glb` roterar med turntablen och visas som filen
  pekar den: glTF §2.4 säger att +Z är fronten mot betraktaren, och en modell
  vars bounds är längre i z än i x (Katla `Fox.glb`, `FoxFixed.glb`,
  `FoxBlender.glb`: 155 × 79 × 25) visar ryggen först från studions kamera
  på +z. Det är tillgångens konvention, inte motorens — att vända modellen
  automatiskt vore en gissning per fil — och turntablen visar framsidan
  efter ett halv varv.
- Molnkanter i spelet visar radvis banding i captures (QA 2026-11-26 och
  2026-11-27); inte utrett om det är ditheringen i efterbehandlingen eller
  molnens alpha.
- Fönsterläget (`--frames N` utan `--capture`) går på en **låst** session
  (`a919b02`, 10/10 och fem varianter à 20 frames, status 0) men syns inte
  där: skärmdump och `grim` blockeras av låsytan. Bilder tas därför med
  `--capture` oavsett låsning. Den SIGSEGV i första framen som `ac268f0` gav
  på låst session finns inte kvar; vilken commit som tog bort den är inte
  isolerad (bisektionen mellan `ac268f0` och `a84ade9` är icke-monoton:
  `bc2b300` grönt, `38942e5` kraschar, `fb4d5a7` grönt, och fyra commits
  däremellan bygger inte med 0.12.0).
