# Sjöljus

Välj en dyklampa, prova linsöppning och pulsljus och utrusta kitet för dyket. Lagun använder ljus, rundad form och en lista med ikoner. Korall använder mörka paneler, mindre radier och flikar. De delar modell, kontroller och rendering.

```sh
cd examples/ui
dunder build --locked
dunder run --locked
```

Dra i förhandsvisningen för att vända lampan eller använd `W`, `A`, `S` och `D`. `R` centrerar vyn. Klicka på en profil eller använd `Tab`, `Shift+Tab` och uppåt- och nedåtpil för att byta fokus. `Enter` eller mellanslag aktiverar det fokuserade valet. Vänster- och högerpil justerar linsöppningen när skjutreglaget har fokus. **Utrusta** väljer inställningarna för den aktuella spelsessionen. **Återställ** återgår till den valda profilens grundvärden och centrerar lampan.

På macOS kan exempelappen även startas via LaunchServices.

```sh
dunder build --locked --app
open build/arm64-macos/sjoljus.app
```

## Bildprover

```sh
dunder run --locked -- --capture lagun.ppm --width 1200 --height 760 --scale 2
dunder run --locked -- --skin korall --capture korall.ppm --width 1200 --height 760 --scale 2
dunder run --locked -- --skin korall --kit djup --capture smal.ppm --width 530 --height 780
```

Bredd och höjd anges i logiska punkter. En smal vy flyttar utrustningskontrollerna under lampan. En bred och låg vy behåller panelerna bredvid varandra.

`src/field.ddr` binder den publika projektloopen till den roterbara scenen. `src/panel.ddr` använder delade designtokens, ikoner och kontroller. `src/main.ddr` väljer värdens grafikenhet.

```sh
dunder test --locked
```
