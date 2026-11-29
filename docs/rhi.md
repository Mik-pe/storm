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
omedelbart. `build_environment` lägger till indirekt belysning mellan
bildrutorna.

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

## Egna shaders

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

WebGPU låter program deklarera egna resursgrupper och pipelinelayouter.
Storms shaderprofil har en fast layout för en färgyta, en textur och
ritparametrarna. Det gör bindningarna förutsägbara för båda backendarna.
Allmänna compute-pass, lagringsbuffertar och flera färgbilagor ligger
utanför den här profilen. [WebGPU om pipelinelayouter](https://www.w3.org/TR/webgpu/#gpupipelinelayout)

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
