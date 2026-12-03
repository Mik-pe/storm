# Storms arkitektur

Storm är en spelmotor i Dunder. Ett spel äger sin värld, sina regler och sin
presentation. Motorn driver spelet och renderar en scengraf genom ett
grafikgränssnitt. Studio använder samma motor för redigering och
provspelning. Agentklienter använder samma kommandon som spelets eller
editorns lokala värd.

## 1. Paketgränser

| Paket | Ansvar | Direkta Storm-beroenden |
| --- | --- | --- |
| [storm](../packages/storm) | Motorn med matematik, ECS, tid, fysik, indata, scen, rendering, tillgångar, text, UI och spelloop | `storm-gfx` |
| [storm-audio](../packages/storm-audio) | WAV, stereomixer och ljudklocka. Spel använder `audio.Output` och huvudprogrammet väljer ljudutgång | — |
| [storm-gfx](../packages/storm-gfx) | Grafik- och presentationskontrakt, vertexformat, IBL-beräkningar och läsbara bilder | — |
| [storm-metal](../packages/storm-metal) | Metal med AppKit på macOS, UIKit på iOS och stöd för värdägda ritytor | `storm-gfx` |
| [storm-vulkan](../packages/storm-vulkan) | Vulkan med SDL på Linux, NativeActivity på Android och stöd för värdägda ritytor | `storm-gfx`, `storm-vk` |
| [storm-vk](../packages/storm-vk) | Vulkan-bindningar genererade ur Khronos register | — |
| [storm-studio](../packages/storm-studio) | Arbetsyta, editor, materialstudie, lokal TCP-redigeringssession och livesynk | `storm`, `storm-gfx`, `storm-mcp`, `storm-server` |
| [storm-server](../packages/storm-server) | Fleragentsserver över loopback-TCP med lås, fältsammanslagning, kontrakt, rumsliga förfrågningar, fysiksandlådor och offscreen-rendering | `storm`, `storm-model`, `storm-mcp`, `storm-gfx` |
| [storm-model](../packages/storm-model) | Agentanpassad 3D-modell- och mesh-editor direkt i `.glb`, Dual Quaternion Skinning, begränsad IK, turnaround- och referensjämförelse | `storm`, `storm-gfx`, `storm-mcp` |
| [storm-mcp](../packages/storm-mcp) | MCP över stdio, verktygskatalog och validering av argument | — |

Programmet i reporoten komponerar paketen. Det innehåller också First light
med exempelbanans regler, scenformat, HUD och verktyg. Ett annat spel kan
använda samma motor med en egen arbetsyta, andra regler och andra verktyg.

Motorns publika moduler nås under beroendets alias. Med `storm` som alias
heter de `storm.math`, `storm.ecs`, `storm.time`, `storm.physics`,
`storm.input`, `storm.scene`, `storm.render`, `storm.assets`, `storm.text`,
`storm.ui` och `storm.app`. `storm.draw2d` ritar i världens koordinater och
`storm.content.grid` läser rutnätsbanor ur text. Scenens animation, skinning (`SkinMode::Linear` och `SkinMode::DualQuaternion`), begränsad invers kinematik (`storm.scene.ik`) samt codec ligger under `storm.scene`, med duala kvaternioner i `storm.math.dual_quat`. Filläsning och skrivning finns i `storm.scene.file`.
glTF-läsaren och bildkodningen ligger under `storm.assets`. Med
`studio` som alias för `storm-studio` nås editorn som `studio.editor`
och kommandona som `studio.editor.commands`.

`storm.story` kompilerar namngivna kapitel i minnet. En oföränderlig graf
delar nod- och flaggindex mellan spelsessioner. Varje session äger sin
position och sina flaggor. `storm.story.save` använder de stabila namnen
vid serialisering. `storm.story.save_file` lägger till filåtkomst och
atomiskt utbyte av sparfilen. Förgrenade dialoger kan därmed testas eller
köras som en del av ett 2D- eller 3D-spel.
[Nattposts spel och författarverktyg](../examples/nattpost/README.md)

## 2. Gränssnitt och ägarskap

1. Använd enumvärden för namngivna alternativ vid FFI-gränsen.
2. Låt backenden översätta anrop och värden till den inbyggda plattformen.
3. Låt varje paket exponera ett sammanhängande ansvar.
4. Låt resursens ägare frigöra den i omvänd skapandeordning och konsumera
   ägaren vid stängning.
5. Rapportera fel som `Result` med sammanhang vid anropsgränsen.
6. Verifiera grafiskt beteende med pixlar och fönsterinteraktion med indata.
7. Välj plattform i programmets `src/main.ddr`. Spel, editor och
   agentprotokoll delar scengrafen och grafikgränssnittet.

### 2.1. Spelprojekt och Studio

