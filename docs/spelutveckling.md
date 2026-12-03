# Bygg ett spel med Storm

Börja med en bana, ett sätt att styra och ett mätbart mål. Låt spelets
tillstånd avgöra när målet är uppnått. Använd sedan samma tillstånd för
att rita, visa målräknaren och skriva tester. Storm Arcade visar hela
flödet från handgjort innehåll till spel i ett grafikfönster.
[Spelen och deras startkommandon](../examples/arcade/README.md)

## 1. Läs innehållet och ge det spelregler

För ett rutspel kan du läsa en textbana med
`storm.content.grid.parse(källa, text, tillåtna_tecken)`. Resultatet har
bredd, höjd och celler, från övre vänstra hörnet. Parsern kontrollerar
radlängd och tecken. Låt spelet kontrollera vad rutorna betyder, exempelvis
att det finns en spelare och lika många lådor som mål. Lägg in en
standardbana med `@embed_file`. Läs en uttryckligen vald fil med
`storm.content.file.read` om spelaren ska kunna ta med egna banor.
[Parcel Works](../examples/arcade/src/sokoban.ddr) · [Arcades banformat](../examples/arcade/banor.md)

För en 3D-bana kan du börja med en `storm.scene.Graph` i kod eller öppna
ett Storm-dokument. `storm.scene.codec.decode` tolkar text i minnet.
`storm.scene.file.load` läser från disk och löser relativa textursökvägar
mot dokumentets katalog. För importerade modeller läser
`storm.assets.gltf` glTF och GLB. `storm.assets` har hjälpfunktioner för
att placera modellen och ladda upp dess geometri och texturer genom en
`gfx.Device`. [Scenformat och tillgångar](design.md) ·
[Fönsterlöst glTF-exempel](../examples/scene.ddr)

Låt spelet tolka nodernas roller. Beacon läser den aktiva kameran och
skiljer reläer från sköldar med `beacon.relay` och `beacon.barrier`.
Marble läser sin start, sina kontrollpunkter och sitt mål från samma
scenformat. Båda spelen bygger fysikkroppar från nodernas lokala
kollisionsformer och världstransformer. En namnändring i Studio är
därmed oberoende av spelreglerna.
[Beacons scenladdare](../examples/arcade/src/beacon_scene.ddr) · [Marbles banladdare](../examples/arcade/src/marble_course.ddr)

### Musik på banan

Öppna **Scenes** för att skapa en tom scen, prova en exempelscen eller
öppna en egen fil. **Library** visar även dina senast sparade och öppnade
scener. Exempelscenerna följer med appen och blir egna dokument när du sparar.
Cmd+N, Cmd+O och Cmd+S skapar, öppnar och sparar. På Linux används Ctrl.

1. Öppna **Scene music**. Välj *Mimikpanik* eller *Sista färjan* för att
   utgå från en låt, eller **New song** för ett tomt rutnät.
2. Tryck **Listen**. Varje rad är ett instrument. Markören följer aktuellt
   steg och avsnitt i låten. Klicka på ett avsnitt för att redigera det.
   Klicka på en ruta och välj en ton eller **Rest**. **Hold** förlänger
   föregående ton. **Add track** lägger till ett instrument och **Add bar**
   förlänger det aktuella avsnittet med fyra slag. Klicka på låtnamnet
   för att döpa om den.
3. Välj **Use in scene**, sedan **Save** i verktygsraden. Scenen innehåller
   noterna när du komponerar själv eller ändrar en befintlig låt.
   **Scenes → Save as…** sparar en kopia av ett tidigare sparat dokument.

Under **Audio files** kan du också välja en egen WAV eller ett
`.stormscore`-partitur. Vid flera ljud i samma partitur får du välja vilket
som ska spelas. En WAV visas som en vågform. Distribuera externa ljudfiler
tillsammans med spelet. Studio sparar deras sökvägar relativt scenen.

