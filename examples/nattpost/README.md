# Nattpost

Din postbåt är lastad när färjetrafiken stängs efter en storm. I säcken
ligger ett brev till Hållskär som måste kvitteras före nästa överfart.
Vad du hinner ta reda på under natten avgör vad du kan göra i gryningen.
Kampanjen har sex kapitel, 55 scener, 92 val och fyra slut.

## Spela

```sh
cd examples/nattpost
dunder run --locked
```

Klicka på ett val eller använd upp/ned och Retur. Rulla i texten eller
tryck mellanslag för att läsa vidare. **S** sparar, **F** fortsätter
från sparfilen och **R** börjar om. Du kan även använda knapparna i
fönstrets överkant. Under utveckling hamnar `nattpost.save` i katalogen
där spelet startas. Det paketerade spelet sparar under
`~/Library/Application Support/se.mikpe.storm.nattpost/` på Mac och
`${XDG_DATA_HOME:-~/.local/share}/se.mikpe.storm.nattpost/` på Linux.
Du kan flytta eller byta ut spelet och fortsätta med samma sparfil.
Med `--save FIL` kan flera personer ha egna sparningar.
I korta fönster växlar Tabb mellan **Berättelse** och **Val**. Din plats
i den rullade texten följer med när du växlar tillbaka.

Spela två val, spara och öppna samma scen i en ny process.

```sh
dunder run --locked -- --route 2,1 --save /tmp/min-nattpost.save --write-save
dunder run --locked -- --continue --save /tmp/min-nattpost.save
```

## Skriv medan spelet körs

Öppna [första kapitlet](content/01-kajen.story), ändra texten bakom
`= Sista säcken` och tryck **T** i spelfönstret. Den nya titeln visas.
Din plats och de beslut som redan är tagna följer med. Om du har skrivit
ett mål som saknas visar spelet fil, rad och kolumn. Du kan fortsätta
spela den fungerande versionen medan du rättar texten och trycker T igen.

Varje kapitel är en UTF-8-fil med ändelsen `.story` i [content](content).
Lägg en ny fil där och länka till den från ett befintligt val. Samma scen
kan ha inkommande länkar från flera kapitel. Behåll scenens id när du
byter titel eller flyttar den mellan filer, så hittar även äldre sparfiler rätt.

```text
@ bod.dorr
= Lotsboden
Kroken för extranyckeln är tom. På bordet ligger en kvittens med gårdagens datum.

> bod.bord | Läs kvittensen | +last_kvittens
> kaj.start | Gå tillbaka till kajen

@ bod.bord
= En underskrift
Någon har redan hämtat lyktan.
> bod.dorr | Lägg tillbaka kvittensen
```

`+` sätter en flagga när valet görs och spärrar samma val när flaggan
redan är satt. `?last_kvittens` på ett annat val kräver att spelaren har
läst kvittensen. Ett val får ha flera villkor. En scen utan utgående val
är ett slut. Tomrader delar stycken, och `//` inleder en kommentarrad.

## Provspela utan fönster

```sh
dunder run --locked tools/story.ddr -- check content
dunder run --locked tools/story.ddr -- audit content
dunder run --locked tools/story.ddr -- show content kaj.marta
dunder run --locked tools/story.ddr -- walk content kaj.piren kaj.marta
dunder run --locked -- --route 2,1 --capture /tmp/marta.ppm
dunder test --locked
```

`check` hittar brutna länkar och räknar de slut som nås genom länkarnas
struktur. `audit` börjar med tomma flaggor och följer valvillkoren i
manuset. Varje kombination av scen och satta flaggor räknas som ett
tillstånd. Rapporten listar möjliga slut och visar scen-id och flaggor
om alla val har spärrats eller om en väg kan fortsätta utan att nå slut.
Rapporten visar upp till tio exempel med högst tio flaggnamn per
exempel och räknar även resten. I båda fallen avslutas kommandot med
status 1. Kampanjtestet använder
samma analys och kontrollerar att varje nåbart tillstånd har en väg till
ett av de fyra sluten. [Kampanjtest](tests/campaign.ddr)

För ett eget manus anger du katalog och startscen. Standardgränsen är
100 000 nåbara tillstånd. Om gränsen överskrids får du en diagnos om att
analysen är ofullständig och status 1. Ange `--max-states` för att ändra
gränsen. Använd `walk` för att provspela en viss följd av scen-id.

```sh
dunder run --locked tools/story.ddr -- audit /tmp/mitt-manus bod.dorr --max-states 20000
```

## Använd berättelsen i ett annat spel

`storm.story` kompilerar ett antal namngivna textkällor till en graf.
Starta på en scen med `graph.start(id)`, låt spelet visa tillgängliga
val med `state.available` och verkställ ett val med `state.choose`.
Ett vanligt 3D-spel kan exempelvis kalla `state.set_flag` när spelaren
hittar ett brev. Därmed öppnas samma dialogval som i en ren textberättelse.
Sparfilen innehåller kampanj-id, scen-id och flaggor. En annan kampanj
eller ett borttaget aktivt scen-id ger ett laddningsfel.
[Berättelsemotorn](../../packages/storm/src/story.ddr) · [Nattposts spelkod](src/journey.ddr)
