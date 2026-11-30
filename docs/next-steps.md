# Nästa steg

Storm Arcade använder motorn i tolv spel. Följande tre steg kommer från
arbete som spelen i dag själva utför eller som de ännu saknar.
[Kör spelen](../examples/arcade/README.md) · [Bygg ett eget spel](spelutveckling.md)

1. **Ge rytmspel en ljudklocka.** Pulse Relay bedömer slag vid 60 Hz och visar
   resultatet visuellt. Börja med uppspelning av ett kort ljud på en bestämd
   samplingsposition. Mät avvikelsen mellan hörbart slag och registrerat
   knapptryck på båda plattformarna, även efter paus och återupptagning.
2. **Låt Studio redigera spelroller och kollisionsformer.** I Beacon ger
   nodnamnen sfärer och sköldar sina roller. Marble skapar sin fysikvärld
   från banans geometri i kod. Prova typade egenskaper i scendokumentet på
   båda spelen. Flytta en sköld eller luta en ramp i Studio, spara, och
   verifiera både den nya bilden och det ändrade utfallet i simuleringen.
3. **Låt spelen binda och spela in handlingar.** Rally och glidflygning
   lagrar tangentsekvenser för sina banor. Tornförsvaret använder både
   pekare och tangenter. Prova ombindning och uppspelning genom att köra
   samma styrsekvens med olika fysiska knappar och jämföra slutresultatet.

## Längre kampanjer

Nattpost läser sex kapitel från disk och håller hela berättelsegrafen i
minnet. Köp inte kortare laddtid med mer komplexitet förrän en faktisk
kampanj behöver det. Kör `dunder run tools/bench-story.ddr` från reporoten
för att skilja kompilering av manuset från kostnaden per vägval.

Nästa spelprov är ett uppdrag i en 3D-bana som kan klaras i två ordningar.
Låt ett möte i världen sätta en berättelseflagga, byt bana, spara och
återuppta före nästa möte. Kontrollera att dialogen och den synliga världen
återger samma beslut. Prova också en uppdatering där den scen spelaren
sparat i har ersatts. I dagens format behöver utgivaren bevara scen-id:t.
[Nattposts manus och sparformat](../examples/nattpost/README.md)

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

Mätningen på `00829b8` med Dunder 1.0.0 gav **1 423 ms** för Storm på
Mikparchy. Alla **614 egna tester** i roten, paketen och exempelprojekten
passerade på både macOS och Linux. Arcades tolv slutlägen har dessutom
verifierats med tre bilder per spel på vardera backenden.
[Tidigare mätningar](https://github.com/Mik-pe/storm/blob/897b340/docs/next-steps.md#2-byggtid-och-verifiering) · [Kör om spelproven](../examples/arcade/README.md#verifiera)

Grafikändringar behöver en bild från vardera backenden när de rör ett
gemensamt pass. `dunder check --target x86_64-linux` från en Mac täcker
typkontrollen. Låst Wayland fungerar för fönsterlös capture. För
musinteraktion och synliga fönster behövs en olåst session.
[Grafikobservationerna från Mikparchy](dogfood.md#grafikobservationer-på-mikparchy)

## 3. Texturer

1. Utöka `gfx.Sampler` med självständig T-omslutning när en tillgång
   behöver den. Lägg till anisotropi när ett bildprov visar behovet
   och låt enheten avgöra tillgänglig filtrering. Stöd fler UV-uppsättningar
   först med en fil som använder dem.
2. Profilera JPEG-avkodning på en stor verklig bild. En historisk mätning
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

Båda backendarna kan behålla indexerad geometri på GPU:n och dela
uppladdningen mellan färg- och skuggpasset. Studio förbereder statiska
meshar efter glTF-import och när den öppnar en scenfil. Instanser delar
ägarens geometri. Skinning kan fortfarande skicka den deformerade
vertexströmmen för den aktuella bildrutan.

1. Minska arbetet vid import genom att bära glTF-filens index hela vägen
   från accessor till uppladdning när normaler och tangenter tillåter det.
   Idag bygger importen en expanderad CPU-ström som kan indexeras på nytt
   vid uppladdningen. Jämför minne, laddtid och bild för DamagedHelmet.
2. Gruppera kompatibla ritningar efter mesh och material. Lägg
   modellmatriser i en instansbuffert och rita en gång per grupp i
   de ogenomskinliga passen. Bevara sorteringen av transparent geometri.

Probe 2026-11-29 mätte **36 745** källvertexar och **151 770** efter
expansion, en faktor **4,13**. DamagedHelmet gick från ungefär 0,7 MB
källvertexar till 2,2 MB uppladdade vertexar per pass före implementationen
av indexvägen. En referensbana med 128 likadana sfärer hade cirka 2,95 MB
per pass, varav 23 KB var unik geometri. Mät efter indexvägen om ett
smalare internt indexformat tillför en meningsfull vinst.
[Indexmätning och instansfall från 2026-11-29](https://github.com/Mik-pe/storm/blob/7ec5729e2acbc3a68524b3544fe43d28f6293fea/docs/next-steps.md#5-instancing)

## 6. Backend och presentationsytor

- Bekräfta riktningen vid högerdrag för muslook i ett Linux-fönster.
  Scenurval, inspektörens reglage och fönsterstorlek har provats med
  pekarhändelser i ett Wayland-fönster på Mikparchy.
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