Ett spel som ritar i 2D implementerar `app.canvas.Game`. `canvas.project`
ansluter det till samma klocka, indata och livscykel som en 3D-scen.
Spelreglerna körs i `fixed_update`. `interpolate` ger ritrutinen en andel
mellan två simuleringstick. `draw_hud` ritar spelplanen och gränssnittet
direkt i presentationsytan. `canvas_background` bestämmer även färgen i
marginalerna när spelplanens proportioner skiljer sig från fönstrets.
[Snake med rutnätsrörelse](../examples/arcade/src/snake.ddr) · [Tornförsvar med interpolerade fiender](../examples/arcade/src/defense.ddr)

Ett spel med scengraf implementerar `app.Project`. `graph` lånar ut den aktiva grafen
och `output` bestämmer bland annat kamera och belysning. Spelet kan
begära ett scenbyte med `app.Action.Scene(id)` från HUD.

`app.ProjectLifecycle<B, P>` kopplar valfria funktioner med tillgång
till projektet och `gfx.Device`. `setup` kan skapa grafikresurser,
`switch_scene` hanterar ett scen-id som spelet äger och `release`
frigör resurser innan enheten stängs. Initiering och scenbyte returnerar
`Result`. Resurser frigörs också om initiering eller rendering
misslyckas. `ProjectLifecycle::new()` skapar en tom uppsättning
som skickas till `run` eller `run_on` när spelet saknar egna krokar.

Med `ProjectLifecycle.render` kan spelet förbereda resurser och lägga till
två ritsteg i den vanliga bildloopen. `ProjectRender.prepare` får kameran
och ytans storlek före varje försök att öppna bildrutan. Där kan spelet
uppdatera uniformer som både simuleringen och ritningen ska läsa.
`ProjectRender.auxiliary` körs efter att en bildruta
har kunnat öppnas och fått sin belysning, före motorns skugg- och scenpass.
En andra kamera kan rita mellan `begin_target` och `end_target` och sedan
spara `target_texture` i projektets tillstånd för `draw_hud`.
`ProjectRender.primary` ritar i huvudscenens öppna färg- och djuppass
efter motorns geometri och före efterbehandling och HUD. Valfria
`mesh_bytes` räknar de extra vertexbyte som båda stegen delar. Uppladdad
geometri använder sin egen buffert. Ett fel från ett ritsteg avbryter
bildrutan, och `release` körs innan enheten stängs.

Motorns klocka ackumulerar fönstrets tid och driver `fixed_update` vid
60 Hz. `sample` kan läsa indata som behövs en gång per bildruta, medan
`commands` låter spelet bestämma bindningar för paus, omstart och
scenbyte. `output` får en faktor för interpolation mellan föregående
och aktuellt tick. Paus, ensteg och bildexport använder faktorn 1.
First light delar ticklängden med fönstret och låter MCP stega den egna
simuleringen direkt. `storm.time.FixedClock` går också att använda
fristående. `advance` returnerar antalet hela tick och `alpha` den
återstående andelen av nästa tick.

`app.run` tar en öppningsfunktion för ett fönster eller en förhandsyta.
`app.run_on` tar en enhet och en fristående bildkälla från ett värdprogram.
`app.session` och `session_on` lånar värdens enhet och spelets tillstånd.
Returvärdet anger om användaren stängde fönstret, projektet bad att få lämna
eller körningen nådde sitt bildtak. Arcade kan därmed frigöra det aktuella
spelets resurser, läsa menyvalet och starta nästa spel i samma fönster.
[Spelbibliotekets värd](../examples/arcade/src/main.ddr)

På mobilen äger operativsystemet huvudloopen. Spelet lever i
`storm.app.mobile.Player`. Plattformsvärden anropar `gfx.SurfaceCallbacks`
när en rityta tillkommer, när en bild ska ritas och när värden pausar
eller lämnar tillbaka ytan. Vid paus töms väntande indata och tidsbasen
nollställs. Vid ytbyte frigörs resurserna på den gamla enheten medan
spelvärlden lever vidare till nästa yta. Både den fönsterdrivna loopen
och en mobil bildruta använder samma simulering och renderingsordning.
[Speltillståndets livscykel](../packages/storm/src/app/mobile.ddr)

Ett spel som redan har en loop kan rita en propagerad graf direkt genom
`storm.render.frame.Renderer::draw_scene`. `.Ready` lämnar bildrutan öppen
för HUD och `end`. `.Skipped` betyder att ytan är tillfälligt otillgänglig.

