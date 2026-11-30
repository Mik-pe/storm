# Bygg gränssnitt med Storm

Sjöljus är ett körbart exempel på en utrustningsvy. Lagun har rundade
kontroller och en lista med ikoner. Korall använder tätare mått, mörka ytor
och en flikrad för samma val. När du utrustar lampan följer valet med
mellan utseendena. [Projektkoden](../examples/ui/src/field.ddr) · [Teman och layout](../examples/ui/src/panel.ddr)

| Lagun | Korall |
| --- | --- |
| ![Ljus vy med lampa och utrustningslista](sjoljus-lagun.png) | ![Mörk vy med samma lampa och utrustningsflikar](sjoljus-korall.png) |

## Ge komponenterna ett tema

Utgå från `theme.paper()` eller `theme.graphite()`. Välj eventuell täthet
med `with_density`. Sätt sedan projektets palett, typgrader och mått.
Färgerna har roller för bland annat ytor, text, markering, fokus och
nedtryckta knappar. Samma mått styr reglagets ritade spår och var musen
kan gripa det.

```dunder
import storm.ui.theme
import storm.ui.layout
import storm.ui.view

enum Action { Equip }

fn loadout_theme() -> theme.Theme {
    mut skin := theme.paper().with_density(.Comfortable)
    skin.metrics.radius = 14.0
    skin.type_scale.heading = 24.0
    skin
}

fn equip_button(area: layout.Rect) -> view.View<Action> {
    mut panel := view.View<Action>::new()
    panel.button(area, view.key(1, 0), "Utrusta", .Primary, .Equip)
    panel
}
```

Lagra en `view.State` i ditt projekt. Bygg vyn från spelmodellen i
`draw_hud` och anropa `view.frame_themed` med tillståndet, temat och
bildrutans indata. Funktionen returnerar högst en typad händelse.
`Press` aktiverar en handling, `Slide` bär ett numeriskt värde och
`Text` bär text. Ge varje kontroll en stabil nyckel så att fokus och
pågående gester följer rätt objekt när du sorterar listan.

## Utforma en vy som fungerar i flera storlekar

Lägg ut kontrollerna i logiska fönsterpunkter. `layout.Stack` fördelar en
rad eller kolumn. En undervy kan klippas, skrollas eller visas som en
modal dialog. Klippgränsen styr ritning, pekarträffar och tangentbordsfokus.

- `button_icon` kombinerar en ikon med en etikett. `tab` visar det valda
  alternativet och `disclosure` öppnar eller stänger en grupp.
- `slider_formatted` tar en sträng för presentationen. Sjöljus visar
  linsöppningen i procent och får ändå ett numeriskt värde vid ändring.
- `exact_slider` låter användaren dra, stega med piltangenterna eller
  skriva ett tal. `edit_field` håller ett namn som utkast tills Retur
  godkänner det. Esc avbryter. Ett ogiltigt värde kan rättas på plats.
- För bilder och egen grafik använder du `ui.Canvas`. Välj
  `app.Hud.Text` när kontrollerna behöver text. Med
  `Project.font_raster_size` kan du begära högre rasterupplösning för stora
  rubriker. Värdet anges i logiska punkter och skalas med pixeltätheten.
- För en 3D-förhandsvisning i en del av fönstret ger
  `Camera.framed_projection` både scenens projektion och de strålar som
  används för himlen och för att träffa objekt med pekaren.

## Arbetsytan i Studio

**Workspace** sparar tema, täthet, bredd och synlighet för sidopanelerna.
Scendokumentet kan delas med någon som föredrar en annan layout.
På macOS finns filen i `~/Library/Application Support/Storm/studio-settings.json`.
På Linux används `$XDG_CONFIG_HOME/storm/studio-settings.json` eller
`~/.config/storm/studio-settings.json`. **Reset defaults** återställer
den förvalda arbetsytan.

För reproducerbara bilder använder `--capture` förvalda inställningar.
Ange `--studio-settings FIL` för att använda en sparad arbetsyta även vid
bildfångst. [Inställningsformatet](../packages/storm-studio/src/editor/preferences.ddr)
