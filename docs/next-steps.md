# Nästa steg

Storm Arcade använder motorn i tolv spel. Beacon och Marble läser
spelroller och kollisionsformer från Studio. Rally, Vindöar och Night
Orchard kan binda om knappar och spela upp logiska handlingar.
[Redigera en bana](../examples/arcade/banor.md) · [Spela in en omgång](../examples/arcade/README.md#egna-knappar-och-inspelade-omgångar)

**Mät hela signalkedjan i Pulse Relay.** Spelet schemalägger nu tonerna och
bedömer träffar på samma ljudklocka. Knapptryck får sin tid när spelet
pollar indata. Mät fördröjningen från fysisk knapp och hörbart slag med
trådbunden utgång och Bluetooth innan en kalibrering införs.
[Mixern och ljudklockan](../packages/storm-audio/README.md)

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

Med Dunder 1.0.0 tog bygget på Mikparchy **1 340 ms** före ändringarna
(`b969a15`) och **1 265 ms** efter dem (`90e644c`). Alla **689 egna
tester** passerade i elva sviter på både macOS och Linux. Samma
Studio-sparade banor gav en blockerad puls i Beacon och ett fall i
Marble på båda backendarna. Den konverterade Beacon-banan gav en
byteidentisk bild med originalet på respektive plattform.
[Kör om spelproven](../examples/arcade/README.md#verifiera)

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
Mät hur snabbt ett rörligt föremål får rätt tvåstudsljus när bara en
liten del av en stor probvolym förändras. På täta ytor används ännu
avståndsmoment för synlighet. Lokala speglingar kräver en provscen där
geometri syns i reflektionen.
[Tvåkammarprovet](../examples/lighting/indirect.storm.json) · [Ljusschaktet](../examples/lighting/ljusschakt.storm.json)

## 8. Input

Spelens inspelningar lagrar vilken ruta ett klick aktiverade. Värdens
indataprov innehåller däremot den senaste pekarpositionen. Prova ett
klick följt av en förflyttning innan nästa simuleringstick och bevara
klickets position hela vägen från fönsterhändelsen.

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

384 vakna, fritt roterande lådor klarar 60 Hz på Mikparchy. Nästa
fysikprov är det första kontaktticket när en hel hög faller tre meter.
Mät hörnens inträngning före och efter korrigering samt kostnaden för
kontinuerlig kollisionsdetektion med samma ingångsposer.
[Fysikens mätningar och kvalitetskrav](physics.md#stöd-per-kontaktö-vid-60-hz)
