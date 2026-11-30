# Partikeleffekter

## Jonstorm

Två laddade strömmar tvinnas runt stormens öga. Ljusa band visar strömmarnas
väg medan stoft och gnistor lösgör sig och fortsätter ut i rymden.

```sh
cd examples/particles
dunder run --locked
```

Styr stormens öga med pekaren. Klicka där du vill utlösa en puls, eller
tryck **mellanslag** för en puls vid pekaren eller stormens öga. **T** pausar
och fortsätter, **R** spelar om startläget och **Esc** stänger fönstret.

## Återskapa en bild

```sh
dunder run --locked -- --capture /tmp/jonstorm.ppm --seed 4771831 --tick 228 --clean
dunder run --locked -- --capture /tmp/jonstorm-puls.ppm --seed 4771831 --tick 243 --burst --clean
```

Tidslinjen kör 60 steg per sekund. `--burst` utlöser en puls vid det valda
steget och tar bilden ungefär en kvarts sekund senare. `--width` och
`--height` anger bildens mått. När fönstret öppnas används samma startläge.

## Tidvatten och egna effekter

Tidvatten är en fontän med två rörliga strömmar, skum vid vattenytan och en
manuell våg. Kopiera filen och ändra den medan förhandsvisningen kör.

```sh
cp effects/tidvatten.storm.particles.json /tmp/tidvatten.json
dunder run --locked -- --preview /tmp/tidvatten.json --tick 231 --seed 731083
```

Välj puls med vänster- och högerpil. Klicka för att utlösa den vid pekaren
eller tryck mellanslag för att utlösa den vid källan. Pausa med **T**.
I pausläge går **S** fram ett steg och upp- och nedpil spolar en sekund
framåt eller bakåt i den författade effekten. **R** återställer startläget.
Längre spolningar visar både aktuellt steg och målsteg. Den färdiga bilden
visas när simuleringen når målet.
Med `--clean` döljs titeln, partikelräknaren och tangenttipsen.

Spara samma bild på nytt med kommandot nedan. [Se Tidvatten i rörelse](../../docs/tidvatten.mp4)

```sh
dunder run --locked -- --preview /tmp/tidvatten.json --seed 731083 --tick 231 --clean --capture /tmp/tidvatten.ppm
```

## Ändra Jonstorm

Öppna [jonstorm.storm.particles.json](effects/jonstorm.storm.particles.json)
och ändra till exempel hastighet, stoftets livslängd, färgkurvor eller
antalet glödpartiklar som föds vid en träff. Prova filen i nästa körning.

```sh
dunder run --locked -- --effect effects/jonstorm.storm.particles.json
```

Behåll namnen `ion`, `arc`, `filament`, `haze`, `veil`, `shock`, `flares`
och `embers`. Jonstorms koreografi styr sändarna via dessa namn. Fler
sändare kan läggas till och ritas med sina egna utseenden. Det inbyggda
exemplet använder samma JSON-fil.

## Verifiera

```sh
dunder test --locked
dunder run --locked -- --verify-field
```

Det första kommandot provar uppspelning, styrning och puls utan grafik.
Det andra läser tillbaka pixlar från GPU-partikelfältet och mäter två
fältstorlekar i mätserier om 120 bildrutor vid 512 × 512 pixlar.
