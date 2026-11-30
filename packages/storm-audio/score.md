# Skriv musik och händelseljud

En `.stormscore` är en textfil med namngivna ljud. Ett namn kan stå för ett fotsteg,
en fanfar eller flera takter musik. Signal Leap har tre varianter av `step`, två
bakgrundsstycken och egna ljud för hopp, landning, banbyte, fall och vinst.
[Signal Leaps redigerbara musik](../../examples/arcade/audio/signal-leap.stormscore)

För att använda låten på en bana, öppna **Music** i Storm Studio. Där kan du
välja låt, provlyssna och spara den på scenen. [Musik på banan](../../docs/spelutveckling.md#musik-på-banan)

## Skriv en ny låt från terminalen

Kör från reporoten. Mallen är en hel låt med intro, vers, refräng, brygga och slut.
Byt melodi i en del och flytta eller upprepa den med en enda ändring i `arrange`.
[Sista färjan](examples/sista-farjan.stormscore)

```sh
score() { dunder run packages/storm-audio/tools/score.ddr -- "$@"; }
score --template > min-lat.stormscore
score --check min-lat.stormscore
score --part min-lat.stormscore sista-farjan 4 /tmp/refrang.wav
score min-lat.stormscore sista-farjan /tmp/min-lat.wav
```

Byt ut WAV-sökvägen mot `--play` för direkt lyssning. `--check` läser även från
standardindata med `-`. En agent kan till exempel köra `score --template | score --check -`.
Kontrollen behöver ingen ljudenhet och syntetiserar inget ljud.

Vid framgång är slutkoden 0. JSON på standardutdata innehåller varje ljuds namn,
variant, tempo, läge, antal toner och längd i stereoramar. Listan `parts` ger
varje förekomst i spelordning ett eget index från 1, plus `start_frame` och
`end_frame` i 48 kHz. I mallen är 4 och 6 de två refrängerna. `--part` tar det
indexet och skriver motsvarande utsnitt ur hela mixen med samma nivå och
inklingande ljud från föregående del. Slutramen ingår inte. Hela låtens export
tar även med efterklangen efter sista slaget i ett engångsljud.

Vid fel är slutkoden 1 och JSON innehåller filnamn, radnummer och orsak. Om
basgången saknar ett steg kan agenten till exempel få följande svar och rätta
raden direkt. Rad 0 används för fel som gäller hela filen.

```json
{"ok":false,"source":"min-lat.stormscore","line":9,"message":"section 'vers', bass has 7 steps; expected 8"}
```

### Spela en färdig loop för en dungeon

*Mimikpanik* går i 168 BPM. En pulsvåg spelar motivet, basen svarar och
ett kort halvtaktsparti leder tillbaka till jakten. Spelet kan slå upp
`bank.music("mimikpanik")` och starta låten med `bank.background`.
Följande kommando från reporoten exporterar ett helt varv.
[Partituret till Mimikpanik](examples/mimikpanik.stormscore)

```sh
dunder run packages/storm-audio/tools/score.ddr -- packages/storm-audio/examples/mimikpanik.stormscore mimikpanik mimikpanik.wav
```

### Bygg ett arrangemang

```text
cue kvall loop 112 2
arrange vers*2 svar

section vers 4
pluck 0.28 -0.15 | D4:2 F4 A4 .:2 E4:2
bass  0.20  0.00 | D2:4 A2:4

section svar 4
bell  0.25  0.20 | A4:3 G4 F4:2 D4:2
pad   0.10 -0.15 | D3+F3+A3:8
```

`section vers 4` ger fyra fjärdedelsslag. Med två steg per slag ska varje rad i
delen innehålla åtta steg. `D4:3` håller tonen i tre steg, `.:3` pausar lika
länge och `D3+F3+A3:8` håller ackordet en hel takt. Alla spår i en del börjar
samtidigt. Lägg till en paus i början för ett senare inträde.

`arrange vers*2 svar` spelar versen två gånger och svaret en gång. Varje ljud har
sina egna delnamn och en arrangemangsrad, som kan stå före eller efter delarna.
Korta händelseljud kan fortfarande skrivas med instrumentrader direkt under
`cue`. För en loopande spelbakgrund väljer du `loop`. För ett steg, en fanfar
eller en låt med ett slut väljer du `once`.

## Ändra ljuden i Signal Leap

Kör från reporoten. Gör till exempel sista tonen i `victory` högre eller lägg till
en fjärde `step`. Ändringarna läses från din kopia varje gång du kör ett kommando.

```sh
cp examples/arcade/audio/signal-leap.stormscore /tmp/min-musik.stormscore
cd packages/storm-audio
dunder run tools/score.ddr -- /tmp/min-musik.stormscore
dunder run tools/score.ddr -- /tmp/min-musik.stormscore step --play 2
dunder run tools/score.ddr -- /tmp/min-musik.stormscore victory /tmp/seger.wav

cd ../../examples/arcade
dunder run -- --game platformer --soundtrack /tmp/min-musik.stormscore
dunder run tools/preview-soundtrack.ddr -- /tmp/omgang.wav /tmp/min-musik.stormscore
```

Det första verktyget listar ljuden, spelar ett valt ljud eller skriver stereo-WAV.
Variantnumret börjar på 1 och kan utelämnas för den första varianten. Vid
provlyssning spelas en loop två varv så att skarven hörs. WAV-exporten innehåller
precis ett varv. Det andra verktyget spelar båda banorna med demoinmatning och
sparar hela mixen genom segerfanfarens sista ton.

## Notfilen

```text
# Kort belöning i D-moll
cue reward once 120 4
bell  0.30  0.20 | D5 F5 A5 - | F5 - - .
pluck 0.18 -0.25 | D3 .  A3 . | D4 - . .

# Två takter, åttondelar vid 96 BPM
cue harbour loop 96 2
pad   0.12 -0.20 | D3+F3+A3 - - - - - - . | Bb2+D3+F3 - - - - - - .
bass  0.18  0.00 | D2 - . . A2 . . .       | Bb1 - . . F2 . . .
```

En rubrik har formen `cue NAMN once|loop BPM STEG_PER_SLAG`. En instrumentrad börjar på steg noll i sitt ljud eller sin del. Skriv instrument, volym (0 till 1), stereobalans
(−1 vänster, 0 mitt, 1 höger), ett lodstreck och noterna. Tempo anges i
fjärdedelar per minut. Vid 120 BPM och fyra steg per slag varar ett steg 125 ms.

| I en notrad | Vad som hörs |
| --- | --- |
| `D4`, `F#4`, `Bb3` | Ny ton. Oktaverna 1–7 och både kors och b stöds. |
| `D4+F4+A4` | Ett ackord med gemensamt anslag. |
| `-` | Föregående ton eller ackord hålls ett steg till. |
| `.` | Paus i ett steg. Instrumentets efterklang får klinga ut. |
| `\|` | Visuell taktindelning mellan celler. |
| `# kommentar` | Kommentar från tecknet till radslutet, när det börjar ett eget ord. |

Instrumenten är `pluck` (knäppt sträng), `bell` (klocka), `bass`,
`pad` (mjuk ackordklang), `pulse` (chipklang med 25 procents pulsbredd),
`drum` (dämpat slag med fallande tonhöjd) och
`brush` (kort, brusigt anslag). Kombinera gärna ett lågt `drum` med ett svagt
`brush` för en fotisättning. Variera not, volym och stereobalans mellan stegen.
En kort stigande fras passar en belöning. Lägg till bas och ackord om en större
händelse ska få ett tydligare musikaliskt avslut.

För ett ljud utan delar bestämmer den längsta raden rutnätets längd. Ett engångsljud behåller också
sista tonens avklingning. I en loop viks avklingningen runt till början, så att
varvet alltid håller tempot. Vid överstyrning sänks hela klippet lika mycket i
båda kanalerna. Behåll volymmarginal mellan klipp som ska spelas tillsammans.

## Koppla en spelhändelse till ljud

Läs filen med `score.read(filnamn, text)` och skapa banken med
`soundtrack.Bank::from_score(&partitur)`. Slå upp namnen när banan laddas.
Saknade namn ger fel direkt. Spelets regler kan sedan skicka typade händelser.

```dunder
import audio
import audio.soundtrack

fn arrive(bank: &mut soundtrack.Bank, reward: soundtrack.Effect, harbour: soundtrack.Music) -> Result<(), string> {
    _ := bank.trigger(reward)?
    bank.background(harbour, audio.RATE / 3)
}
```

- `bank.effect("reward")` binder ett engångsljud. Flera `once` med samma namn
  spelas i turordning. Ett nytt steg utlöses när en fot sätts ned eller när
  spelaren gått en viss sträcka på marken.
- `bank.music("harbour")` binder en loop. `background` startar den eller växlar
  från föregående musik med övertoning i angivet antal stereoramar. Upprepade
  anrop med samma stycke låter det fortsätta i takt. `stop_music` tonar ut
  bakgrunden medan en fanfar kan klinga färdigt.
- Inspelade ljud använder samma API. Lägg till en avkodad WAV med
  `bank.add_effect(namn, klipp)` eller `bank.add_music(namn, klipp)`.
- Använd `bank.service(&mut output, pausad)` i spelloopen och
  `bank.restart(&mut output)` vid omstart. För offlineexport fyller
  `bank.render(&mut buffert)` nästa ljudblock. `bank.idle()` anger när alla
  röster är klara.

Signal Leap väljer bakgrund efter bana, växlar musik när fyren nås och tonar ut
den vid vinst eller fall. Egna filer till just det spelet behöver samma
händelsenamn som originalet. Andra spel väljer sina egna namn.
[Spelets ljudkoppling](../../examples/arcade/src/platform_sound.ddr)
