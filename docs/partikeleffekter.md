# Partikeleffekter

En effektfil beskriver hur sändare skapar partiklar, ändrar deras rörelse och
utseende och startar nya partiklar när en händelse inträffar. Storm validerar
filen och binder ihop sändarna en gång när den läses. Samma effekt kan sedan
startas flera gånger med egna positioner, fält och slumpfrön.

## Öppna en egen effekt

Kopiera Tidvatten och öppna kopian med Storm från reporoten.

```sh
cp examples/particles/effects/tidvatten.storm.particles.json /tmp/tidvatten.json
dunder run --locked -- --particles /tmp/tidvatten.json --tick 231 --seed 731083
```

Ändra exempelvis en färg i `dyning.appearance.color` och spara. Storm
läser om filen i samma fönster och spelar den från valt startsteg och
slumpfrö. En pausad bild förblir pausad. Om filen innehåller ett fel
fortsätter den senast fungerande versionen och terminalen visar var felet
finns. Spara rättningen för att prova igen.

Förhandsvisningen kan öppna en effekt med en enda sändare. Kameran har Y
uppåt. I standardfönstret ryms cirka 13 × 8 världsenheter kring
`[0, 0.55, 0]`. Klick lägger en namngiven puls vid pekaren i planet Z = 0.
Mellanslag utlöser den vid sändarens position på tidslinjen.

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
`limits`, `links` och `timeline` är valfria. Filstorleken får vara högst 1 MiB.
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

## Animera med en tidslinje

Den här kompletta effekten flyttar en källa fram och tillbaka på två sekunder.
Den skickar en skur varje gång källan vänder till höger. Tryck mellanslag
för att utlösa samma typ av skur när som helst under uppspelningen.

```json
{
  "format": "storm.particles",
  "version": 1,
  "name": "Pendeln",
  "emitters": [
    {
      "name": "ljus",
      "spawn": { "rate": 100, "velocity": [0, 1, 0], "velocity_spread": [0.4, 0.4, 0.2] }
    }
  ],
  "timeline": {
    "loop_ticks": 120,
    "tracks": [{
      "emitter": "ljus",
      "position": [[0, [-2, 0, 0]], [60, [2, 0, 0]]],
      "rate": [[0, 0.25], [60, 1.5]]
    }],
    "bursts": [{ "tick": 60, "emitter": "ljus", "count": 30 }],
    "triggers": [{ "name": "skur", "emitter": "ljus", "count": 30 }]
  }
}
```

Ett steg är 1/60 sekund. `position` anger källans position i effektens lokala koordinater och
`rate` multiplicerar `spawn.rate`. Ett spår får ange båda eller bara en
av dem. Nycklarna har stigande heltalssteg och interpoleras linjärt.
Med `loop_ticks` går interpoleringen från sista nyckeln till första över
slingans skarv. Partiklar som redan lever fortsätter sin rörelse.
Utan slinga behålls ändvärdena och schemalagda pulser spelas en gång.

`bursts` köas på angivet steg. `triggers` kan dela namn för att låta en
enda puls starta flera olika sändare. Båda följer samma partikelbudget
som händelselänkarna. Tidvatten använder en tidslinje, träffhändelser vid
vattenytan och en manuell puls. [Tidvattens effektfil](../examples/particles/effects/tidvatten.storm.particles.json)

## Placera effekten i en scen

En nod i `storm.scene` version 2 kan ha en `particles`-komponent. I
Nattbassängerna pekar två noder på samma Tidvatten-fil. Varje nod har sin
egen simulering. Här är en nod som kan läggas till i scenens `nodes`.

```json
{
  "name": "Västra fontänen",
  "position": [-3, 0, 0],
  "particles": {
    "path": "../effects/tidvatten.storm.particles.json",
    "seed": 1751,
    "start_tick": 132
  }
}
```

Sökvägen utgår från scenfilens katalog. `seed` och `start_tick` är valfria
och har grundvärdet 0. Vid laddning spelas varje instans fram till sitt
startsteg. Vid *Spara som* räknas sökvägen om från den nya katalogen.
En nod ärver förälderns position, rotation, skala och synlighet. En dold
effekt fortsätter att simulera. Partiklarna följer noden i lokala
koordinater och skyms av ogenomskinlig geometri. Kameravända partiklar
förblir runda vid olikformig skala. Radien följer den längsta av nodens
transformerade enhetsaxlar.

```sh
dunder run --locked -- --document examples/particles/scenes/nattbassangerna.storm.json --effects
```

Öppna scenen i Studio för att se båda instanserna spela. **R** återställer
kameran och effekternas startsteg. [Nattbassängerna](../examples/particles/scenes/nattbassangerna.storm.json)

![Två instanser av Tidvatten i Nattbassängerna](nattbassangerna.jpg)

## Använd i ett spel

Ladda en scen med `storm.scene.file.load`, eller bind en redan avkodad
effekt till en nod. `storm.scene.codec.decode` läser referenserna i minnet.
Filladdaren löser dem och binder alla instanser innan den lämnar ut scenen.

```dunder
asset := effect.decode(source)?
node := graph.create_root(math.vec3(2.0, 0.0, 0.0))
graph.bind_particle_effect(node, scene.ParticleEffect {
    path: "", seed: 41, start_tick: 0
}, &asset)?
```

Köa en namngiven puls med `graph.trigger_particle_effect(node, "arrive")`.
Anropa `graph.step_particle_effects()` i spelets fasta uppdatering och
`graph.propagate()` när nodernas transformer har ändrats. Den ordinarie
scenrenderaren ritar effekterna tillsammans med resten av scenen. Vid
omstart återställer `graph.reset_particle_effects()` de sparade startvärdena.

En tom `path` passar effekter som spelet bäddar in. Ange en källfil för en
nod som ska kunna sparas i ett scendokument. Marble delar en inbäddad
effekt mellan båda kontrollpunkterna och målet. [Marbles användning](../examples/arcade/src/marble.ddr) · [Gnisteffekten](../examples/arcade/effects/checkpoint-sparks.storm.particles.json)

Beacon läser även effektreferenser i egna banor som öppnas med `--level`.
Vid omstart använder spelet den inlästa banan och varje effekts starttillstånd.

## Styr en fristående instans

`storm.particles.effect.decode` tar JSON-text, även från `@embed_file`.
`storm.particles.effect.file.load` läser en extern fil. Anropa
`asset.instantiate(seed)` för att starta en instans, `instance.emitter(name)`
för att slå upp körningens sändar-ID och `instance.appearance(id)`
för att hämta en partikels utseende. Styr källor och fält och köa pulser via
`instance.system_mut()`. Läs partiklarna via `instance.system()` för att
rita med `storm.particles.render`. `appearance.sample(particle, alpha)` beräknar
renderingsprovet mellan två simulerade lägen.

För en författad tidslinje kör du `instance.step()` i projektets fasta
uppdatering, eller `instance.advance(elapsed)` när instansen håller sin
egen klocka. `instance.tick()` är nästa steg som ska simuleras. En puls
som köas med `instance.trigger(namn)` eller `trigger_at(namn, position)`
körs på nästa steg. `instance.seek(seed, tick)` bygger upp tillståndet
från början och stöder steg 0–36 000. Manuella pulser som ska upprepas
i ett eget återspel behöver skickas igen på samma steg.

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
