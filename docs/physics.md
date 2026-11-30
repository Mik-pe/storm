# Fysik

Storm simulerar i meter och sekunder. Prestandamålen gäller ett
fysiksteg vid 60 Hz, med en tråd, utan grafik, tillgångsladdning eller
scenpropagering i det mätta intervallet. Mät varje maskin separat.

## Använd fysikvärlden

Importera `storm.physics.world` i ett fönsterlöst program eller i spelets
fasta uppdatering. Kroppens form måttsätts med radie eller halvutsträckning.
Massa noll ger en statisk kropp. `body` och `orientation` läser av
simuleringens tillstånd genom kroppens generationshandtag. Använd
handtaget med den värld som skapade det. Spelet kan använda tillståndet
till sina scennoder och sin interpolation.

```dunder
import storm.math as math
import storm.math.quat
import storm.physics as physics
import storm.physics.world as physics_world
import storm.time as clock

fn main() -> i32 {
    mut world := physics_world.World::new(math.vec3(0.0, -9.81, 0.0))
    ball := world.spawn(physics.sphere(math.vec3(0.0, 4.0, 0.0), 0.5, 1.0))
    assert(world.contains(ball))
    for _ in 0..60 { _ := world.step(f32(clock.TICK_SECONDS)) }
    position := world.body(ball).unwrap().position
    assert(position.y < 4.0)
    query := physics.sphere(position, 0.1, 0.0)
    mut overlaps: []physics_world.BodyId = []
    world.overlaps(&query, quat.identity(), &mut overlaps)
    assert(overlaps.len == 1 && overlaps[0] == ball)
    0
}
```

Använd `spawn_rigid` med en kvaternion för fri rotation. `impulse_at`
applicerar en impuls vid en punkt i världens koordinater. `raycast`
tar startpunkt och förflyttning och ger närmaste segmentträff.
`overlaps` tar en referenskropp, orientering och en resultatlista.
Den ersätter listan med handtagen till de kroppar som berör eller
överlappar referenskroppen. Frågan omfattar även statiska och sovande
kroppar. En ogiltig referenskropp ger en tom lista.
`step` returnerar kandidater, kontaktpar och antal vakna och sovande
dynamiska kroppar. `set_sleep_enabled(false)` håller de dynamiska
kropparna vakna, exempelvis när du vill mäta arbetet med aktiva kontakter.

## Prestandamål

```sh
dunder run tools/bench-physics.ddr -- all world --no-sleep
dunder run tools/bench-physics.ddr -- floor-1024 world
dunder run tools/bench-physics.ddr -- rigid-pile-384 world --no-sleep
dunder run tools/bench-physics.ddr -- mixed-16384 world --no-sleep
```

Bygget av det fristående benchmarkprogrammet tog 0,249–0,251 s
i tre kalla byggen på Mikparchy med Dunder 1.0.0.
[Benchmarkprogrammet](../tools/bench-physics.ddr)

| Prov | Dynamiska kroppar | Mål för p95 per tick |
| --- | ---: | ---: |
| Glesa aktiva lådor | 1 024 | < 2 ms |
| Glesa aktiva lådor | 4 096 | < 4 ms |
| Lådor i vila på ett statiskt golv | 1 024 | < 1 ms |
| Vakna staplar med fri rotation, tidig och sen fas | 384 | < 16,67 ms |

Mät också lodräta rader med samma antal aktiva lådor. Kropparna i en
rad delar x- och z-intervall, så provet visar hur bredfasen hanterar
separation längs den tredje axeln. 64 staplar med sex lådor vardera
redovisar kostnaden för 384 kroppar med många kontakter. Det roterande
provet använder samma staplar med växelvis ±0,12 radianers rotation
runt y-axeln och fri vinkeldynamik.

Det kalla första steget mäts separat från skapandet av världen. Värm upp
steg 2–6. Mät varje tick i intervallet 7–37 för den aktiva fasen.
För golv och kompakt volym mäts också tick 181–241 efter sättning.
Redovisa median och p95 i varje fönster samt hur många kroppar som
är vakna respektive sovande under mätningen. Ett prov kan fortfarande
vara aktivt när det når det senare fönstret.