I **Scenes** kan du börja med **Marble run** eller **Beacon**. Välj
**Play game** för att provspela den öppna banan med dina osparade ändringar och
din valda musik. Spelraden visar låten och om den spelar eller är pausad.
Under **Inspector → Gameplay** kan du välja banans roller för ett objekt,
till exempel ett mål eller en kontrollpunkt. Spara med ett eget namn för
att fortsätta från mallen. [Marble run med musik under speltest](studio-marble.png)

För fria scener öppnar **Preview scene** en kameravy med samma musik.
Studio använder scenens aktiva kamera om den har en, annars redigeringsvyns kamera.
**Stop** återgår till scenen med ditt urval och din redigeringshistorik.
När ditt eget spel på macOS eller Linux laddar samma scen med
`storm.scene.file.load` och använder dess graf som projektets scen, spelar
Storm låten vid banstart. I ett eget projekts `dunder.toml` kan du ge
ljudutgången sitt eget beroendealias `audio`. Använd samma Git-repo och
fulla revision som för `storm`, med `subdir = "packages/storm-audio"`,
`capabilities = ["unsafe"]` och `native_libs = ["c"]`.
[Arcades beroenden](../examples/arcade/dunder.toml)

Paus pausar musiken och omstart börjar låten från
början. WAV och ljud märkta `loop` upprepas. Ett ljud märkt `once` spelas
en gång. I ett Canvas-spel skickar du med den laddade grafen när du skapar
projektet.

```dunder
level := file.load("banor/kryptan.storm.json")?
project := canvas.project_with_scene(move game, move level.graph)
```

[Musikpanelen i Studio](studio-musik.png) · [Komponera egna låtar](../packages/storm-audio/score.md)

### Förgrena en berättelse över flera banor

Lägg kapiteltexten i separata filer. Låt `storm.story.compile` slå upp
länkar mellan kapitlen vid laddning och starta sedan en `State` på ett
stabilt scen-id. Kör `state.choose` när spelaren väljer en replik. Vill du
koppla dialogen till en 3D-värld kan du sätta en flagga med `state.set_flag`
när spelaren exempelvis lämnar ett brev till lotsen. Ett senare val med
`?lotslofte` kräver att den flaggan är satt.

Spara med `storm.story.save_file.save`. Sparfilen behåller scenens och
flaggornas namn, så att du kan lägga till och flytta innehåll under
utveckling. Nattpost använder samma mekanism för att byta till ett nytt
manus i ett öppet fönster. Om den nya versionen saknar spelarens
aktuella scen kan spelaren fortsätta i den föregående versionen.
[Körbart exempel och manusformat](../examples/nattpost/README.md) · [Bytet av berättelse i Nattpost](../examples/nattpost/src/reload.ddr)

## 2. Stega spelet vid 60 Hz

`fixed_update` är steget där spelet flyttar figurer, löser kollisioner
och räknar poäng. Använd `storm.time.TICK_SECONDS` när reglerna behöver
sekunder. `gfx.Input.down` avläser en hållen tangent, till exempel gas.
`gfx.Input.hit` avläser en ny tryckning, till exempel hopp. Välj
`sample` för information om den aktuella bildrutan, såsom pekarens
läge och fönstrets storlek.

Loopen kan köra flera spelsteg för samma bildruta. En tryckning levereras
då till det första steget. Spara föregående och aktuell position när du
vill interpolera ritningen med `alpha`. Ett exakt läge ger `alpha = 1.0`.
Håll den interpolerade positionen i presentationen så att den fasta
simuleringen använder sina egna steg även under ojämn bildtakt.
[Transporten i `storm.app`](../packages/storm/src/app.ddr) ·
[Marbles simulering och kameraföljning](../examples/arcade/src/marble.ddr)

Låt `commands` översätta tangenttryckningar och HUD-knappar
till `app.Commands`. Motorn hanterar paus och enstegning genom
`app.Action.TogglePause` och `app.Action.Step`. `Restart` anropar
projektets `restart` och nollställer transportklockan. `Quit` avslutar
sessionen. Spelet väljer vilka tangenter som utlöser varje kommando.
[Arcades gemensamma tangentbindningar](../examples/arcade/src/controls.ddr)

