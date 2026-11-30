# Grafik i Storm

Ett spel kan använda Storms material eller rita egen geometri med ett
program skrivet i GLSL. Båda vägarna delar bildruta, kameratexturer,
texturhandtag och djupbuffert. Värden väljer grafikenhet när den öppnar
fönstret eller förhandsvisningen.

## Material och geometri

`gfx.MeshMaterial::new(base)` tar en linjär basfärg och ger en
ogenomskinlig, sträv yta. Sätt exempelvis `roughness`,
`textures.normal` och `emission` med namn. `gfx.MeshDraw::new`
samlar materialet, modellmatrisen, modell-vy-projektionsmatrisen och
kameraläget för en ritning. En ny enhet kan visa material i direktljus
omedelbart. `build_environment` bygger himlens miljökartor mellan
bildrutorna. En enhet med `Features.irradiance` kan dessutom läsa ett
lokalt ljusfält från `MeshView.indirect`. Scenrenderaren äger atlasens
textur och skickar samma handtag till ritningarna i volymen.
[Scenens ljusprober](design.md#indirekt-ljus-från-scenen)

Irradiansatlasen har linjära RGBA8-texlar och läses direkt på mipnivå
noll. För en volym med måtten `[nx, ny, nz]` är bilden `6*nx` texlar
bred och `2*ny*nz` texlar hög. Proben `[x,y,z]` börjar i kolumn `6*x`
på rad `2*(y + ny*z)`. De sex kolumnerna motsvarar +X, −X, +Y, −Y,
+Z och −Z. Första raden lagrar infallande diffus irradians i RGBE.
Läs RGB som `(rgb8 / 255) * 2^(a8 - 128)`. Nästa rad lagrar strålarnas
medelavstånd i RG och standardavvikelse i BA. Båda är 16-bitars
normaliserade heltal med hög byte först, uttryckta relativt två
probavstånd. En helt skymd prob ska kunna ge noll ljus även om alla
grannar är skymda.

Ladda upp återkommande geometri en gång med `upload_geometry`.
Både färgpasset och skuggpasset kan sedan rita samma handtag med olika
matriser. En indexerad mesh behåller sina 32-bitarsindex på GPU:n.
`draw_mesh` tar en tillfällig vertexström för geometri som ändras ofta.
Endast de tillfälliga strömmarna behöver ingå i `FrameRequest.mesh_bytes`.

## En andra kamera

Skapa ett färg- och djupmål med `create_target` före bildrutan. Följande
funktion körs efter att `start_frame` har gett `Ready`. Matrisen i
`secondary_view` bestämmer var kameran befinner sig.

```dunder
import gfx
import storm.ui as ui

fn camera_pass<B: gfx.Device>(device: &mut B, target: gfx.RenderTarget,
    object: gfx.GeometryHandle, secondary_view: &gfx.MeshDraw) -> Result<ui.Image, string> {
    clear: [f32; 4] = [0.08, 0.12, 0.20, 1.0]
    device.begin_target(target, clear)?
    device.draw_geometry(object, secondary_view)?
    device.end_target()?
    image := device.target_texture(target)?
    .Ok(ui.Image::new(image))
}
```

I ett `app.Project` kan `ProjectRender.auxiliary` anropa funktionen
och spara bilden i projektet. `ProjectRender.primary` kan rita egen
geometri i huvudscenen före FXAA. Båda krokarna får den aktiva
enheten och bildrutans storlek. [Spellivscykeln](design.md#21-spelprojekt-och-studio)

Fortsätt med huvudscenen. Efter eventuell efterbehandling lägger
`canvas.draw_image(&image, bounds)` kamerabilden
i HUD:en. `canvas.draw(&mut device, screen)` skickar hela strömmen i
ritordning. Ett projekt som väljer `app.Hud.Graphics` kan använda
bilder och former utan att förbereda ett typsnitt. Bildens UV-rektangel
styr utsnittet och `tint` styr färg och opacitet.

Varje mål har eget djup, rensas vid `begin_target` och kan skrivas en
gång per bildruta före huvudscenen. Ett avslutat pass gör färgen läsbar
för nästa pass på samma GPU. Försök att läsa det aktiva målet ger fel.
Färgvyn lånas från målet. `resize_target` ger ett nytt handtag efter
lyckad allokering. `release_target` frigör både målet och dess färgvy.

## En enkel materialshader

Kompilera en vertexshader och en fragmentshader till en fil. Verktyget
använder glslangValidator och SPIRV-Cross och kontrollerar att de två
stegen kan länkas. Spelets körbara fil bäddar in resultatet.

```sh
dunder run tools/shader.ddr -- terrain.vert terrain.frag terrain.stormshader
```

```dunder
import gfx
import gfx.shaders as shaders

fn prepare<B: gfx.Device>(device: &mut B) -> Result<gfx.Pipeline, string> {
    asset: []u8 = @embed_bytes("terrain.stormshader")
    program := shaders.decode(&asset)?
    state := gfx.PipelineDesc { depth: .Write, cull: .Back, surface: .Opaque }
    device.create_pipeline(&state, &program)
}
```

Med `PipelineDesc.surface = .Additive` adderas källans RGB viktat med
källans alfa till färgmålet. Målets alfa bevaras. Välj `depth: .Read`
för ljusspår som skyms av ogenomskinlig geometri och kan lysa genom
varandra. Samma inställningar gäller för `RasterDesc.state`.

Beskriv ritningen med `PipelineDraw` och skicka den tillsammans med
en vertexström till `draw_pipeline` eller tillsammans med ett
geometrihandtag till `draw_pipeline_geometry`. Pipelinen går att
återanvända i huvudscenen, före efterbehandling och i en andra kamera. GLSL-programmet
kan läsa position, normal, UV och tangent vid plats 0–3. Båda stegen
kan läsa samma 64 byte ritparametrar, deklarerade som fyra `vec4` i
ett `push_constant`-block. Fragmentsteget kan läsa en `sampler2D` i
set 0, bindning 0. Det skriver linjär RGBA till plats 0. Storm sköter
överföringen till skärmens färgrymd och bevarar alfa. Klippkoordinaterna
har y nedåt och z i intervallet 0–1. [Exemplets vertexshader](../packages/storm-gfx/tests/shaders/waves.vert) · [Exemplets fragmentshader](../packages/storm-gfx/tests/shaders/waves.frag) · [SPIRV-Cross](https://github.com/KhronosGroup/SPIRV-Cross)

## Egna grafik- och computeprogram

Ett program kan ange egna vertexdata, sampla flera texturer, läsa
uniformbuffertar och dela lagringsbuffertar mellan compute och grafik.
GLSL-källan bestämmer vilka bindningar som behövs. Verktyget sparar
bindningarnas nummer, typ, åtkomst och storlek tillsammans med koden.
Samma fil kan bäddas in på båda plattformarna.

```sh
dunder run tools/shader.ddr -- --compute packages/storm-gfx/tests/shaders/resources.comp cells.stormshader
dunder run tools/shader.ddr -- --graphics packages/storm-gfx/tests/shaders/resources.vert packages/storm-gfx/tests/shaders/resources.frag map.stormshader
```

Läs filerna med `shaders.decode_compute` och `shaders.decode_graphics`.
Skapa sedan en compute- respektive grafikpipeline med
`create_compute_pipeline` och `create_raster_pipeline`.
`RasterDesc.vertices` anger avståndet i byte mellan två vertexar samt plats, byteoffset
och antal 32-bitars flyttal för varje attribut. En shader som skapar
sina vertexar med `gl_VertexIndex` kan ha en tom layout.

`BufferDesc` anger storlek i byte och hur bufferten ska användas.
`gfx.storage_buffer()` ger en lagringsbuffert. Sätt också `usage.vertex`
eller `usage.index` om ett computeprogram ska skriva geometri till
samma buffert. `create_buffer` accepterar startdata för hela bufferten
eller en tom bytevektor för nollställt innehåll. En uniformbuffert kan
innehålla till exempel matriser, färger och materialvärden i samma
`std140`-block. Fyll byteoffseten enligt GLSL-layouten.

Följande kod förutsätter en påbörjad bildruta och en lagringsbuffert på
minst 128 byte för provets computeprogram. Två dispatchar använder
samma buffert. Den andra ser vad den första skrev och en efterföljande
ritning kan läsa resultatet på GPU:n.

```dunder
import gfx

fn update_cells<B: gfx.Device>(device: &mut B, update: gfx.ComputePipeline,
    cells: gfx.Buffer) -> Result<(), string> {
    bindings := [gfx.bind_buffer(11, cells)]
    groups: [i32; 3] = [2, 2, 1]
    device.dispatch(update, groups.clone(), &bindings)?
    device.dispatch(update, groups, &bindings)
}
```

Ett shaderprogram kan använda set 0 och upp till 16 bindningar för
`sampler2D`, uniformbuffertar och lagringsbuffertar. Skicka ett
`gfx.bind_texture` eller `gfx.bind_buffer` per deklarerat
bindningsnummer. Ordningen i listan är fri. Lagringsbuffertar kan läsas
i grafikstegen och både läsas och skrivas i compute. Ett skrivbart
handtag får bara förekomma en gång i en dispatch. Passgränser och
dispatchar ordnar åtkomsten på enheten. CPU-läsning med `read_buffer`
mellan bildrutorna väntar in inskickat arbete. En bildruta som enbart
kör compute eller ritar till appens egna mål kan avslutas med `end`.
En begärd skärmfångst gäller då nästa bildruta som ritar huvudscenen.
`cancel_frame` kastar de inspelade skrivningarna.

Uniform- och lagringsbuffertars minsta bindningsstorlek finns i
`Resource.min_bytes`. Där ingår blockets avslutande utfyllnad och
ett helt element om sista fältet är en array med längd som bestäms
vid körning. Använd GLSL-metoden `.length()` för att läsa antalet
element i den faktiskt bundna lagringsbufferten. Byteoffset och
elementavstånd ingår när längden beräknas i samtliga shadersteg.

För shaderkällor som använder arrayer av strukturer med packad
`vec3` kontrollerar verktyget att SPIRV-Cross bevarar avståndet mellan
elementen. Den provade revisionen kan byggas från källan med följande
kommandon. Verktyget väljer först `STORM_SPIRV_CROSS` om den är satt,
sedan den lokalt cachade revisionen och sist `spirv-cross` från `PATH`.
Färdigbyggda spel använder sitt inbäddade shaderpaket.
[SPIRV-Cross vid den provade revisionen](https://github.com/KhronosGroup/SPIRV-Cross/tree/78b75e2d99ccf038fd525ba1effad3ebe7b6aeb4)

```sh
revision=78b75e2d99ccf038fd525ba1effad3ebe7b6aeb4
work=$(mktemp -d)
git -C "$work" init -q
git -C "$work" fetch --depth=1 https://github.com/KhronosGroup/SPIRV-Cross.git "$revision"
git -C "$work" checkout --detach -q FETCH_HEAD
cmake -S "$work" -B "$work/build" -DCMAKE_BUILD_TYPE=Release -DSPIRV_CROSS_ENABLE_TESTS=OFF
cmake --build "$work/build" --target spirv-cross --parallel 2
mkdir -p "$HOME/.cache/storm/spirv-cross/$revision"
install -m 755 "$work/build/spirv-cross" "$HOME/.cache/storm/spirv-cross/$revision/spirv-cross"
```

## Flera färgbilagor

`create_color_target` tar en ordnad lista med en till fyra
`gfx.Encoding`. Ange samma lista i grafikpipelinens
`ColorOutputs.Attachments` och skriv till motsvarande GLSL-platser
från 0 och uppåt. En `.Srgb`-yta kodar linjär färg vid lagring och
avkodar den vid sampling. En `.Linear`-yta bevarar normaliserade
datavärden med åtta bitar per kanal. Båda bevarar alfa linjärt.
Ett färg- och ett datalager kan dela djupbuffert och ritas samtidigt.

Använd `ColorOutputs.Scene` för en grafikpipeline som ritar till
huvudscenens färgyta. Då styr ytans format färgöverföringen. Egna
färgmål ger samma valda överföring även när värdfönstrets format ändras.

Efter `begin_color_target` med ett rensvärde per bilaga skickar
`draw_raster` en `RasterDraw`. För indexerad geometri anger `first`
och `count` position och antal i den 32-bitars indexbufferten.
`end_target` gör bilagorna tillgängliga genom `color_texture(target, index)`.
Bilderna kan samplas i en ny dispatch, en senare ritning eller HUD
inom samma bildruta. Storleksbyte återkallar de gamla färgvyerna när
ersättningen är färdig. [Fullständigt körbart exempel](../packages/storm-gfx/src/conformance/advanced.ddr) · [Shaderkällor](../packages/storm-gfx/tests/shaders/)

## Resurser och fel

Enheten som skapade ett handtag kontrollerar att det fortfarande
gäller vid ritning. `replace_texture` byter en uppladdad RGBA8-bild
atomärt. Om två ritningar omger ett lyckat byte i samma bildruta
läser de var sin version. Frigöring återkallar handtaget för nya
anrop. Inspelade kommandon behåller tillgång till sina resurser
tills GPU:n är klar.

`Unavailable` från `start_frame` innebär att värden kan försöka igen.
Efter `Ready` avslutar `end` en färdig bild. Vid fel får
`cancel_frame` enheten tillbaka till nästa bildruta. En avbruten
skrivning till ett rendermål lämnar dess senaste färdiga innehåll kvar.
Begär bildläsning med `capture_next` före bildstart. En lyckad
`read_capture` ger tätt packad RGBA8 uppifrån och ned.

Storm härleder bindningarnas layout från båda shaderstegen och
kontrollerar den när pipelinen skapas. Varje ritning eller dispatch
kopplar sina handtag till den layouten. WebGPU exponerar motsvarande
resursgrupper och pipelinelayouter för applikationen.
[WebGPU om pipelinelayouter](https://www.w3.org/TR/webgpu/#gpupipelinelayout)

Metals pipelinebeskrivning kopplar shadersteg till vertexformat och
färg- och djupformat redan när pipelinen skapas. Storm gör också det
arbetet vid `create_pipeline`. När ett pass skriver en kameratextur och
nästa pass samplar den krävs dessutom ordnad GPU-åtkomst. I
Vulkan-backenden sätter Storm den övergången vid passgränsen, så att
spelet kan läsa den nya bilden efter `end_target`.
[Apples pipelinebeskrivning](https://developer.apple.com/documentation/metal/mtlrenderpipelinedescriptor) · [Khronos synkroniseringsexempel](https://docs.vulkan.org/guide/latest/synchronization_examples.html)

### Uppgradera en tidigare klient

- `Canvas.take()` lämnar en `UiStream` med vertexar och batchar. Byt
  `device.ui_draw(canvas.take(), screen)` mot `canvas.draw(&mut device, screen)`. En återanvänd canvas behåller
  sitt innehåll tills du anropar `clear()` eller `take()`.
- Skapa krokar med `ProjectLifecycle::new()` och tilldela fälten som
  används. En fullständig structliteral behöver också ange `render`.
- Linuxvärdar flyttar ägarskapet för `vulkan.Window` till spelloopen
  eller lånar den med `&mut`. Öppna en egen förhandsvisning när två
  enheter ska användas samtidigt.

## Verifiering

Kör `dunder run tools/selftest-rhi.ddr` i respektive backendpaket
på dess värd. Med `dunder run tools/selftest-rhi.ddr -- --bench` skriver
programmet tider för bildstart, inspelning, submit, uppladdning och
frigöring i nanosekunder. Samma testkod läser pixlar från båda. Grafikvalidering kan
aktiveras med `MTL_DEBUG_LAYER=1` på macOS och
`VK_INSTANCE_LAYERS=VK_LAYER_KHRONOS_validation` på Linux.

På `aa137dd` körde även ett separat spel med samma Git-låsning på
båda plattformarna. Åtta av tolv hela skärmbilder var byteidentiska
mellan enheterna, däribland minikartans fem bilder. Spelets egen shader
kördes i det direkta huvudpasset, med efterbehandling och i ett eget
rendermål. I det efterbehandlade passet gav en terrängpixel RGB
(64, 128, 194) på Metal och (64, 128, 193) på Vulkan. För den andra
kamerans två fristående bilder var största skillnaden ett steg per
kanal av 255. Provet körde även kameran i `app.run_on`.

På `2da2614` provades en fristående taktisk karta med en egen
vertexlayout på 20 byte, två texturer och 96 byte uniformdata.
Två beroende compute-anrop uppdaterade fyra spelrutor. Grafiksteget
läste lagringsbufferten och skrev två bilagor, en för visningsfärg
och en för linjära datavärden. Det separata livslängdsprovet läste
en ny mipnivå i compute, genererade vertex- och indexdata och ritade
dem efter att appen hade släppt handtagen. Den ordinarie GPU-sviten
provar dessutom buffertarrayers längd i alla tre shadersteg.

### Uppmätta kostnader

Mätningarna nedan avser CPU-inspelning i ett uppvärmt program, utom
kameraprovet som väntar in GPU och bildläsning. De mäter olika arbeten.

| Arbete | Apple M5, Metal | Intel Iris Plus, Vulkan |
| --- | ---: | ---: |
| 128 sfärer med färg och skugga, strömmade → återanvända på GPU, median | 0,673 → 0,705 ms | 3,585 → 0,271 ms |
| Extra 256 × 256-kamera med en kub, återanvänd bild → rita ny bild, median | 310 → 342 µs | 191 → 389 µs |

Sfärprovet laddade upp 7 536 byte en gång och sparade 5 898 240
strömmade byte per bildruta på båda enheterna. De indexerade och
expanderade ritningarna gav samma pixelvärden på respektive enhet.

I ett separat Vulkan-prov med 256 ritningar och 16 material sjönk
medianen för CPU-inspelning från 812 till 750 µs och p95 från 929
till 866 µs. Materialcachen minskade antalet deskriptorallokeringar
från 256 till 16 och uppdateringsanropen från 1 280 till 16.
Mätningen använde fem körningar med 21 bildrutor vardera per version.

För hela ombyggnaden jämfördes `081ef56` med `3e3d127` i tre
växlade körningar per version på respektive dator. Medianen för
256 ritningar gick från 1 037 till 975 µs på M5 och från 955 till
744 µs på Iris Plus. Bildstart och inskickning mättes separat.

Vid frigöring av 32 små texturer efter inskickning gick medianen
från 298 till 2 µs på Metal och från 2 630 till 40 µs på Vulkan.
Nästa bildstart tog 1 respektive 2 µs på Metal och 28 respektive
716 µs på Vulkan. Där syns en del av väntetiden för tidigare GPU-arbete.
Varje körning använde 21 uppvärmda bildrutor och nio texturomgångar.

Texturuppladdning mättes även från första anropet till första färdiga
bildläsningen av alla nya texturer. För 32 bilder på 64 × 64 pixlar med
mipnivåer gick medianen på M5 från 1,84 till 1,24 ms och på Iris Plus
från 20,80 till 6,40 ms. För åtta bilder på 512 × 512 pixlar gick
medianen från 1,60 till 1,64 ms på M5 och från 13,75 till 7,01 ms på
Iris Plus. Pixelkontrollsummorna var oförändrade i samtliga fall.
Varje arbetslast kördes i tre processer per version med tio mätningar
per process efter uppvärmning.
