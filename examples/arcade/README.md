# Storm Arcade

Tolv spel i samma fönster, byggda med Storms publika API. Biblioteket
öppnas när du startar utan argument. Välj med mus, piltangenter eller
Tabb och öppna med klick eller Retur. I spelen startar **R** om och **Q**
pausar eller fortsätter. **Esc** återgår till biblioteket. Vid direktstart
med `--game` stänger Esc fönstret.

I Signal Leap följer fotstegen spelarens rörelse och musiken växlar när den
andra banan börjar. Välj en egen musikfil med `--game platformer --soundtrack FIL`.
[Redigera ljuden och provlyssna](../../packages/storm-audio/score.md)

## Snabbstart

Installera Dunder 1.2.0 eller senare och Git. Det första bygget hämtar de
låsta beroendena. På macOS används Metal. För Linux behövs en Vulkan-drivrutin
och SDL 2. Pulse Relay använder systemets OpenAL på Mac och `libopenal.so.1` på Linux.
Ett synligt Linux-fönster behöver en aktiv Wayland-session.
Vill du styra typsnittet kan du ange `--font SÖKVÄG`.
[Storms systemkrav](../../README.md#kom-igång)

Kör från reporoten.

```sh
cd examples/arcade
dunder run --locked
dunder run --locked -- --list
dunder run --locked -- --game rally
```

## Spel och styrning

Sista kolumnen anger ett tick där demot har spelat klart standardbanan.
Använd värdet med `--game ID --tick N --capture bild.ppm`.

| Spel | Mål | Styrning utöver R, Q och Esc | Slutbild vid tick |
| --- | --- | --- | ---: |
| `snake` · **Signal Snake** | Samla reläerna i ordning och undvik väggarna och den växande kroppen. | Piltangenter eller WASD svänger. Börja med en riktning, Retur eller mellanslag. Retur spelar igen efter avslut. | 370 |
| `platformer` · **Signal Leap** | Nå signalmålet på båda plattformsbanorna utan att falla i vattnet. | A/D eller vänster/höger för sidled. W, upp eller mellanslag hoppar. | 500 |
| `rally` · **Rostrally** | Passera kontrollportarna i rätt ordning och riktning. Gruset minskar greppet. | W/upp gasar, S/ned bromsar eller backar och A/D eller vänster/höger styr. Håll mellanslag för handbroms. | 630 |
| `beacon` · **Beacon** | Länka reläerna före tidsgränsen. Flytta dig för att få fri sikt förbi sköldarna. | WASD för rörelse. Sikta med piltangenterna eller dra med höger musknapp nedtryckt. Mellanslag eller vänsterklick skickar en puls. | 180 |
| `sokoban` · **Parcel Works** | Skjut lådorna till målplatserna och lös båda rummen. | WASD eller piltangenterna flyttar och skjuter. Z ångrar ett drag. Retur öppnar nästa rum när det aktuella är löst. | 420 |
| `glider` · **Vindöar** | Flyg genom ringarna i ordning och håll höjd över öar och hav. | W/upp stiger, S/ned dyker och A/D eller vänster/höger bankar. Håll mellanslag för boost. Ringarna fyller på reserven. | 750 |
| `breakout` · **Prism Breakout** | Rensa alla block innan de tre bollarna tar slut. Förstärkta block kräver två träffar. | A/D eller vänster/höger flyttar paddeln. Mellanslag eller Retur servar. Retur spelar igen efter avslut. | 4050 |
| `marble` · **Marble** | Rulla genom båda kontrollpunkterna och nå målplattan. Efter ett fall återgår du till senaste kontrollpunkt. | WASD eller piltangenterna lutar underlaget. Håll mellanslag för att bromsa. | 620 |
| `rhythm` · **Pulse Relay** | Varje spår har en egen ton. Träffa slaget på ljudklockan och bygg en obruten serie för hög poäng. | A/S/D eller vänster/ned/höger träffar motsvarande spår. Mellanslag startar eller spelar igen. Tabb växlar låtsekvens före start och på resultatskärmen. | 1060 |
| `tactics` · **Prism Reach** | Få tre överlevande i land inom tolv turer. Båtarna har tre handlingar var per tur. Välj en fyr från intilliggande ruta för att ta ombord och välj den egna landningsrutan för att lämna av. | Piltangenterna väljer ruta och Retur agerar. Klick på en ruta agerar direkt. Tabb eller klick på ett båtkort växlar båt. Mellanslag avslutar turen. | 132 |
| `lander` · **Darkside Berth** | Sätt båda landningsbenen på plattan med låg fart och liten lutning. Hushåll med bränslet. | Mellanslag startar eller försöker igen. A/D eller vänster/höger roterar farkosten. Håll W eller upp för motorkraft. | 475 |
| `defense` · **Night Orchard** | Behåll skörd genom tre vågor. Plantera bredvid stigen och använd intjänade frön till fler försvar. | E väljer doftfyr och F bromsande snår. Piltangenterna väljer ruta och Retur planterar. Det går också att klicka på växtkort och rutor. Mellanslag startar nästa våg. | 1800 |

## Banor

`--game ID --level FIL` läser en egen textbana till Signal Snake,
Signal Leap, Parcel Works eller Prism Breakout. Beacon och Marble läser
Storm-dokument med spelroller och kollisionsformer. Relativa sökvägar utgår från
katalogen där programmet startar. De medföljande banorna byggs in i
binären. Rally och Vindöar bygger banorna från koordinater i Dunder.
[Filformat, tecken och redigering i Studio](banor.md)

```sh
dunder run --locked -- --game sokoban --level levels/parcel-dispatch.txt
dunder run --locked -- --game beacon --level levels/beacon.storm.json
dunder run --locked -- --game marble --level levels/marble.storm.json
```

## Egna knappar och inspelade omgångar

Rostrally, Vindöar och Night Orchard kan byta knapp för en handling med
`--bind handling=knapp`. Upprepa flaggan för fler handlingar. Varje
ombindning ersätter handlingens standardknappar.

| Spel | Handlingsnamn |
| --- | --- |
| Rostrally | `forward`, `backward`, `left`, `right`, `assist` (handbroms) |
| Vindöar | `forward`, `backward`, `left`, `right`, `assist` (boost) |
| Night Orchard | `beacon`, `bramble`, `left`, `right`, `up`, `down`, `plant`, `start`, `click` |

Använd till exempel `G`, `Up`, `Enter`, `Space`, `mouse-left` eller
`mouse-right` som knapp. R, Q och Esc styr fortfarande omstart, paus och
avslut.

```sh
dunder run --locked -- --game rally --bind forward=G --record /tmp/rally.actions
dunder run --locked -- --game rally --replay /tmp/rally.actions --capture /tmp/rally.ppm
dunder run --locked -- --game defense --bind click=mouse-right
```

`--record` sparar senaste omgången när spelet stängs. Inspelningen
börjar från spelstart. R börjar om från första tick, och paus lägger
inga spelsteg på bandet. I Night Orchard
ingår klick på spelets omstartsknapp i inspelningen. Klick lagras som
ruta eller spelval så samma omgång kan spelas upp vid en annan
fönsterstorlek. `--replay` kör inspelningen från spelstart före visning.
Ange `--tick N` för att stanna efter N spelsteg i inspelningen.

## Verifiera

`--capture` sparar en PPM-bild utan att öppna ett fönster och
behöver samma GPU-backend som spelet. Standardstorleken är 960 × 600.
`--tick N` kör N fasta spelsteg med spelets demoinmatning före visning.
Demot är skrivet för standardbanan. Välj en egen karta och fånga
startläget genom att utelämna `--tick`.

```sh
dunder check --locked
dunder test --locked
dunder run --locked -- --capture /tmp/arcade.ppm
dunder run --locked -- --game rally --tick 260 --capture /tmp/rally.ppm
dunder run --locked -- --game tactics --tick 132 --capture /tmp/prism-gjord.ppm
dunder run --locked -- --game defense --tick 235 --width 560 --height 690 --capture /tmp/orchard-smal.ppm
dunder run --locked -- --game sokoban --level levels/parcel-dispatch.txt --capture /tmp/parcel.ppm
```

Taktikbilden visar tre räddade på tur sex. Trädgårdsbilden visar den
första pågående vågen. Kör med `--help` för samtliga flaggor.
[Bygg ett eget spel med samma motor](../../docs/spelutveckling.md)
