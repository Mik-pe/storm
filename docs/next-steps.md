# Nästa steg

Storm har en återanvändbar motor, Studio för scenredigering och First light
för provspelning. Spel kan använda samma spelloop, grafik och tillgångar
med egen kamera, HUD och simulering. Se [arkitekturen](design.md) och
[Blomsterskogens provspelade rutter](https://github.com/Mik-pe/blomsterskogen/blob/main/docs/spel.md).

## 1. Scenredigering

Studio sparar en graf som ett versionsmärkt scendokument och kan öppna
det igen. Redigeringskommandon har ångring och omgörning inom sessionen.
Bevara det beteendet när nästa projekt tillför fler redigerbara
egenskaper. Verifiera med en sparad scen som också öppnas i en ny process.
[Scendokument och redigeringskommandon](design.md#31-scenfiler-och-redigeringskommandon)

## 2. Byggtid och verifiering

Mät en från-scratch-byggnation med `dunder run tools/build-time.ddr` på
Mikparchy. Budgeten är 20 sekunder. Skriv kompilatorversionen vid varje
mätning och mät före och efter när ny kod nås från huvudprogrammet.

Den konsoliderade koden på `4a412a7` byggde på **732 ms** på Mikparchy
med Dunder **1.0.0**. Alla 393 egna tester passerade på både Linux och
macOS. Metals självtest gick också igenom. En sparad Studio-scen med
21 noder och 1 509 248 byte gav samma bild före och efter återläsning
på respektive plattform.

Mätningen före paketbytet gav **685 ms** på Mikparchy med Dunder **1.0.0**
efter att de gamla widgetfunktionerna tagits bort. Med Dunder **0.13.1**
gav `a6e6954` **8 980 ms**. Med **0.12.0** mättes bland annat **18 385**
och **18 395 ms** på `e264590`. Träden och kompilatorernas delmått skiljer
sig mellan de mätningarna.
[Byggmätningar före paketbytet](https://github.com/Mik-pe/storm/blob/7ec5729e2acbc3a68524b3544fe43d28f6293fea/docs/next-steps.md#byggtid-på-mikparchy)

Grafikändringar behöver en bild från vardera backenden när de rör ett
gemensamt pass. `dunder check --target x86_64-linux` från en Mac täcker
typkontrollen. Låst Wayland fungerar för fönsterlös capture. För
musinteraktion och synliga fönster behövs en olåst session.
[Grafikobservationerna från Mikparchy](dogfood.md#grafikobservationer-på-mikparchy)

## 3. Texturer

1. Bygg mipkedjan i Metals texturuppladdning och verifiera en förminskad
   modell med bildprov. Vulkan genererar redan mipnivåer vid uppladdning.
2. Utöka `gfx.Sampler` med självständig T-omslutning när en tillgång
   behöver den. Lägg till anisotropi när ett bildprov visar behovet
   och låt enheten avgöra tillgänglig filtrering. Stöd fler UV-uppsättningar
   först med en fil som använder dem.
3. Profilera JPEG-avkodning på en stor verklig bild. En historisk mätning
   av 2048 × 2048 tog 5,9 s. Huffmanbitläsning och IDCT är mätpunkterna
   för en jämförelse med samma fixtur och referenspixlar.
   [Uppmätt avkodning och testfixturer](https://github.com/Mik-pe/storm/blob/7ec5729e2acbc3a68524b3544fe43d28f6293fea/docs/next-steps.md#3c-klart-gltf-bilder-och-material-landat-2026-11-25)

`KHR_materials_pbrSpecularGlossiness` har ersatts av senare glTF-material.
Filer som kräver den extensionen får ett laddningsfel med namnet.
[glTF:s materialmodell och extensions](https://registry.khronos.org/glTF/specs/2.0/glTF-2.0.html#materials)

## 4. glTF-scener

Importera skelettets ledhierarki och vilotransformer så att importerade
rotationsspår får noder att binda till. Ge sedan translation och skala
egna spår med samma namnupplösning och poseringsflöde. Prova en skinnad
modell med animation i Studio och i båda renderingspassen.

En glTF-kanal ersätter en lokal komponent. Rotationsspåren samplas med
kvaternions-slerp och översätts till grafens Eulerrepresentation. Läsaren
vägrar nycklar och segment som når grafens gimbalgräns. Undersök
importen av bindposer separat eftersom filens vilopose kan ligga vid
gränsen utan att leden har något rotationsspår.

Katlas `Fox.glb` är utgångspunkt för verifieringen. Mätningen
2026-11-28 hittade 20 rotationskanaler och en translationskanal i vart
och ett av tre klipp. Rotleden har en vilopose vid −90° pitch.
Kvaternions-slerp per bildruta gav största vinkelfel 0,024° i det
tidigare jämförelseprovet. Villkor för `STEP`, `CUBICSPLINE` och
morfvikter avgränsas med faktiska filer.
[GlTF 2.0 och animation](https://registry.khronos.org/glTF/specs/2.0/glTF-2.0.html#animations) · [Mätning av Fox.glb](https://github.com/Mik-pe/storm/blob/7ec5729e2acbc3a68524b3544fe43d28f6293fea/docs/next-steps.md#4-gltf-scener)

## 5. Instancing

Först bevaras geometriindex från glTF hela vägen till GPU:n.
`gfx.Geometry` beskriver vertexströmmen och en eventuell lista med
`u32`-index. `storm-vk` har de genererade kommandona för att binda
indexbuffert och rita indexerat. Renderarens kontrakt för mesh- och
skuggpasset ska ta `&Geometry` så att samma resurs går till båda passen.

1. Låt geometri bäras genom scenens meshtabell, renderarens
   bildruteströmmar och uppladdningsbudget. `gfx.geometry_bytes`
   räknar dit både vertex- och indexbyte.
2. Låt båda backendarna välja ritsätt utifrån `Geometry`. Vid indexerad
   ritning driver indexantalet kommandot. Kontrollera geometriindex
   mot vertexantalet, håll indexoffseten justerad till fyra byte och
   använd vanlig ritning när indexlistan är tom.
3. Låt glTF-läsaren bredda källans index till `u32` och behålla
   ordningen. Geometri med plana normaler eller andra attribut som
   tillhör hörnen kan fortfarande behöva en expanderad ström. Jämför
   en indexerad Helmet-bild med motsvarande expanderade bild
   pixel för pixel. Mät även uppladdade byte per pass.
4. Gruppera kompatibla ritposter efter mesh och material. Lägg
   modellmatriser i en instansbuffert och rita en gång per grupp
   i de ogenomskinliga passen. Utvärdera culling per grupp. Bevara
   sortering av transparent geometri.

Probe 2026-11-29 mätte **36 745** källvertexar och **151 770** efter
expansion, en faktor **4,13**. DamagedHelmet gick från ungefär 0,7 MB
källvertexar till 2,2 MB uppladdade vertexar per pass före implementationen
av indexvägen. En referensbana med 128 likadana sfärer hade cirka 2,95 MB
per pass, varav 23 KB var unik geometri. Mät efter indexvägen om ett
smalare internt indexformat tillför en meningsfull vinst.
[Indexmätning och instansfall från 2026-11-29](https://github.com/Mik-pe/storm/blob/7ec5729e2acbc3a68524b3544fe43d28f6293fea/docs/next-steps.md#5-instancing)

## 6. Backend och presentationsytor

- Prova vänsterklick i Studio och högerdrag för muslook i ett olåst
  Linux-fönster. Plattformsöversättningen av musknappar har ett
  headless-test. Den verkliga händelsevägen kräver ett fönster.
- Bekräfta riktningen för högerdrag i AppKit med verklig musrörelse.
  Metals självtest täcker bland annat klick, storleksändring, orientering
  och djupordning.
- Gör SDK-kontrollen för Metal-selektorer körbar som ett Dunder-verktyg
  i repot. SDK:ts deklarationer är referensen.
  [Metal-observationerna](dogfood.md#grafikobservationer-på-macos-metal)
- Fortsätt låta Vulkan föra vidare koden från misslyckade anrop som
  `Option<VkResult>` med stegets namn. Bildfabrikerna ska städa de
  handtag de redan skapat om allocate eller bind faller.
  [FFI-fynden i dogfoodloggen](dogfood.md)
- Lägg till ett litet RHI-exempel som öppnar en presentationsyta och
  ritar en figur. Det fönsterlösa exemplet provar scen, ECS och text.

## 7. Fler ljus

`set_sky` ger en ljuspost per bildruta. Flytta delade värden som
kameraposition och skuggflagga till motsvarande bildrutestate.
Utöka sedan den gemensamma ljusposten med en ljusarray. Börja med ett
pixelprov där två ljus kan påverkas oberoende och behåll ett prov för
den befintliga solen.

Motorn bygger om miljökartorna när ljusproben ändras. De innehåller
himmel och en markton. Mät kostnaden över tid för en rörlig sol.
Lokala reflektioner kräver en provscen med geometri som syns i
reflektionen.

## 8. Input

Lägg till handkontroll när en provbana har en definierad styrning och
kan testas med en fysisk kontroll. Låt respektive `gfx.FrameSource`
översätta händelserna till gemensamma indata och låt projektet äga
bindningarna. Modellera tangenthändelser som ECS-komponenter om ett
spels system behöver behandla dem där.

## 9. Övrig grafisk QA

- Utred bandningen i molnkanterna med en reproducerbar capture.
  Bilden behöver isolera efterbehandlingen och molnens alfa.
- Prova överlappande transparens innan en annan transparensmetod
  väljs. Dagens djup- och blandningsordning är beskriven i
  [renderingsarkitekturen](design.md#4-rendering).
- Studio kan visa en bild i golvets befintliga UV-område.
  En upprepad golvtextur behöver skala per yta i materialet.

## 10. Fysik

Glesa aktiva kroppar och rotationslåsta kroppar i vila når de
uppsatta p95-målen på båda maskinerna. Det aktiva provet med
384 fritt roterande lådor tar längre än ett tick vid 60 Hz på
Mikparchy. Nästa prestandasteg är att minska den kostnaden och
bevara stapelns höjd, inträngning och drift. Kör om både aktiva
och sovande prov efter en ändring i kontakt- eller sömnreglerna.
[Fysikens mätningar och kvalitetskrav](physics.md)