## 3. Rita i 2D eller 3D

### 2D med Canvas

Implementera `storm.app.canvas.Game` och omslut spelet med
`canvas.project(game)`. Motorn ritar Canvas direkt på bildytan. Välj
`app.Hud.Text` om spelbilden innehåller text och `app.Hud.Graphics` för
former och bilder. `storm.draw2d.fit` anpassar en virtuell spelplan till
bildytan med samma skala på båda axlarna. Använd samma `Viewport` för
ritning och för att översätta pekarens läge med `unproject`.

Här rör sig en markör med piltangenterna. R återställer, Q pausar och
Esc avslutar sessionen.

```dunder
import gfx
import storm.app
import storm.app.canvas
import storm.draw2d
import storm.text
import storm.ui
import storm.ui.layout

struct Marker { x: i32 }

impl canvas.Game for Marker {
    fn commands(&mut self, keys: &gfx.Input, move action: app.Action) -> app.Commands {
        mut command := app.Commands::from_action(move action)
        if keys.hit(.R) { command.restart = true }
        if keys.hit(.Q) { command.toggle_pause = true }
        if keys.hit(.Escape) { command.quit = true }
        command
    }

    fn fixed_update(&mut self, keys: &gfx.Input) {
        if keys.down(.Left) && self.x > 0 { self.x -= 3 }
        if keys.down(.Right) && self.x < 612 { self.x += 3 }
    }

    fn restart(&mut self) { self.x = 36 }

    fn draw_hud(&mut self, layer: &mut ui.Canvas, atlas: &text.Atlas,
        frame: &app.HudFrame) -> app.Action {
        view := draw2d.fit(layout.rect(0.0, 0.0, frame.width, frame.height), 640.0, 360.0)
        view.fill(&mut layer, &ui.rgb(0.09, 0.13, 0.22))
        view.disc(&mut layer, f32(self.x) + 14.0, 180.0, 14.0, &ui.rgb(0.48, 0.87, 0.71))
        .Idle
    }
}
```

Skapa `canvas.project(Marker { x: 36 })` och starta det som ett
`app.Project`. För en 2D-animation kan du lagra `alpha` i `canvas.Game.interpolate`
och använda den när du ritar. Projektet kan också välja en egen
`canvas_background` för kanterna runt den virtuella spelplanen.
[Signal Leaps Canvas-projekt](../examples/arcade/src/platformer.ddr) ·
[Night Orchards interpolerade figurer](../examples/arcade/src/defense.ddr) ·
[Knappar, teman och fokus](ui.md)

### 3D med scengraf

Implementera `app.Project` och lämna grafen genom `graph`. I `output`
uppdaterar du de noder som ska synas i den aktuella posen och kör
`graph.propagate()` för att uppdatera världstransformerna. Skapa
`app.Output` med kameran, bildförhållandet och en `gfx.Sky`. Du kan
välja skuggor, efterbehandling och en separat miljö för belysningsprovet.
Använd `draw_hud` för till exempel en poängräknare ovanpå scenen.
[First lights projekt](../src/first_light/app.ddr) ·
[Marble med `storm.physics.world`](../examples/arcade/src/marble.ddr) ·
[Fysikens funktioner och gränser](physics.md)

Hantera GPU-resurser genom `app.ProjectLifecycle`. Ladda upp i `setup`
och lämna tillbaka projektets resurser i `release`. Ett projekt som
byter scen kan ansluta `switch_scene`. Med `ProjectRender` får spelet
rita extra kameror till texturer före huvudscenen eller lägga in eget
ritarbete i huvudpasset. [Sjöljusets livscykel](../examples/ui/src/field.ddr) ·
[Grafikgränssnitt och egna shaders](rhi.md)

## 4. Starta i ett fönster och redigera i Studio

