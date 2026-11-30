# Storm Audio

Storm Audio mixar spelens ljud i Dunder. Samma mixer kan skriva stereosamplingar till
en minnesbuffert eller spela genom datorns standardutgång. Pulse Relay använder den
för att ge varje bana en egen ton och spela ackord på en gemensam ljudklocka.

Signal Leap använder samma utgång för varierade steg, händelsefanfarer och
loopande bakgrundsmusik. Redigera tonerna i en textfil och lyssna på en
enskild effekt eller hela spelomgången. För en egen låt finns en spelbar mall,
återanvändbara verser och refränger samt en JSON-kontroll för agenter. [Skriv musik och händelseljud](score.md)

## Spela i Storm Arcade

```sh
cd examples/arcade
dunder run -- --game rhythm
```

Tryck mellanslag för att starta, A/S/D för att träffa tonerna och Q för att pausa.
På macOS använder ljudutgången systemets OpenAL. På Linux behövs
`libopenal.so.1` från OpenAL Soft. Arcade spelar vidare visuellt om enheten saknas.

## Använd mixern

Lägg till paketet från Storms Git-repo med `subdir = "packages/storm-audio"` och
full commitidentifierare. Exemplen använder beroendealiaset `audio`. WAV-läsaren
och mixern kan användas utan enhet, fönster eller filåtkomst. Spelets huvudprogram
öppnar utgången via `audio.desktop.open()` och skickar den vidare som `audio.Output`.
[Arcades manifest](../../examples/arcade/dunder.toml) · [Arcades huvudprogram](../../examples/arcade/src/main.ddr)

```dunder
import audio
import audio.wav

fn start(mixer: &mut audio.Mixer, data: &[]u8) -> Result<audio.VoiceId, string> {
    bell := mixer.add(wav.decode(data)?)
    mut play := audio.once()
    play.gain = 0.7
    play.pan = -0.25
    mixer.schedule(bell, mixer.cursor() + i64(audio.RATE / 2), play)
}
```

Skapa mixern med `audio.Mixer::new()` och registrera varje klipp en gång. WAV-läsaren
tar RIFF/WAVE i mono eller stereo med 8-, 16-, 24- eller 32-bitars heltals-PCM
eller normaliserad 32-bitars float. Ett monospår går till båda kanalerna.
`wav.decode_limit` sätter en egen gräns i stereoramar. Standardgränsen är
16 777 216 ramar. Klippen ligger i minnet. Egna ljud kan också byggas med
`audio.Clip::new(hz, samples)` och normaliserade flyttalsvärden.

- `play` startar vid nästa mixposition. `schedule` tar en absolut position.
  Vid 48 kHz är 48 000 stereoramar en sekund. Starttider före mixpositionen ger fel.
- Upp till 256 röster kan vara aktiva eller vänta på sin start. Varje röst har
  egen hastighet, loop, volym och stereobalans. Ett rösthandtag gäller i sin mixer.
- `fade` ändrar röstens nivå under ett angivet antal utgående ramar.
  `release` tonar ut och frigör rösten. `stop` stoppar den direkt vid mixpositionen.
  `set_gain` styr huvudvolymen. Summan begränsas till intervallet −1 till 1 vid utgången.
- `render` fyller en återanvändbar buffert av `audio.Sample`. Vid ändrad
  samplingsfrekvens eller hastighet används ett fönstrat sinc-filter. Röster med
  samma frekvensförhållande delar filtertabell. Vid loopning läser filtret över
  skarven mellan klippets slut och början.

## Ljudklocka i ett spel

Anropa `output.service(&mut mixer, paused)` en gång per visad bildruta på samma
tråd. Returvärdet är enhetens uppspelningsposition i stereoramar. Tidsstämpla
spelarens indata med den positionen. `mixer.cursor()` anger första ramen som
fortfarande går att ändra. Skillnaden är ljudet som redan ligger i kön.
Kön rymmer 3 072 ramar, alltså 64 ms. Om spelet stannar längre kan ett avbrott
höras. Uppspelningen fortsätter vid nästa anrop från den sist levererade ramen.

Paus fryser uppspelningspositionen och behåller kön. Använd
`output.reset(&mut mixer)` vid omstart för att kasta kön och schemat och börja
från ram noll. Klippen kan användas igen. Pulse Relay läser knapptryck vid
spelets indatapollning. Fördröjningen från fysisk tangent och högtalare beror
även på tangentbordet och vald ljudutgång.

## Verifiera

Kör från `packages/storm-audio`.

```sh
dunder test
dunder run tools/selftest.ddr
dunder run tools/bench.ddr
```

Självtestet spelar en kort 440 Hz-ton och kontrollerar klockan vid paus,
återupptagning, tömd kö och omstart. Prestandaprovet mixar 32 samtidiga röster
från 48 respektive 44,1 kHz och anger median och p95 för ett block om 512 ramar.
