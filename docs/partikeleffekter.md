# Partikeleffekter

En effektfil beskriver hur sändare skapar partiklar, ändrar deras rörelse och
utseende och startar nya partiklar när en händelse inträffar. Storm validerar
filen och binder ihop sändarna en gång när den läses. Samma effekt kan sedan
startas flera gånger med egna positioner, fält och slumpfrön.

## Prova egna värden i Jonstorm

Bygg demot en gång. Kopiera effektfilen och ändra till exempel partikelantalet
i `spawn.rate`, färgen i `appearance.color` eller varaktigheten i
`appearance.streak_seconds`. Starta samma binär med den ändrade filen.

```sh
cd examples/particles
dunder build --locked -o /tmp/storm-jonstorm
cp effects/jonstorm.storm.particles.json /tmp/jonstorm.json
/tmp/storm-jonstorm --effect /tmp/jonstorm.json
/tmp/storm-jonstorm --effect /tmp/jonstorm.json --capture /tmp/jonstorm.ppm
```

Jonstorms rörelse och pulser använder sändarna `ion`, `arc`, `filament`,
`haze`, `veil`, `shock`, `flares` och `embers`. Du kan lägga till egna
sändare och länkar i samma fil.
[Jonstorm](../examples/particles/effects/jonstorm.storm.particles.json)

## Filformat

Filen är ett JSON-objekt med `format` satt till `"storm.particles"`,
`version` satt till `1`, ett `name` och en lista `emitters` med 1–128
sändare. Varje sändare ska ha ett unikt `name`. Namn är skiftlägeskänsliga.
`limits` och `links` är valfria. Filstorleken får vara högst 1 MiB.
Fel i en sändare eller länk rapporteras med dess plats i listan.
Okända och upprepade fält avvisas. Simuleringen tar 60 fasta steg per sekund.

| Fält i `limits` | Betydelse |
| --- | --- |
| `capacity` | Högsta antal levande partiklar i systemet, 1–1 000 000. Standard är 4 096. |
| `spawn_budget` | Högsta antal nya partiklar per fast steg, inklusive kontinuerlig utmatning, pulser och händelselänkar. Standard är `capacity`. |
| `event_budget` | Högsta antal händelser som systemet behåller och kan länka vidare per fast steg. Standard är `capacity`. |

Varje sändare kan ha följande avsnitt.

| Avsnitt | Fält |
| --- | --- |
| `spawn` | `rate` i partiklar per sekund, `life_min` och `life_max` i sekunder, samt `offset`, `shape` och `spread` för startläget runt källan. `velocity` är starthastighet, `velocity_spread` är slumpmässig variation per axel och `inherit` skalar den hastighet som ärvs från källan eller händelsen. |
| `motion` | `gravity` är en accelerationsvektor, `drag` dämpar hastigheten och `vortex` styr rotationen runt fältets axel. `turbulence` och `frequency` styr styrkan och den rumsliga frekvensen hos det rörliga turbulensfältet. |
| `collision` | Ett plan med `normal` och ett signerat `offset` från origo i normalens riktning. `restitution` och `friction` ligger mellan 0 och 1. `min_impact_speed` är minsta normalhastighet för en träffhändelse. `kill` avslutar partikeln vid träff. |
| `appearance` | `shape` väljer `soft`, `glow` eller `streak`. `streak_seconds` anger spårets varaktighet och `blend` kan välja `alpha` eller `additive`. `radius` är ett intervall `[min,max]` i världsenheter och `tint` en färg `[r,g,b,a]`. `size`, `opacity` och `color` styr förändringar över partikelns liv. |

Tredimensionella värden anges som `[x,y,z]`. `spawn.shape` kan vara
`point`, `box`, `sphere_volume`, `sphere_shell` eller `ring`. `spread`
skalar formen per axel. Ringen ligger i XZ-planet. Positiv `radial_speed`
ger en extra hastighet från formens centrum och negativ mot centrum.
Som standard har sändaren formen `box`, noll spridning och utmatningstakt
och en livslängd på en sekund. Ett utelämnat `collision` ger fri rörelse.
Utseendet är normalt en additiv `glow` med radie 0,1, vit färg och en
standardkurva som tonar in och ut.

Utseendekurvornas tider löper från 0 när partikeln föds till 1 när den dör.
Tiderna måste öka strikt. `size` och `opacity` anges som en lista med
`[tid,värde]` och `color` som en lista med `[tid,[r,g,b,a]]`. En enda
nyckel ger ett konstant värde. Mellan nycklar interpoleras värdena linjärt.
`size` multiplicerar radien och `opacity` multiplicerar alfakanalen.
Storlek och linjära RGB-värden är icke-negativa. Alfa och opacitet ligger
mellan 0 och 1. RGB-värden över 1 går att använda för starkt ljus.

En post i `links` har formatet
`{"source":"flares","event":"impact","target":"embers","count":7}`.
`impact` triggas av en registrerad träff och `death` när partikeln upphör.
Om ett plan både registrerar en träff och avslutar partikeln kan båda
händelserna avfyras. Länkar kan peka på flera olika målsändare från samma
händelse. Varje länk skapar upp till `count` partiklar vid händelsens
position, inom effektens budget.

## Använd i en app

`storm.particles.effect.decode` tar JSON-text, även från `@embed_file`.
`storm.particles.effect.file.load` läser en extern fil. Anropa
`asset.instantiate(seed)` för att starta en instans, `instance.emitter(name)`
för att slå upp körningens sändar-ID och `instance.appearance(id)`
för att hämta en partikels utseende. Styr källor och fält och köa pulser via
`instance.system_mut()`. Läs partiklarna via `instance.system()` för att
rita med `storm.particles.render`.

## Rita ett sammanhängande spår

Skapa ett `storm.particles.trail.Trail` per rörlig källa. Ange hur många
punkter spåret får behålla, avståndet mellan sparade punkter i världsenheter
och livslängden i sekunder. Anropa `trail.advance(position, dt)` vid varje
fast steg med källans aktuella position. `trail.clear()` nollställer spåret
till exempel när effekten startas om.

Skicka spåret till `renderer.push_trail(&camera, &trail, &style)` innan
bildrutans vertexbudget tas fram med `renderer.mesh_bytes()`.
`TrailStyle::glow(radius, tint)` ger ett additivt band som smalnar av med
åldern. Storlek, färg och opacitet kan styras med samma kurvor som för
partiklar. Tiden 0 motsvarar källans aktuella position och tiden 1
motsvarar en punkt som har nått spårets livslängd.

## Simulera stoft på GPU:n

`storm.particles.field` håller stoftpartiklarnas lägen och hastigheter i en
lagringsbuffert som delas av simuleringen och ritningen. Skapa fältet med
`field.create` i projektets `setup`. Ange antal, slumpfrö, mittpunkt och
utsträckning. Jonstorm använder 32 768 partiklar i det här lagret.

I `ProjectRender.prepare` skickar `field.prepare` en ögonblicksbild av
kameran, virvelaxeln, attraktionspunkten och eventuell puls. Därefter
kör `field.simulate` i `auxiliary` och `field.draw` i `primary`. Då kan
samma bildruta visa simuleringens resultat och använda scenens djup.
`field.release` frigör fältets resurser när enheten lämnas tillbaka.
[Jonstorms renderingssteg](../examples/particles/src/project.ddr)

Kör `dunder run --locked -- --verify-field` från `examples/particles` för
att kontrollera pixlar och mäta GPU-fältet på den aktuella enheten. För
CPU-simuleringens kollisions- och händelsekostnad finns ett separat prov
som körs från reporoten med `dunder run --locked tools/bench-particles.ddr`.