Spelet väljer HUD med `hud` och ritar den med `draw_hud`. Välj
`Hud.Graphics` för bilder och former eller `Hud.Text` för textatlas.
Projekt som använder `wants_hud` får textatlas när de returnerar `true`.
Spelet kan därför behålla tillståndet för vy, fokus och pekarfångst
mellan bildrutorna. `ui.view.View<Action>` bygger
vyn i logiska fönsterpunkter och lämnar typade händelser tillbaka.
Klippta och skrollade undervyer delar klippyta för ritning, pekarträffar
och fokus. Modala undervyer begränsar interaktion till dialogen. Temat ger samma
kontroller färger, typgrader och mått för deras ritning och träffytor.
[Komponenter och temaanpassning](ui.md)
[Typade handlingar i Rune](https://github.com/anomalyco/rune/blob/938ba14f09bb3381946b3486ef8aa36363a3e8b2/examples/hello/src/main.rs) · [Blixts vygränssnitt](https://github.com/Mik-pe/blixt#write-a-native-view)

Studio kopplar en arbetsyta genom `app.Workspace` och skickar egna
resurskrokar i `app.WorkspaceLifecycle`. Ett projekt kan beskriva en scens spelregler
och valbara objektroller med `Project.playtest_info`. Vid **Play game** får
`Project.playtest` ett eget scendokument med banans redigerade graf, kamera,
ljus och musik. Den vanliga spelloopen driver testet och ritar grafen med
Storms scenrenderare. **Preview scene** ger scener utan registrerade regler
en fri kamera. Grafen i editorn äger de
gemensamma grafikresurserna. Musik kan vara en biblioteksreferens, en ljudfil
eller ett inbäddat `.stormscore` i dokumentets fält `music.score`. Ett redigerat
partitur använder samma syntes och arrangemang vid provlyssning och banstart.
Ett dokumentbyte avslutar provspelningen.
**Stop** återvänder till samma urval och historik. Editorn härleder de synliga
raderna ur hierarkin och panelens öppna grenar. Urval och
ändringar använder entitetens generationshandtag. Atlasen rastreras i
displayens pixeltäthet medan layout och träffytor använder fönsterpunkter.
Sidopanelerna bestämmer 3D-vyns utsnitt. Scenens geometri, himmel och
pekarmarkering använder samma kamerainramning. Användarens tema och
panelval följer med mellan scendokument. [Arbetsytans inställningar](ui.md#arbetsytan-i-studio)

### 2.2. RHI och presentationsytor

- `gfx.Device` äger grafikresurser och bildpass. `start_frame` får logisk
  storlek, pixeltäthet och mängden geometri. En otillgänglig yta ger
  `FrameStart.Unavailable` innan något pass har skrivits. Resursfel går
  tillbaka som `Err`.
- `gfx.FrameSource` levererar tid, storlek, tangenttryckningar, text och
  pekare. `gfx.Backend` kombinerar rollerna i de inbyggda fönstren.
- Enhetens funktioner för skuggor, IBL och efterbehandling avgör vilka
  pass renderaren planerar. En enkel implementation kan ge grundritning
  utan dessa funktioner.
- Efter `Ready` skickar `end` inspelat arbete till GPU:n. En bildruta kan
  presentera en bild, rita till egna färgmål eller köra enbart compute.
  `cancel_frame` släpper en påbörjad bildruta och låter anroparen börja nästa. Renderaren och
  spelloopen gör det även när ett pass eller en HUD-ritning ger fel.
- Texturer tillhör enheten som skapade dem. `replace_texture` publicerar
  en ny bild efter lyckad uppladdning. Tidigare inspelade ritningar
  behåller den gamla bilden tills GPU:n har läst den.
- `MeshMaterial` beskriver ytan och `MeshDraw` anger transform och kamera.
  `upload_geometry` lagrar vertexar och eventuella index på enheten.
  Samma `GeometryHandle` kan användas i färg- och skuggpass över flera
  bildrutor. `draw_mesh` tar en tillfällig vertexström.
- Egna grafik- och computeprogram delar buffertar och bildvyer genom
  shaderprogrammets deklarerade bindningar. Ett renderpass kan skriva
  till flera färgbilagor med varsin färgkodning och gemensamt djup.
- Bildläsning returnerar tätt packade RGBA8-pixlar med början i övre
  vänstra hörnet. Filformatet bestäms av värden.
- En nativevärd behåller fönstret och indata. Vulkan ansluts till en
  värdägd yta genom `open_surface` och Metal till en värdägd
  `CAMetalLayer` genom `open_layer`. Backenden frigör sina ytresurser
  före värdfönstret.

Storms klippyta har y nedåt och z i intervallet `[0, 1]`. Metal avbildar
klippytan i en gemensam viewport med negativ höjd. SDL-scancodes och
AppKit-tangentkoder översätts till samma `gfx.Key`. Musknappar översätts
till typade `gfx.Button` före kodning i bitfält. Flera förhandsvisningar kan spela in och läsa bilder samtidigt.
På Linux äger varje förhandsvisning och värdansluten yta sin Vulkan-enhet.
Det inbyggda SDL-fönstret reserverar processens SDL-händelsekö.
`vulkan.Window` är en flyttbar ägare som frigör enheten vid `close`
eller när ägaren lämnar sitt scope.
[Grafikprofil, resurslivslängd och bildprov](rhi.md)

### 2.3. Fysik

`storm.physics.world.World` äger kroppar, rumsligt index och
kontaktlösare. Använd `BodyId` med den värld som skapade handtaget.
Generationen skiljer kroppar som använder samma plats vid olika tider. `spawn` låser rotationen. `spawn_rigid` tar även en
kvaternion och låter dynamiska kroppar rotera. Spelet anropar
`step` i sin fasta tick och läser av position och orientering
för att uppdatera sina scennoder.

Bredfasen använder ett balanserat träd med axelriktade
avgränsningsboxar. Kontaktlösaren hanterar sfärer och orienterade
lådor. Den väljer en kontaktfläck på upp till fyra punkter och
löser normalimpulserna gemensamt för samma kontaktfläck. Kontakter
kan hålla ihop sovande öar. En impuls eller en
ändring av stödet väcker berörda kroppar. Kontinuerlig kollisionsdetektion
söker första kontakt längs translationen och sveper också roterande
lådor. `raycast` hittar närmaste träff längs ett segment.

När dynamiska kroppar stöder varandra under gravitation summerar lösaren
först lasten uppifrån och ned till stödet. Den fördelar varje föreslagen
impuls över de verkliga kontaktpunkterna och räknar ut kropparnas
provhastigheter. En hel kontaktö måste klara både normalvillkoret och
Coulombs friktionsvillkor innan hastigheterna används. Vid glidning,
studs eller otillräckligt stöd löser samma kontaktblock ön iterativt.
Kroppar på samma statiska golv kan tillhöra olika öar. Positionskorrigering,
integration och sömn följer sedan det vanliga fysiksteget.
Lösaren äger kontaktpunkterna i en återanvänd array. Varje kontaktpar anger
första punkt och antal, så att samma punkter används för stöd, friktion
och nästa stegs varmstart.

`storm.physics.step` finns för den fristående kroppssamling som
First light använder. Den vägen löser translation och spelets
enkelriktade plattformar. Båda ingångarna kan köras fönsterlöst.
[Fysikens mätprotokoll och provresultat](physics.md)

## 3. Scengraf och tillgångar

`storm.scene.Graph` lagrar hierarki, geometri, material och transformer i
ECS. Vid en hierarkiändring byggs traverseringsordningen om. Vid
propagering uppdateras världsmatriserna med föräldern före barnet.
Renderaren lånar statiska meshströmmar från den aktiva grafen och
lagrar deformerade strömmar för den aktuella bildrutan. Färg- och
skuggpasset läser samma strömmar.

När en grupp tas bort blir dess barn rötter med den tidigare
världstransformen omsatt till lokal TRS. Funktionen räknar från
lokala transformer och fungerar också före nästa propagering. Om en
kombination av icke-uniform skala och rotation ger skevhet representeras
den av en approximativ TRS med bevarad position.

`storm.assets` placerar glTF-modeller vid författat origo med filens
nodtransformer. Värden väljer placering och skala. Material kan dela
uppladdade texturer när bild, samplare och färgrymd matchar.
Uppladdningsresultatet äger sina unika grafikhandtag och kan frigöra dem
när grafen har slutat använda dem. Ett misslyckat anrop frigör det som
redan laddats upp.

`storm.scene.animation` samplar och blandar glesa spår för position,
rotation och skala och löser tvåleds-IK. glTF:s linjära rotationsspår
samplas med slerp och binds till noder med namn vid laddning.
`storm.scene.skinning` deformerar skinnad geometri för både skugga och
färg. Spel kan använda samma moduler för egen rigg och animering, som
Vallmos steg och tass-IK i Blomsterskogen.
[Klippsampling och IK](../packages/storm/src/scene/animation.ddr) · [Blomsterskogen](https://github.com/Mik-pe/blomsterskogen)

### 3.1. Scenfiler och redigeringskommandon

`storm.scene.codec` skriver JSON med formatnamnet `storm.scene`.
Nya dokument har version 2. Version 1 kan fortfarande öppnas och sparas
med sin tidigare version så länge grafen saknar de nya egenskaperna.
Dokumentet innehåller grafen och kan bära himmel och en aktiv kameranod.
Noder lagrar lokal position, rotation i radianer, skala, namn, synlighet,
föräldrarelation, material och geometri. Delade meshar, skinning och
kameraprojektion kan följa med. Nodindex får nya entitetshandtag vid
laddning. Storleksgränsen är 16 MiB.

En nod i version 2 kan bära en partikeleffekt med källfil, slumpfrö och
startsteg. Grafen äger nodens simulering. Vid filladdning delas avkodningen
av källfilen mellan instanserna. Scenrenderaren använder nodernas
världstransformer och samlar synliga partiklar från alla noder för gemensam
alfasortering och djuptest. [Effektformat och livscykel](partikeleffekter.md)

En nod kan ha en spelägd `role` och en lokal `collider`. Rollen är en
identifierare som spelet tolkar vid laddning. En kollisionssfär har
`radius` och en låda har tre `half_extents`. Formen kan redigeras och
sparas oberoende av vilken geometri som ritas. `storm.scene.collision`
omvandlar formen och nodens världstransform till en statisk fysikkropp.
En sfär kräver likformig världsskala. En låda kan ha olika skalor längs sina
axlar. En skjuvad form ger ett laddningsfel.

`codec.encode` och `codec.decode` arbetar med text och kan användas utan
filsystem och GPU. `scene.file.load` läser en fil och löser relativa
texturreferenser mot dess katalog. `scene.file.save` skriver filen
atomärt och räknar om textursökvägarna till den sparade filens katalog.
Bilder anges med en
källsökväg, samplare och vid behov bildindex i en glTF-tillgång.
`storm.assets.hydrate` laddar bildreferenser till värdens `gfx.Device`
och returnerar de unika handtag som värden ska frigöra. Om en uppladdning
faller frigörs de nya handtagen och grafens tidigare material finns kvar.
Ett material med en uppladdad textur behöver bära dess källreferens för
att kunna sparas.
Lästa dokument valideras innan en ny graf förses med GPU-resurser.

Studio använder samma typade redigeringskommandon för den grafiska
inspektören, CLI och MCP över loopback-TCP (`--editor-session`,
`--editor-mcp`, `--editor-command`). `editor_undo` och `editor_redo`
arbetar med sessionens kommandon. En ny redigering efter ångring ersätter
framåthistoriken. `editor_save` skriver scenens aktuella graf.
`editor_load` ersätter den aktiva grafen och tömmer historiken efter en
lyckad laddning. `editor_import_glb` lägger till en exporterad `.glb`-modell i
den aktiva scenen. Med `--server` och `--server-doc` kan Studio dessutom
ansluta direkt till en delad `storm-server`-instans för livesynkronisering med
andra agenter. First lights scenformat innehåller banregler och
simuleringskroppar och öppnas genom spelets egen ingång.

För samordnat fleragentsarbete finns paketet
[storm-server](../packages/storm-server). Servern (`--serve`, `--ctl`,
`--server-mcp`) håller flera scendokument och 3D-modeller i minnet med
kooperativa TTL-lås (`lease_*`), optimistisk samtidighetskontroll och
trefaldig fältsammanslagning (`scene_batch` med `ifRevision`), händelselogg
(`events_poll`), roll- och kollisionskontrakt (`contract_*`), rumsliga
förfrågningar (`spatial_*`), isolerade 60 Hz-fysiksandlådor (`sandbox_*`)
och varm offscreen-rendering (`scene_render` / `sandbox_render`).
[Användning av storm-server](../packages/storm-server/README.md)

För att skapa och redigera själva 3D-mesharna finns paketet
[storm-model](../packages/storm-model). Det håller delar i ett
polygonformat (trianglar, fyrhörningar och n-hörningar med semantiska
yttaggar) i `.stormmodel.json`, kompilerar normaler (`flat`, `smooth` eller
`auto` med veckvinkel) och MikkTSpace-tangenter till Storms vertexformat och
glTF 2.0 `.glb`, samt renderar förhandsvisningar via `gfx.Backend` utan att
känna till Metal eller Vulkan. MCP-servern `storm-model` och CLI:t delar
samma validerade verktygskatalog med atomära `model_batch`-transaktioner,
ångring/omgörning och en 2×2-turnaroundbild. [Användning av storm-model](../packages/storm-model/README.md)

## 4. Rendering

Rendergrafen kopplar en läsning till resursens senaste föregående
skrivare. Deklarationsordningen avgör ordningen vid lika beroenden.
Den kompilerade planen återanvänds så länge passuppsättningen är
densamma. Renderaren översätter pass till anrop genom `gfx.Device`.

Ljusvärdet sätts en gång med `set_sky` efter `start_frame → Ready`.
Skuggor och himmel får därmed samma solriktning. Ogenomskinlig geometri
testar och skriver djup. Transparent geometri sorteras bortifrån mot
kameran, testar djup och blandas utan djupskrivning. Vid FXAA eller
färgeffekter ritas scenen först till en färgtextur för ett fullskärmspass.
HUD och editor ritas ovanpå slutbilden i skärmens upplösning.
[Jämför kantutjämningen](kantutjamning.png)

`gfx` definierar mesh- och UI-vertexarnas attribut och offsets. Meshformatet
bär position, normal, UV och tangentram. Materialet bär fem texturer
för basfärg, metallic/roughness, normal, occlusion och emissivitet.
Samplare och färgrymd hör till bildens uppladdning. Basfärg och
emissivitet är sRGB. Övriga kartor är linjära. Atmosfärens miljökartor
ger diffus irradians och GGX-förfiltrerade reflektioner. Backendarna
använder gemensamma kubytbaser och BRDF-tabellen i `gfx.ibl`.
Motorn uppdaterar miljökartorna när ljusproben ändras. Ett projekt
kan ange en separat miljöprob i `Output` när den synliga himlen
ska styras oberoende.
[Grafikobservationerna om IBL](dogfood.md#uppföljning-ibl)

En nod kan märkas med `sightline_occluder`, vilket ärvs av barnen.
Projektet anger en siktlinje genom `gfx.MeshView`. Färgpasset tonar
bort blockerande fragment med ett skärmfast pixelmönster. Skuggpasset
använder hela geometrin. Backenden håller använda buffertar vid liv
tills GPU:n har läst dem, även om en växande UI-ström byter buffert
mitt i bildrutan.

### Indirekt ljus från scenen

En solbelyst yta reflekterar en del av ljuset i materialets färg.
En emissiv yta kan lysa upp sin omgivning även med solen släckt.
Storm beräknar diffus ljustransport i ett regelbundet rutnät i
världsrymden. Spel och Studio använder samma fält. Ogenomskinliga ytor
utanför kamerans synfält kan både belysa och skärma av ett rum.

I scenformat 2 anger `origin` den första probens mittpunkt, `spacing`
avståndet mellan prober i scenens enheter och `counts` antalet längs X,
Y och Z. Varje axel tillåter 2–32 prober, sammanlagt högst 4 096.
Lägg volymen kring mottagarna. Källor och reflektorer kan ligga utanför.

```json
{
  "format": "storm.scene",
  "version": 2,
  "indirect": {"origin": [-2.8, 0.08, -1.6], "spacing": 0.4, "counts": [15, 6, 9], "bounces": 2},
  "nodes": []
}
```

Utelämnat `bounces` ger en studs. Med två studsar kan ljus gå från en
dold panel via en matt reflektor till en yta som saknar fri sikt till
panelen. I Ljusschaktet lyser två paneler uppåt mot taket. Gör taket
svart för att bryta den vägen. I Dunder konfigureras båda lägena med
`Graph.set_indirect_lighting`. `Graph.set_indirect_volume` räcker för
standardläget och kan också ändra rutnätet i en befintlig volym.
`.None` eller ett utelämnat `indirect` stänger av beräkningen.

En studs använder 96 primärstrålar per prob. Två studsar använder 256
primärstrålar och fyra cosinusviktade riktningar vid varje giltig
första träff. En miss ger noll lokalt ljus.

Trianglarna för en statisk mesh har ett gemensamt sökträd även när många
instanser använder meshen. Ett andra träd håller instansernas utsträckning
i världen. En flytt ändrar instansens transform och det övre trädet.
En ändrad skelettpose uppdaterar den berörda instansens deformerade mesh.
Strålarna använder dessa träd för att hitta ytor och pröva fri sikt till
solen. Reflekterat ljus beror på materialets diffusa andel och emission.
Ljusberäkningen använder texturernas linjära medelvärden för basfärg,
metallic och emission. Himmelsljus och spegling beräknas separat.

Varje prob lagrar irradians och avståndsmoment i sex riktningar.
Vid en mottagande yta vägs upp till åtta prober samman. För glest
befolkade celler lägger renderaren även in referenser till överlappande
trianglar i atlasen. Materialshadern kan då pröva segmentet från
mottagaren till proben mot en faktisk väggkant eller öppning. En cell
med fler än 32 kandidater behåller de trianglar vars projektion täcker
minst en halv cellyta längs någon axel. Så kan en stor vägg fortfarande
skärma av ljuset bredvid en tät mesh. Övriga trianglar i den cellen
representeras av avståndsmoment. Om också de stora trianglarna
överstiger budgeten använder volymen den mjuka övergången även för dem.
Om tillägget skulle överskrida 4 096 texelrader används moment i hela
volymen. Fältet tonar ut över en halv cell vid yttergränsen. För att undvika synliga steg
vid gränsen mellan kompletta och överfulla celler interpolerar shadern
cellhörnens gemensamma täckning. Uppslaget görs en tiondels probavstånd ut
längs ytnormalen för att behålla stöd på krökta ytor. Segmentet för
siktprovet börjar fortfarande på mottagarytan.

En ny volym eller ett ändrat studstal ger en komplett atlas på första
bildrutan. Kamerarörelse återanvänder atlasen. Byten av ytmaterial,
solfärg och solstyrka använder sparade strålträffar. En vriden sol
kräver nya skuggprov. När geometri rör sig prövar motorn båda studsar
och solskuggorna mot instansernas gamla och nya utsträckning. En strålväg
kan återanvändas om träffen fortfarande gäller och ingen flyttad instans
kan ha kommit emellan. Samma flyttar avgör vilka cellers triangellistor
som behöver uppdateras.

Vid två studsar kastar schemaläggaren ett glest rutnät av kamerastrålar.
De träffade ytorna ger vikt åt proberna på ytornas framsidor. Prober som
bidrar till bilden och vars tidigare ljusstarka strålvägar berörs av
rörelsen kommer först. För en rörlig ljuskälla uppskattas förändringen
i infallande ljus vid proben och vid ett urval av dess diffusa träffytor.
Synliga föremål delar på de första uppdateringarna, så att exempelvis ett
stort golv och en liten porslinsyta båda kan reagera. En del av arbetet
går i turordning så att även skymda ytor får rätt ljus. Varje vald prob
använder hela sitt strålunderlag. En begärd skärmbild färdigställer
hela fältet direkt.

`dunder run tools/indirect-response/src/main.ddr` flyttar en lucka i
Ljusschaktet och jämför varje renderad ruta med en full tvåstudsbild
från samma kameraposition och objektläge. Provet mäter bildfelet på
ett stillastående porslinsklot samt en kontroll i den andra kammaren.
Det följer också en bana där luckan flyttas varje ruta. Därefter körs
samma typ av bildprov på Studios materialstudie med tre lampförflyttningar.
Slutbilden måste matcha den fulla beräkningen byte för byte åtta rutor
i följd.

I Ljusschaktet med 810 prober gav två olika luckförflyttningar sin första
synliga ändring i ruta 1 på både Apple M5 och Intel Iris Plus. Efter två
rutor hade 49 respektive 56 procent av porslinets ursprungliga bildfel
försvunnit. Båda nådde bestående 90 procent senast i ruta 5. På
`54499e6` syntes den första ändringen i ruta 237 och båda nådde 90
procent i ruta 329. Under en bana med 14 förflyttningar jämförs varje
ruta med sin egen färdiga referens.

I Studios startscen rör sig i stället själva lampan över kalkstenen. På
Apple M5 vid 1280 × 800 hade porslinet fått 53–63 procent av sitt
slutliga färgskifte i andra rutan. Över två långa flyttar och en kort
nåddes bestående 90 procent i ruta 3–5. Med fem upprepningar per flytt
var mediantiden till första GPU-färdiga ruta 6,3–7,8 ms och till
90 procent 15–30 ms utan väntan på skärmuppdatering. Hela bilden
matchade den kalla målbilden efter 23–25 rutor.

`dunder run tools/bench-indirect.ddr -- --motion-two` mäter CPU-tiden när
en vägg flyttas i ett rum med upp till 34 272 ritade trianglar.
`--local-two` mäter återhämtningen i probfältet kring väggen och tiden
tills hela atlasen är byteidentisk med en ny beräkning. När väggen
flyttades 45 cm i det täta rummet med 400 prober krävde hela atlasen
78 uppdateringsrutor, jämfört med 222 på `54499e6`. På M5 tog de
78 uppdateringarna sammanlagt 0,41 s CPU-tid utan bildrutepacing.

Efter ett nativebygge till `build/storm` körs de statiska bildproven med
`dunder run tools/check-indirect-lighting.ddr -- ./build/storm build/qa/lighting`.

[Diffus ljustransport och sampling](https://pbr-book.org/4ed/Light_Transport_I_Surface_Reflection/Path_Tracing) ·
[DDGI och synlighetsviktning](https://jcgt.org/published/0008/02/01/) ·
[RTXGI-DDGI](https://github.com/NVIDIAGameWorks/RTXGI-DDGI) ·
[Lumens representation av scenen](https://dev.epicgames.com/documentation/en-us/unreal-engine/lumen-technical-details-in-unreal-engine)

![Två rum med samma sol och kamera. Till vänster används direktljus. Till höger färgar golvet kulan och väggen med en indirekt studs.](indirekt-ljus-jamforelse.png)

## 5. Plattformsgränsen

`tools/vk.ddr` läser Khronos `vk.xml` och genererar prototyper,
C-poster med `new()`-fabriker och en uppsättning enums. Generatorn
vägrar okända fält- eller returtyper med typen och anropsplatsen.
I `@c_layout` översätts enums till rätt heltalsbredd vid gränsen.
Storms värden, som blend-läge, vertexlayout och bildövergångar, hör
till Vulkan-backendens `records.ddr`. Se fynd 43–52 och 73 i
[dogfoodloggen](dogfood.md).

Metal-backenden använder typade anrop genom Objective-C:s runtime.
Selektorer, numeriska värden och `@c_layout`-poster verifieras mot
SDK:t. Shaderkällan bäddas in och kompileras av systemet vid öppning.
Vulkan använder incheckad SPIR-V från `tools/shaders.ddr`. Skillnader
som disposition av konstanter och lagring av skuggdjup hör till
respektive backend.
[Grafikobservationer på macOS](dogfood.md#grafikobservationer-på-macos-metal)

## 6. Agentprotokoll och kapabiliteter

`storm-mcp` hanterar initialisering, JSON-RPC-meddelanden, verktygslistan
och validering mot verktygens JSON-scheman. `protocol.new` får namn,
katalog och instruktioner och ger ett fel om katalogen är ogiltig.
`protocol.handle` tar en funktion som utför det validerade anropet.
Värden äger sessionens spel- eller editortillstånd och returnerar ett
JSON-objekt, text eller en bild genom `protocol.Content`. First light,
`storm-model`, Studio och `storm-server` registrerar egna kataloger och
delegerar renderingen till den sammansatta värden.
[MCP-protokollet](../packages/storm-mcp/src/protocol.ddr)

Både `storm-server` (`--serve` / `--ctl` / `--server-mcp`) och Studios
redigeringssession (`--editor-session` / `--editor-mcp` / `--editor-command`)
kommunicerar över lokal loopback-TCP NDJSON (`server.transport`) med en
64-teckens hex-token, atomär privat slutpunktsfil och rådgivande POSIX
`flock`-låsning. Studio pollar anslutna editor-klienter icke-blockerande
varje bildruta och kan dessutom kopplas live mot en delad `storm-server`
via `--server` och `--server-doc`.

Ett manifest ger Dunder-kapabiliteter vid beroendet. `storm.math`,
`storm.ecs`, `storm.time`, `storm.physics` och `storm.scene` är rena moduler.
`storm.scene.codec` kodar scener i minnet utan kapabiliteter.
`storm.scene.file` behöver `filesystem` och `storm.app` använder även
`stdio`. `storm-server` och `storm-studio` deklarerar `network` för
loopback-TCP-transporten samt `filesystem`, `stdio` och `unsafe` (för
POSIX `flock`). De inbyggda backendpaketen får sina FFI-grants vid
programmets sammansättning. MCP-protokollet behöver `stdio`.
Verktygens filanrop och grafikresurser ägs av appen som registrerar
verktygen.
[Manifestet för referensappen](../dunder.toml)

Ett fristående fönsterlöst prov kunde koda och läsa samma scen i
minnet utan grants. Ett filprov gav `E5002` med samma tomma grantlista
och gick igenom med `filesystem`. Fynd 133 dokumenterar en
ordningskänslig transitiv variant i Dunder 1.0.0.
[Dogfoodloggen](dogfood.md)

## 7. Verifiering

`tools/check.ddr` härleder programrötter och sviter ur katalogerna.
Det typkontrollerar varje rot med `--unused-functions`, underkänner
varningar och kontrollerar att varje testmodul med `@test` importeras.
Kör dessutom `dunder test` i reporoten och i varje paket.

Renderaren kan provas med en minnesenhet och en separat `FrameSource`.
Metals `tools/selftest.ddr` läser pixlar och provar fönsterhändelser.
Båda paketen har en `tools/selftest-rhi.ddr` som provar samma
publika kontrakt med bildläsning. Vulkans `tools/selftest-ui.ddr`
provar också samtidiga enheter, en värdägd yta med `-- --surface`
och det inbyggda fönstret med `-- --window` i en grafisk session. `dunder check --target x86_64-linux` typkontrollerar Vulkan
från en Mac. En pixeljämförelse kräver en körning på målplattformen.

`tools/bench-frame.ddr` har mätfall för scenträdets propagering och
editorns omritning. På Apple M5 tog 4 000 omritningar av materialstudiens
gränssnitt 0,548 ms per bildruta i median över fem körningar, jämfört med
0,975 ms i version `471e09e`. Canvas återanvänder det allokerade utrymmet
för hörndata mellan bildrutorna. Mätningen omfattar CPU-arbetet för UI.
Budgeten för en från-scratch-byggnation mäts separat med `tools/build-time.ddr` på Mikparchy.
[Projektregler](../AGENTS.md) · [Kvarvarande arbete och mätningar](next-steps.md)
