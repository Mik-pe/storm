# Egna banor

Från `examples/arcade` väljer du en egen bana med `--game SPEL --level FIL`.
Spelet läser filen vid start. En relativ sökväg utgår från katalogen där
spelet startas. Standardbanorna byggs in i programmet, så de fungerar även
om binären startas från en annan katalog. Ändringar i standardfilerna kommer
med vid nästa bygge.

## Textbanor

Varje rad ska ha lika många rutor och varje ruta är ett ASCII-tecken.
Mellanslag räknas som rutor där spelet använder dem. LF och CRLF fungerar.
Fel i en ruta visas som `fil:rad:kolumn` med numrering från 1.

| Spel | Standardbanor | Tecken |
| --- | --- | --- |
| `sokoban` | `levels/parcel-receiving.txt`, `levels/parcel-dispatch.txt` | `#` vägg, mellanslag golv, `@` spelare, `$` låda, `.` mål, `*` låda på mål, `+` spelare på mål. En spelare och minst en låda, med lika många lådor som mål. |
| `platformer` | `levels/signal-mooring.txt`, `levels/signal-breakwater.txt` | `-` luft, `#` plattform, `@` start och `>` mål. En start och ett mål, båda med plattform direkt under. |
| `snake` | `assets/snake.map` | `.` golv, `#` hinder, `S` start. Sätt ut reläer `1`–`9` och sedan `a`, i följd från `1`. Lämna tre golvrutor till vänster om starten och en öppen ruta till höger. |
| `breakout` | `assets/breakout.map` | `.` tom ruta, `#` vanligt block, `+` block som kräver två träffar. Minst ett block. |

## Flytta starten i Parcel Works

Kopiera den första banan.

```sh
cp levels/parcel-receiving.txt /tmp/parcel-egen.txt
```

Ersätt rad 5, `# @    #`, med `#  @   #`. Starta spelet och kontrollera att
spelaren börjar en ruta längre åt höger.

```sh
dunder run --locked -- --game sokoban --level /tmp/parcel-egen.txt
```

## Flytta ett relä i Beacon

Beacon startar vid dokumentets aktiva kamera. En synlig nod med rollen
`beacon.relay` är ett mål och `beacon.barrier` blockerar pulsen. Båda
behöver en kollisionsform. Ett direkt barn med rollen `beacon.sweep`
anger hur långt reläet rör sig och `beacon.halo` markerar ljuskransen.
Du kan byta namn på alla dessa objekt. I Studio kan du välja deras roll
och ändra radien eller lådans halvaxlar under **Gameplay** i Inspector.

Äldre Beacon-banor i scenformat 1 går fortfarande att spela. För att
redigera deras spelroller i Studio, konvertera banan från `examples/arcade`.
Verktyget överför namnbaserade roller, kollisionsformer och startkamera
till kopian i samma steg.

```sh
dunder run tools/upgrade-beacon.ddr -- gammal.storm.json redigerbar.storm.json
```

Starta `storm-server` med den medföljande banan från reporoten (vill du
dessutom se och redigera banan live i Studio kan du ansluta med
`dunder run --locked -- --server /tmp/beacon-server.json`).

```sh
dunder run --locked -- --serve --endpoint /tmp/beacon-server.json \
  --scene examples/arcade/levels/beacon.storm.json
```

Kör sedan följande från reporoten i en annan terminal. Kopiera id för
`Relay Cyan` från första kommandots svar och sätt in det i stället för `ID`.

```sh
dunder run --locked -- --ctl --endpoint /tmp/beacon-server.json scene.inspect
dunder run --locked -- --ctl --endpoint /tmp/beacon-server.json --actor level-agent \
  scene.batch '{"operations":[{"op":"patch","id":"ID","position":[-2.2,1.58,-2.2]}]}'
dunder run --locked -- --ctl --endpoint /tmp/beacon-server.json \
  doc.save '{"path":"/tmp/beacon-egen.storm.json"}'
```

Samma redigering går även att göra direkt mot en öppen Studio-instans över TCP
med `--editor-session /tmp/beacon-session.json` och `--editor-command`.

Prova den sparade banan från `examples/arcade`. Den första demopulsen går
rakt fram och träffar skölden när reläet har flyttats åt vänster.

```sh
dunder run --locked -- --game beacon --level /tmp/beacon-egen.storm.json \
  --tick 9 --capture /tmp/beacon-egen.ppm
```

![Första pulsen träffar reläet i originalet till vänster och skölden efter flytten till höger](../../docs/beacon-redigering.jpg)

Samma inmatning har körts i båda bilderna. Till vänster visar HUD:en
**1/5**. Till höger har reläet flyttats åt vänster, pulsen fortsätter rakt
fram till skölden och räknaren står kvar på **0/5**.

## Ändra en ramp i Marble

Öppna `examples/arcade/levels/marble.storm.json` i Studio. Rampens
rotation och lådans halvaxlar bestämmer hur kulan rullar över den.
Spara en kopia och starta från `examples/arcade`.

```sh
dunder run --locked -- --game marble --level /tmp/marble-egen.storm.json
```

`marble.start` anger startplatsen med nodens position.
`marble.checkpoint.1`, `marble.checkpoint.2` och `marble.goal` använder
sfärer för att ange kontrollpunkternas och målets utbredning.

Rally- och glidflygbanorna byggs från koordinaterna i
[`src/rally/course.ddr`](src/rally/course.ddr) respektive
[`src/glider/course.ddr`](src/glider/course.ddr).