Låt spelets `src/main.ddr` välja öppningsfunktion för plattformen.
`app.run` äger sitt fönster och kör projektet. `app.run_on` tar emot en
`gfx.Device` och en egen `gfx.FrameSource`. Använd `app.session` för att
köra flera projekt i ett fönster som programmet redan äger. Arcade använder
den vägen för biblioteket och spelen. `session_on` gör motsvarande med
en egen bildkälla. I ett separat spel låser du paketens Git-versioner
med fulla commitidentifierare och checkar in `dunder.lock`. En app som
importerar `storm.app` ger motorberoendet `filesystem` och `stdio`.
[Arcades plattformsval](../examples/arcade/src/main.ddr) ·
[Körning av ett enskilt spel](../examples/arcade/src/play.ddr) ·
[Paket och kapabiliteter](design.md#1-paketgränser)

Öppna det medföljande Beacon-dokumentet i Studio från reporoten.

```sh
dunder run --locked -- --document examples/arcade/levels/beacon.storm.json
```

Välj ett objekt i vyn eller Outliner. Flytta det i Inspector och använd
Undo eller Redo för att jämföra lägen. Koppla vid behov en lokal
`--editor-session FIL` och spara en kopia med `editor_save`. Starta
sedan Beacon med `--level` och den sparade filen. Det provar att både
utseendet och spelträffen följer ändringen.
[Hela Studio och Beacon-övningen](../examples/arcade/banor.md#flytta-ett-relä-i-beacon) ·
[Studio-kommandon och dokument](../README.md#spara-och-redigera-en-studio-scen)

## 5. Testa reglerna och den renderade bilden

1. Skriv `@test` för laddningsfel, regler, omstart och slutlägen. Bygg
   `gfx.Input` i testet och stega med samma funktion som live.
   Kontrollera både att rätt indata når målet och att inaktivitet
   eller fel väg ger förväntat resultat.
2. Kör ett bestämt antal steg och fånga en bild. Arcade kan göra det via
   `--game ID --tick N --capture FIL.ppm`. Granska HUD, färger och
   spelobjekt i både stor och liten bild.
3. Kontrollera fönster, tangentbord och mus på respektive plattform.
   En `FrameSource` med förberedda händelser provar spel- och runtimekod.
   Operativsystemets egna indata och fönsterstorlekar behöver ett
   fönsterprov på Metal respektive Vulkan.

```sh
(cd examples/arcade && dunder test --locked)
(cd examples/arcade && dunder run --locked -- --game beacon --tick 180 --capture /tmp/beacon.ppm)
```

[Beacons scen- och träffprov](../examples/arcade/tests/beacon.ddr) ·
[Prism Reachs prov för mus, regler och tangentbordsrepetition](../examples/arcade/tests/tactics.ddr)

## Paketera och dela

Kör från Storms reporot. Paketverktyget läser spelets namn och version ur
`dunder.toml`, bygger med `--locked` och skriver arkivets absoluta sökväg.

```sh
dunder run --locked tools/ship.ddr -- examples/nattpost
dunder run --locked tools/ship.ddr -- examples/arcade --target x86_64-linux
```

| Mål | Vad du skickar | Vad spelaren gör |
| --- | --- | --- |
| `arm64-macos` | `storm-nattpost-0.1.0-arm64-macos.zip` | Packa upp och öppna **Nattpost.app** på en Mac med Apple Silicon. |
| `x86_64-linux` | `storm-nattpost-0.1.0-x86_64-linux.tar.gz` | Packa upp och kör `./Nattpost/storm-nattpost` på x86-64 Linux. |

Förvalt mål är byggdatorns plattform. Mac kan bygga båda arkiven. Med
`--target x86_64-linux` korskompilerar Dunder direkt på Mac till en
x86-64 ELF-binär och packar den lokalt med spelets resurser. Linux kan
också bygga Linux-arkivet. Filerna hamnar i spelets `build/dist/`.
`--output DIR` väljer en annan katalog, relativt den som kör kommandot.
En lyckad ompaketering ersätter arkivet för samma spel, version och mål.

### Använd i ett eget spelrepo

Du kan ange en extern projektkatalog direkt. Om du paketerar ofta kan du
bygga verktyget en gång som ett Dunder-tillägg. Kör första raden från
Storms reporot och den sista i katalogen med ditt eget `dunder.toml`.

```sh
dunder build --locked tools/ship.ddr -o "$HOME/.dunder/bin/dunder-ship"
cd /sökväg/till/spelet
dunder ship
```

Katalogen `content/` följer med automatiskt om den finns. Resurser som
använder `@embed_file` eller `@embed_bytes` ingår redan i den byggda
binären. För att välja visningsnamn och andra externa filer, lägg en
valfri `ship.toml` bredvid spelets `dunder.toml`.

```toml
name = "Min hamn"
resources = ["levels", "textures", "fonts/ui.ttf"]
```

Resurslistan ersätter förvalet. Lägg till `"content"` om den också ska
följa med. Filernas relativa sökvägar bevaras. I ett installerat spel ger
`storm.app.package.resources()` den absoluta resursroten även när spelet
startas från en annan katalog. Modulen behöver `filesystem` och `process`.
`SavePath.User` ger sparfiler en egen plats under användarens datakatalog,
så att en ny spelversion kan ersätta den förra på disk.
[Nattposts sökvägar och spelstart](../examples/nattpost/src/main.ddr) ·
[Spelarens sparfiler](../packages/storm/src/app/package.ddr)

### På spelarens dator

Nattpost och Arcade använder systemets Metal på Mac. På Linux använder
de glibc. För att öppna ett spelfönster på Linux behövs SDL2
(`libSDL2-2.0.so.0`), Vulkan (`libvulkan.so.1`) med en fungerande drivrutin
och ett typsnitt som DejaVu Sans eller Liberation Sans. Nattposts textläge
går att spela med `--headless`.

### Publicera en nedladdningsbar Mac-app

Standardpaketet har en ad hoc-signatur för lokal provning. För distribution
med Gatekeeper behöver du ett Developer ID Application-certifikat i
nyckelringen och en profil för Apples notarietjänst. Med dem kan samma
verktyg färdigställa en ZIP för nedladdning.

```sh
dunder ship --target arm64-macos --output build/release \
  --developer-id "Developer ID Application: Företag (TEAMID)" \
  --notary-profile "spelutgivning"
```

Byt till ditt certifikatnamn och din nyckelringsprofil. Med
`--developer-id` signeras appen med Hardened Runtime och en tidsstämpel.
`--notary-profile` skickar arkivet till Apple och väntar på besked.
Efter godkännande fästs biljetten på appen och verktyget skapar den
slutliga ZIP-filen. Om Apple avslår ansökan finns det tidigare arkivet kvar.
[Skapa en profil och förbered appen för notarisering](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow)

## Nuvarande gränser

Storms publika spelinmatning täcker tangentbord och pekare. Pulse Relay
använder ljudutgångens klocka för att spela toner och bedöma träffar.
Mixern kan också köras fönsterlöst. [Ljud i ett spel](../packages/storm-audio/README.md)

Arcade levererar filbanor för sex spel och använder
spelspecifika ruttecken eller scennoder med spelroller. Spelspecifika regler
som vågor, poäng och kontrollpunkter behöver uttryckas i spelets kod.
[Indatatyperna](../packages/storm-gfx/src/gfx.ddr) ·
[Motorns roadmap](next-steps.md)

## Bygg med agenter och `storm-server`

Skapa ett nytt spelprojekt med serverstöd och spelkontrakt från start:

```sh
dunder run tools/new-game.ddr -- mitt-spel ../mitt-spel
```

Spelets `storm.toml` beskriver scener, `.glb`-modeller och tillåtna
spelroller/kollisionsformer. Starta spelets lokala server med `--serve` (som
automatiskt skapar `.storm/server.json` och läser in `storm.toml`), sätt
`STORM_ACTOR=<roll>` och arbeta mot samma scen från både agenter (`--ctl brief`,
`--ctl spatial.query ...`, `--ctl sandbox.*`, `--server-mcp`) och människan i
Storm Studio (`--server .storm/server.json`).
[Guiden för `storm-server`](../packages/storm-server/README.md) ·
[Agent-skillen `storm-game-dev`](../.agents/skills/storm-game-dev/SKILL.md)
