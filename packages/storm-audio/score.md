# Skriv musik och händelseljud

En `.stormscore` är en textfil med namngivna ljud. Ett namn kan stå för ett fotsteg,
en fanfar eller flera takter musik. Signal Leap har tre varianter av `step`, två
bakgrundsstycken och egna ljud för hopp, landning, banbyte, fall och vinst.
[Signal Leaps redigerbara musik](../../examples/arcade/audio/signal-leap.stormscore)

## Prova en ändring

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

En rubrik har formen `cue NAMN once|loop BPM STEG_PER_SLAG`. Varje instrumentrad
under den börjar på steg noll. Skriv instrument, volym (0 till 1), stereobalans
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

De sex instrumenten är `pluck` (knäppt sträng), `bell` (klocka), `bass`,
`pad` (mjuk ackordklang), `drum` (dämpat slag med fallande tonhöjd) och
`brush` (kort, brusigt anslag). Kombinera gärna ett lågt `drum` med ett svagt
`brush` för en fotisättning. Variera not, volym och stereobalans mellan stegen.
En kort stigande fras passar en belöning. Lägg till bas och ackord om en större
händelse ska få ett tydligare musikaliskt avslut.

Den längsta raden bestämmer rutnätets längd. Ett engångsljud behåller också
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