Jämför samma formmått, massor, friktion, gravitation, startlägen,
insättningsordning och tidssteg på samma maskin. Klockan mäter
fysikanropen. Läs ut rörelse, kontakter och vila utanför det mätta
intervallet. Separera körningar med låst rotation från körningar
där kropparna kan rotera. Jämför tid i viloläge med samma inställning
för sömn och läs av att kropparna har somnat.

För Bullet-jämförelsen används version 3.25, låst till
`2c204c49e56ed15ec5fcfa71d199ab6d6570b3f5`. Redovisa
solverinställningar, kollisionstoleranser och eventuell skillnad i
modellering tillsammans med tiderna.
[Bullet 3.25](https://github.com/bulletphysics/bullet3/releases/tag/3.25)

## 384 vakna lådor med fri rotation

Målet för `501ba69` var att sänka p95 för ett helt steg med minst 10 % i tidig eller sen fas mot `7d21e47`. Sömn var avstängd. Mikparchy körde två serier med sju växlade körpar vardera på logisk CPU 2. Den andra serien började med den andra versionen. På Apple M5 körde vi sju par. Tabellen visar medianen av körningarnas p50 respektive p95 med Dunder 1.0.0.

| Maskin och fas | p50 före → efter | p95 före → efter | Minskning av p95 |
| --- | ---: | ---: | ---: |
| Mikparchy, tidig | 21,51 → 19,48 ms | 23,02 → 20,65 ms | 10,3 % |
| Mikparchy, sen | 20,57 → 18,65 ms | 21,54 → 19,95 ms | 7,4 % |
| Apple M5, tidig | 6,81 → 5,71 ms | 7,13 → 5,98 ms | 16,2 % |
| Apple M5, sen | 6,51 → 5,43 ms | 6,66 → 5,59 ms | 16,1 % |

På Mikparchy sjönk tidig p95 med 9,6 % och 12,0 % i de två serierna. För sen p95 var minskningen 11,0 % och 7,3 %. Båda faserna överskred 16,67 ms vid den mätningen. Det sena golvprovet med 1 024 sovande kroppar tog 0,053 µs p95. För 4 096 glesa vakna lådor steg p95 från 1,52 till 1,60 ms i kontrollserien.

Vid `501ba69` avbröt kontaktlösaren bakåtsubstitutionen så snart en kontaktpunkt behövde en negativ normalimpuls utanför toleransen. En lådas tre rotationsaxlar delar nu nio kvaternionprodukter. För en klippt kontaktyta med upp till åtta hörn ryms triangelareorna i 21 värden. Samma fyra punkter väljs i samma ordning.

Position, orientering och hastigheter för alla 385 kroppar, inklusive golvet, gav identiska flyttalsbitar för vart och ett av 241 tick på båda maskinerna. Alla sex lager höll, med samma största inträngning på 7,74 mm i den sena fasen. First light, Marble, Beacon och Breakout gav byteidentiska spelspår över 9 511 tick. Sju Metal-bilder matchade också.

Vid `316b66e` kräver lösaren att varje aktiv normalimpuls är minst
noll. Toleransen gäller separationshastigheten vid inaktiva kontakter.
För en lätt kropp kunde den gamla impulstoleransen ge dubbla den
avsedda hastighetsändringen. Vid tick 241 minskade största inträngningen
från 7,74 till 2,82 mm och höjdavvikelsen från 11,26 till 8,40 mm.
Största horisontella driften ökade från 53,43 till 59,55 mm. Alla sex
lager hade kvar sina 64 lådor.

Fem växlade körpar på Mikparchys logiska CPU 2 med Dunder 1.0.0 gav
medianen 28,12 → 28,90 ms för tidig p95 och 27,06 → 27,59 ms för sen
p95 mot `b969a15`. På Apple M5 gav nio par 5,98 → 5,91 ms tidigt och
5,58 → 5,52 ms sent. Korrigeringen förbättrar kontaktlösningen.

### Stöd per kontaktö vid 60 Hz

På Mikparchys logiska CPU 2 kördes fem växlade par för varje jämförelse.
Tabellen visar medianen av körningarnas p95 för hela `World.step`.
Alla 384 lådor var vakna genom provet och varje lager hade kvar 64 lådor.

| Jämförelse | Tidig p95 (ms) | Sen p95 (ms) |
| --- | ---: | ---: |
| Storm `3657348` → `1ff4092`, installerad Dunder 1.0.0 | 20,61 → 9,64 | 19,10 → 10,44 |
| Storm `1ff4092`, Dunder `4c219c2` → `7c0491c` | 9,85 → 6,75 | 10,79 → 7,39 |
| Endast tätare lagring av kontaktpunkter, Dunder `7c0491c` | 6,58 → 6,45 | 6,87 → 6,70 |
| Hela ändringen, Storm `3657348` med Dunder 1.0.0 → Storm `28a9b6d` med nya Dunder | 21,29 → 6,54 | 19,64 → 6,66 |

Dunder `7c0491c` och `f2c888b` gav byteidentiska Linuxbinärer för slutprovet.

Vid tick 241 sjönk största inträngningen från 2,82 till 0,44 mm och
sidodriften från 59,55 till 0,74 mm. Ett separat prov projicerade
hörnen i dubbelprecision. Rörliga öar som avvisade stödimpulsen
behöll samma kroppstillstånd som den iterativa lösaren på samma
kontaktgeometri. First light, Marble, Beacon och Breakout gav samma
8 470 tick som `3657348`. I ett separat tremetersfall trängde det
lägsta hörnet 181 mm in i golvet under första kontaktticket, mot
161 mm i basen. Högarna hade då olika poser. Båda återhämtade sig
till mindre än 5 mm vid tick 1 800.

Vi körde också Jolt 5.7.0 och Box3D `01a9785` på Mikparchy med samma
startposer, en tråd och sömn av. Jolt med åtta hastighets- och åtta
positionsiterationer, 1 mm penetrationstolerans och noll konvexradie gav
2,24/1,35 ms p95. Box3D med fyra delsteg, 5 mm tolerans och återanvända
kontakter gav 0,71/0,72 ms. Sen maximal inträngning var 1,01 respektive
3,00 mm med samma Storm-mätare på båda motorernas slutposer. Box3D
samlar oberoende kontakter i grupper som kan lösas med breda
vektorinstruktioner. Storms kontaktlösare arbetar skalärt.
[Jolts kontaktlösare](https://github.com/jrouwe/JoltPhysics/blob/cf16769bb0ede9c45d57d06068ff0689e9702f5c/Jolt/Physics/Constraints/ContactConstraintManager.cpp) · [Box3D:s kontaktgrupper](https://github.com/erincatto/box3d/blob/01a978521ee999f59c946bfd90878d639e040ace/src/constraint_graph.c)

### Datalayout i kontaktlösaren

Kropparna ligger i en array av strukturer (AoS). Listan över vakna kroppar,
sömnhistoriken och lösarens arbetsdata ligger i egna arrayer. I `28a9b6d`
pekar varje roterande kontaktpar ut ett intervall i en gemensam array av
kontaktpunkter. Ett par med en punkt tar nu 336 byte och ett med fyra tar
960 byte. Tidigare tog båda 956 byte. Stegen initierar bara verkliga punkter.

På Apple M5 kortade punktarrayen mediansteget med 5,9–6,5 % i stapeln
och 4,0–4,9 % när lagren gled åt olika håll och alla kontakter gick genom
den iterativa lösaren. Kropparnas tillstånd var bitidentiska i båda proven.
Vi provade också separata kolumner för kropparnas gränslådor, trädnoderna
och normalerna i grupper om fyra kontaktpunkter. Ingen av de varianterna
gav en stabil vinst på M5. Dunder genererade fortfarande skalär maskinkod
för fyrgrupperna på ARM64 och x86-64. För SIMD över flera kontaktpar behöver
lösaren gruppera par som kan uppdatera sina kroppar oberoende av varandra.

## Fysiksteg och strålfrågor efter optimeringen

Vi jämförde `4137ca6` och `5002f4c` med Dunder 1.0.0 på Apple M5 och Mikparchy (Core i5-1035G7, logisk CPU 2). Tabellen visar medianen av fem körningars p95. Vi växlade vilken version som kördes först. Alla dynamiska kroppar hölls vakna i tabellens fysikprov. Mikparchy var en delad maskin med rörlig CPU-frekvens.

| Prov | Mikparchy före → efter | M5 före → efter |
| --- | ---: | ---: |
| 4 096 glesa lådor | 2,39 → 2,09 ms | 0,81 → 0,66 ms |
| 4 096 lådor i lodrät rad | 2,96 → 2,09 ms | 0,80 → 0,68 ms |
| 1 024 golvlådor, tidigt | 4,27 → 3,70 ms | 1,21 → 1,23 ms |
| 384 rotationslåsta lådor, tidigt | 2,46 → 2,50 ms | 0,78 → 0,82 ms |
| 384 fritt roterande lådor, tidigt | 30,99 → 28,21 ms | 7,64 → 7,49 ms |
| 384 fritt roterande lådor, sent | 29,62 → 27,34 ms | 7,12 → 7,01 ms |
| Kort lodrät stråle | 3,60 → 3,78 µs | 1,04 → 1,08 µs |
| Lång diagonal framåt | 3464,81 → 12,65 µs | 908,50 → 2,00 µs |
| Lång diagonal bakåt | 3456,77 → 61,90 µs | 902,58 → 8,83 µs |
| Lång diagonal som missar | 3411,38 → 32,79 µs | 908,17 → 4,17 µs |
| Gravitationsbyte med 18 kroppar | 259,47 → 64,86 ns | 30,50 → 13,59 ns |
| Gravitationsbyte med 16 402 kroppar | 210,649 → 0,070 µs | 25,334 → 0,015 µs |

Den roterande högen överskred 60 Hz-budgeten på 16,67 ms på Mikparchy i båda faserna. Korta lodräta strålar och tidiga rotationslåsta staplar fick något högre p95 på båda maskinerna. Det sena provet med en aktiv kontakt bland 16 384 statiska kroppar varierade mellan serierna. På Mikparchy gick p95 från 49 till 59 µs i huvudserien och från 54 till 48 µs när bara detta prov kördes i nio växlade par.

Strålprovet har 2 048 sfärer och 2 048 lådor. Varje körning jämför 9 904 frågor med analytiska träffar och missar. En formträff förkortar återstoden av sökningen i trädet. Vid lika avstånd vinner den levande kroppen med lägst slotindex. Korta lodräta frågor och långa diagonaler mäts separat. [Box2D:s dynamiska träd](https://box2d.org/documentation/group__tree.html) · [PhysX om scenfrågor](https://nvidia-omniverse.github.io/PhysX/physx/5.4.1/docs/SceneQueries.html)

Gravitationsprovet lutar Marble-banan med en vaken kula. Vi mäter 2 048 växlande gravitationsbyten per tidsprov. Med 16 384 extra statiska kroppar behöver varje byte fortfarande bara besöka kulan. När det finns sovande kroppar väcker Storm dem och börjar om deras vilotid. Jolt använder också aktiva kroppslistor vid applicering av gravitation. [Jolts fysiksteg](https://jrouwe.github.io/JoltPhysics/#apply-gravity-update)

Kontaktlösaren lagrar raderna i kontaktblocken tillsammans och behåller beräkningsordningen. Kontrollsummorna för tillstånd och orientering samt antalet kandidater och kontakter matchade mellan versionerna i samtliga prov. Stapeln med fri rotation höll alla sex lager och nådde samma största inträngning, 7,74 mm i det sena provfönstret. [Erin Catto om blocklösning av kontakter](https://box2d.org/posts/2024/02/solver2d/#pgs_ngs_block)

På båda maskinerna spelade vi om 3 600 tick och 11 separata scenariotillstånd i First light samt 5 911 tick i Marble, Beacon och Breakout. Spåren var byteidentiska både mellan versionerna och mellan operativsystemen. Sju Metal-bilder av bland annat hopp, mål och Marbles kontrollpunkter var också byteidentiska mellan versionerna.

```sh
dunder run tools/bench-physics-rays.ddr
cd examples/arcade
dunder run tools/bench-gravity.ddr
dunder run tools/bench-gravity.ddr -- --scenery
```

## Kvalitetsprov

- **Kollisioner.** Jämför bredfasens kandidater mot ett parvis
  referensprov. Kontrollera analytiska träffar och missar för stödda
  formpar, inklusive vinklade och nästan parallella ytor.
- **Kontinuerlig kollision.** Kontrollera träfftid och normal mot
  analytiska fall. Prova snabba rörelser genom tunna hinder,
  nära missar och två rörliga kroppar i motsatta riktningar.
- **Stapel.** Åtta centrerade enhetskuber på ett statiskt golv ska
  stå kvar efter tio simulerade sekunder. Största höjdförlust och
  horisontell drift, mätta vid kropparnas centrum, ska vardera vara
  under 5 cm. Redovisa även största inträngning i orienterade staplar.
- **Omspelning.** Kör samma långa First light-sekvens från samma
  starttillstånd. Jämför kropparnas tillstånd och spelets utfall
  för samma indata. Redovisa vilken binär och vilken plattform
  jämförelsen gäller.

## Kollisions- och stapelprov

På Apple M5 och Mikparchy matchade `1562dbf` ett separat SAT-prov med
hörnprojektioner i f64 för 10 000 deterministiskt genererade
orienterade lådpar. Motorn gav
2 337 kontakter och avvisade 7 663 par. Varje kontaktfläck hade
en till fyra punkter och en normal med längd 1 inom provets tolerans.
Bredfasen jämförs också med ett parvis orakel under blandade
infogningar, flyttar och borttagningar.

Ett separat stapelprov på samma revision körde åtta enhetskuber i
600 tick vid 60 Hz och gav samma värden på båda maskinerna. I det orienterade fallet växlade startrotationen
mellan +0,12 och −0,12 radianer kring y-axeln från lager till lager. Tabellen visar maxima över alla
600 tick, uppmätta med motorns kontaktfläckar.

| Åttakubersstapel | Höjdförlust (mm) | Drift (mm) | Inträngning (mm) | Sovande efter 600 tick |
| --- | ---: | ---: | ---: | ---: |
| Låst rotation | 11,469 | 0 | 2,407 | 8 av 8 |
| Fri rotation, centrerad | 11,474 | 0 | 2,408 | 8 av 8 |
| Fri rotation, växlande riktning | 11,474 | < 0,001 | 2,408 | 8 av 8 |

Den linjära CCD-sviten provar relativa rörelser, tunna hinder,
rundade hörn, kantträffar och strålar som börjar inuti en kropp.
I rotationsprovet sveper en låda på 1,8 × 0,02 × 0,02 m över
en sfär med 25 mm radie under ett kvarts varv. Första träffen ligger
vid 0,46284 av ett tick och toleransen mot den analytiska
lösningen är 0,00002 av ett tick. I en värld begränsades lådans
vinkelhastighet till 40,41 rad/s efter träffen, från 94,25 rad/s,
med samma resultat i båda insättningsordningarna.

Rotationssvepet antar konstant vinkelhastighet mellan
lösarhändelser. Om en sökning når sin gräns eller en kropp
förbrukar sin träffbudget håller berörda kontaktöar sin senast
verifierade pose under resten av ticken. Övriga kroppar fortsätter.
Vid strykande kontakt använder sökningen en tolerans för
avståndet längs separationsaxeln. Proverna täcker tangentrotation,
snäva missar och stegets arbetsgräns.
[Kollisionssvep](../packages/storm/tests/physics_sweep.ddr) · [Rotationssvep](../packages/storm/tests/physics_angular.ddr)

## Baslinje

`521328b` använder den fristående `physics.step` i First light.
Mätningarna gjordes med Dunder 1.0.0 på Mikparchy (Intel Core i5-1035G7,
låst till logisk CPU 2) och Apple M5. Tabellen visar medianen av tre
körningars respektive p50 och p95 i millisekunder. I golvprovet
var 1 024 av 1 024 kroppar stilla vid den sena avläsningen. Baslinjen
fortsatte att behandla alla dessa kroppar i varje steg.

| Prov och fas | Mikparchy p50 / p95 (ms) | Apple M5 p50 / p95 (ms) |
| --- | ---: | ---: |
| Glesa 1 024, aktiv | 3,139 / 3,474 | 0,578 / 0,619 |
| Glesa 4 096, aktiv | 47,907 / 49,982 | 8,704 / 8,864 |
| Lodrät rad 1 024, aktiv | 6,422 / 6,851 | 1,022 / 1,038 |
| Lodrät rad 4 096, aktiv | 101,899 / 105,951 | 15,602 / 15,887 |
| Golv 1 024, tidig | 3,300 / 3,534 | 0,781 / 0,803 |
| Golv 1 024, sen | 3,298 / 3,389 | 0,785 / 0,802 |
| 64 staplar, tidig | 1,483 / 1,646 | 0,538 / 0,554 |
| 64 staplar, sen | 1,481 / 1,561 | 0,536 / 0,556 |

### First light

`521328b` och `90bf380` gav samma 3 600 tillstånd från First lights
`storm_step` på Apple M5 och Mikparchy. Provet tar ett tick per
anrop, växlar riktning vart 37:e tick och trycker hopp vart 53:e tick.
Samtliga körningar gav 24 omstarter. Slutrevisionen `1562dbf`
gav också exakt samma sekvens på Apple M5.

## Jämförelse med Bullet

Bullet 3.25 byggdes från källkod med GCC 16.2.1 och
`-O3 -DNDEBUG`. Båda motorerna kördes på logisk CPU 2 på Mikparchy.
Boxarnas ytterdimensioner och provens initiala tillstånd matchade.
I tabellen använder Bullet åtta solveriterationer, DBVT,
standardmarginaler och split impulses. Storm löser normalimpulser
över kontaktfläcken med upp till åtta iterationer i vart och ett
av hastighets- och positionspassen. Jämförelsen mäter hela steget
med respektive lösare.

Här är medianen av körningarnas p50 och p95 i millisekunder.
Storm är `1562dbf` med fem körningar per maskin. Bullet har sju
körningar på Mikparchy. Sömn är avstängd under hela varje prov.

| Prov och fas | Storm på Mikparchy | Bullet på Mikparchy | Storm på Apple M5 |
| --- | ---: | ---: | ---: |
| Glesa 1 024, aktiv | 0,441 / 0,568 | 0,289 / 0,771 | 0,192 / 0,217 |
| Glesa 4 096, aktiv | 1,748 / 1,967 | 1,259 / 3,708 | 0,765 / 0,784 |
| Lodrät rad 1 024, aktiv | 0,438 / 0,557 | 0,283 / 0,864 | 0,193 / 0,216 |
| Lodrät rad 4 096, aktiv | 1,763 / 2,072 | 1,269 / 7,696 | 0,771 / 0,795 |
| Golv 1 024, tidig | 1,724 / 3,056 | 1,807 / 2,201 | 0,799 / 1,226 |
| Golv 1 024, sen | 1,547 / 1,645 | 1,799 / 1,920 | 0,737 / 0,774 |
| 64 staplar, låst, tidig | 1,619 / 1,735 | 0,931 / 1,003 | 0,766 / 0,782 |
| 64 staplar, låst, sen | 1,042 / 1,196 | 0,935 / 1,021 | 0,467 / 0,518 |
| 64 staplar, fri rotation, tidig | 22,040 / 23,148 | 1,551 / 1,783 | 7,425 / 7,654 |
| 64 staplar, fri rotation, sen | 21,042 / 21,774 | 1,557 / 1,639 | 7,094 / 7,182 |

Storm klarade båda p95-målen för glesa aktiva lådor på båda
maskinerna. I det glesa provet med 4 096 kroppar tog registreringen
28,978 ms och första steget 1,762 ms på Mikparchy. För staplarna
med fri rotation var tiderna 8,207 ms och 21,259 ms. De fyra
kontaktfria proven gav samma slutchecksumma
i båda motorerna. Bullet låg lägre i median på Mikparchy i de
kontaktfria proven. Den stora stapelscenen med fri rotation har
den tydligaste kostnadsskillnaden. Storms p95 på Mikparchy där
överskrider 16,67 ms, ett helt tick vid 60 Hz.

Vid slutet av det sena provet med fri rotation låg alla 384
kroppar i båda motorerna inom 30 mm från sitt ursprungliga
lagers höjd. Storms största höjdavvikelse var 11,26 mm och dess
största horisontella drift 53,43 mm. För Bullet var värdena
13,21 mm och 68,61 mm. Samma separata SAT-prov på slutposerna
gav största inträngning 7,74 mm för Storm och 6,40 mm för Bullet.
Inträngningens p95 var 1,69 mm respektive 4,91 mm.
Med tolv iterationer hade Bullet i den sena fasen p95 2,03 ms
per tick, största inträngning 4,18 mm och p95 för inträngning
2,71 mm.

## En aktiv kontakt bland statiska kroppar

`mixed-16384` placerar en roterbar dynamisk kub mot ett golv och
16 384 statiska lådor på avstånd. Före varje provtick återställs kuben
till tre millimeters inträngning. Återställningen ligger utanför
tidtagningen. Kontrollkoden använder sluthastigheten för att räkna
ut hur långt vanlig integration hade flyttat kuben. För vart och
ett av 31 tidiga och 61 sena tick var positionskorrigeringen
större än 0,1 mm. En kontrollkörning med bara positionslösaren
avstängd föll på det första mätta ticken.

Med samma provprogram gav fem växlade körpar `4c74912` och
`c32a9e8` följande tider per tick.

| Maskin och fas | Före p50 / p95 (µs) | Efter p50 / p95 (µs) |
| --- | ---: | ---: |
| Mikparchy, tidig | 892,12 / 1 008,42 | 32,49 / 33,09 |
| Mikparchy, sen | 885,54 / 966,44 | 32,51 / 32,92 |
| Apple M5, tidig | 344,13 / 356,04 | 9,54 / 9,79 |
| Apple M5, sen | 343,75 / 357,42 | 9,46 / 9,67 |

Positionslösarens tillfälliga korrektioner följer nu kropparna
som deltar i den aktuella kontaktlösningen. Provscenen fångar kostnaden när en liten del av
en stor värld behöver korrigeras.

## Vila

Med gravitation behöver en kropp stöd och en halv sekund med
liten observerad rörelse innan dess kontaktö kan somna. Motorn
begränsar förflyttningen vid kroppens ytterkant utifrån både
position och faktisk orientering. Ihållande drift och oförminskad
friktionslös rörelse håller kroppen vaken.

Med sömn aktiverad hade alla 1 024 golvlådor och de 384 lådorna i
den rotationslåsta stapelscenen somnat före det sena provfönstret.

| Prov | Sovande | Mikparchy p95 | Apple M5 p95 |
| --- | ---: | ---: | ---: |
| Golv | 1 024 | 0,053 µs | 0,042 µs |
| Staplar, låst rotation | 384 | 0,052 µs | 0,042 µs |

Båda maskinerna körde `1562dbf`, med tre körningar på Mikparchy
och fem på Apple M5. Med tom lista över vakna kroppar återvänder
steget direkt. Tiderna ligger nära kostnaden för klockan och
anropet. På Mikparchy gav två intilliggande klockläsningar
p95 på 24–32 ns. Bullets p95 för de två sovande scenerna var 193,53
respektive 77,20 µs med åtta iterationer och Bullets
standardregler för vila.

I det sena provet med fri rotation höll den pågående rörelsen
alla 384 kroppar i Storm vakna. P95 var 22,171 ms på Mikparchy
och 7,209 ms på Apple M5. Med Bullets standardregler sov alla
384 och p95 var 86,76 µs. Slutlig höjdavvikelse var då 11,15 mm,
drift 51,75 mm och SAT-inträngning 7,20 mm.
