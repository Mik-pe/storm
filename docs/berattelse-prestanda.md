# Från ändring till provspel i Nattpost

Nattpost visade ett redigerat berättelseutdrag på **61 ms på Apple M5** och **73 ms på Mikparchy** med samma binär. Kontroll av utdraget utan grafik tog omkring 2 ms. En ändrad Dunder-regel, ombyggnad och ett provval med bild tog **279 ms respektive 967 ms**.

## Mätning

Median av fem repetitioner efter en uppvärmning för varje moment. Byggtiden börjar vid start av `dunder build --locked --offline -o <binär>` med föregående binär borttagen och slutar när kompilatorprocessen har avslutats. Beroendena och filcachen är varma, inkrementell byggnad används inte och kompilatorn väljer själv antal jobb. Tiden mäts med Dunders monotona klocka. Textmätningen börjar före skrivning av den ändrade filen och omfattar processstart, inläsning och kontroll av text eller en ny bildfil. Bilderna är PPM i 800 × 480. Ingen bild från en föregående körning lämnas kvar på utdatasökvägen.

Dunder 1.0.0 kördes nativt på Apple M5 med Metal och på Mikparchy, Intel Core i5-1035G7 med Intel Iris Plus och Vulkan. De två Arcade-serierna provar samma bana, indata, bildstorlek och validering. Arcade-baslinjen togs om kring slutmätningen för att jämföra den under liknande maskinlast. Nattposts rader beskriver en egen arbetslast.

| Prov | Apple M5 | Mikparchy |
| --- | ---: | ---: |
| Arcade före, ren paketbyggnad | 266,9 ms | 1 329,7 ms |
| Arcade efter, ren paketbyggnad | 272,4 ms | 1 331,0 ms |
| Arcade före, kartändring till verifierad bild | 58,5 ms | 64,6 ms |
| Arcade efter, kartändring till verifierad bild | 59,2 ms | 68,9 ms |
| Nattpost, ren paketbyggnad | 176,5 ms | 911,4 ms |
| Nattpost, textändring till verifierad scen utan grafik | 1,853 ms | 1,790 ms |
| Nattpost, textändring till verifierad bild | 60,9 ms | 73,2 ms |
| Nattpost, kompilering efter regeländring | 173,5 ms | 893,7 ms |
| Nattpost, regeländring till verifierad rutt och bild | 278,7 ms | 966,5 ms |

Det första Arcade-provet på Mikparchy under högre bakgrundslast gav 1 815 ms och 86,5 ms. En separat minneskontroll vid ren paketbyggnad gav **412 → 413 MiB** för Arcade på M5 och **468 → 469 MiB** på Mikparchy. Nattpost gav **270 respektive 302 MiB**. Mac rapporterade maximalt resident minne via `/usr/bin/time -l`. På Linux lästes kompilatorprocessens `VmHWM` ungefär varannan millisekund, vilket ger en undre gräns för toppen. Minneskontrollerna kördes utanför tidsserierna.

Rotens bygggrind `dunder run tools/build-time.ddr` på Mikparchy gav **1 099 ms före** och **1 092 ms efter**, båda med status 0 mot gränsen 20 s. En tidigare körning av baslinjen gav 22 601 ms och status 1 under samtidig Git- och Lean-aktivitet. Bygggrindens utfall beror på den faktiska maskinlasten vid körningen.

## Berättelsegrafen i minnet

Kör `dunder run --locked tools/bench-story.ddr -- all` från reporoten. Mätningen börjar med källsträngarna färdiga i minnet. För 1 000 noder genereras ett kapitel på 105 638 byte. För 10 000 noder genereras tio kapitel på sammanlagt 1 086 638 byte. Rutten har ett val per nod fram till slutet. Det första valet sätter en flagga som efterföljande val kräver, även över kapitelgränser.

Varje tal är medianen av nio prov. Grafbygge innebär parsning, länkning och validering av berättelsegrafen. Uppslag innebär 100 000 sökningar efter nod-id per prov. Valmätningen delar tiden för hela rutter, inklusive start av varje rutt, med antalet val. Det blev 100 899 val per prov vid 1 000 noder och 109 989 vid 10 000. Båda maskinerna gav samma kontrollsummor för uppslag och rutter. Appmätningen ovan omfattar den externa filinläsningen och redovisar Dunder-byggtiden separat.

| Värd | Noder | Grafbygge | Uppslag | Val |
| --- | ---: | ---: | ---: | ---: |
| Apple M5 | 1 000 | 0,900 ms | 30 ns | 16 ns |
| Apple M5 | 10 000 | 7,971 ms | 41 ns | 27 ns |
| Mikparchy | 1 000 | 4,349 ms | 70 ns | 90 ns |
| Mikparchy | 10 000 | 38,046 ms | 308 ns | 121 ns |

## Författarens kontroll av 10 000 scener

Vi byggde `examples/nattpost/tools/story.ddr` från Storm `2406b27` med Dunder `4c219c2`. Varje prov startade det färdiga verktyget på nytt med `audit KATALOG route.0 --max-states 10000`. Tiden omfattar processstart, filinläsning, grafbygge och genomgång av alla nåbara speltillstånd fram till att verktyget avslutas. Efter varje prov kontrollerades antalet tillstånd och slutscenen i svaret. Tabellen visar sju körningars median efter en uppvärmning med varm filcache.

| Manus med en väg genom 10 000 scener | Apple M5 | Mikparchy |
| --- | ---: | ---: |
| Tre flaggor som sätts och prövas längre fram, 327 831 byte | 7,9 ms | 20,2 ms |
| En ny flagga vid vart och ett av 9 999 val, 456 640 byte | 14,5 ms | 37,0 ms |

Båda proven nådde `route.9999` som enda slut. I en separat körning av det flaggrika manuset var högsta residenta minne 19,6 MiB på M5 och 18,4 MiB på Mikparchy. Förgrenade manus kan ge flera tillstånd per scen. Nattposts 55 scener ger till exempel 371 nåbara tillstånd. Om nästa tillstånd överskrider gränsen avslutas kontrollen med fel och författaren får veta att analysen är ofullständig.

## Återskapa proven

Använd separata kataloger skapade från `git archive`. Arcade före är `85e03b5f65f87a95d5243d89e2dd0180e2cad00a`. Arcade efter och Nattpost är `be71bc853aacc78ab19c67f5f25fca186991c28b`.

1. **Arcade.** Bygg `examples/arcade` och kopiera `levels/parcel-receiving.txt` till en extern fil. Kör `arcade --game sokoban --level <fil> --capture <bild.ppm> --width 800 --height 480`. Byt raden `# @    #` mot `#    @ #` och upprepa med samma binär. Budet flyttar från kolumn 3 till 6 på rad 5. Läs bildens pixlar vid (191, 351) och (357, 351). Budets mörkgröna pixel, RGB `49,88,79`, ska byta plats. Med två `@` på raden gav appen `parcel.txt:5:6: duplicate courier` utan bild. Med Vulkan-drivrutinen avsiktligt otillgänglig på Linux stannade Arcade på grafikinitieringen före kartkontrollen.
2. **Nattpost, text.** Bygg `examples/nattpost` och kopiera `content/`. Kör `nattpost --content <katalog> --headless` och `nattpost --content <katalog> --capture <bild.ppm> --width 800 --height 480`. Byt titeln `Sista säcken` till `Säckens band` i `01-kajen.story`. Kontrollera att textutskriftens första rad är `kaj.start  Säckens band` och att rubriken förändras i bilden. En trasig länk till `kaj.saknas` gav `01-kajen.story:8:3: undefined node id 'kaj.saknas'` utan bild, även när Vulkan-drivrutinen var otillgänglig. Efter rättning gav samma binär det nya utdraget och nya bilder som var byteidentiska mellan repetitionerna.
3. **Nattpost, spelregel.** Ändra `START` i `src/content.ddr` från `kaj.start` till `kaj.luckan` och bygg om. Spela `--route 1` med samma två varianter som ovan. Före ändringen landar valet i `kaj.luckan` med rubriken *Det som inte får plats på raden*. Med den nya startregeln landar samma val i `kaj.journalen` med rubriken *Klockan 21.40*. Kontrollera både scen-id och bild.

Återställ filen utanför varje tidsintervall före nästa repetition. Återställningen i både Sokoban och Nattpost reproducerade den ursprungliga bilden byte för byte. Efter att startregeln återställts var också Nattposts ombyggda binär byteidentisk med ursprungsbygget på respektive plattform. Proven ändrade endast kopiorna i mätkatalogerna.

Benchverktygets kod behövde ägda argumentlistor från lånade strängar. Dunder pekade på hela listan två gånger vid E4003. Reproduktion och åtgärd finns i [Dunder-fynd 146](dogfood.md).

## Dunder före och efter rättningarna

Vi byggde samma Nattpost-källor från `be71bc8` med två kompilatorer byggda
från Dunders frö. Varje jämförelse omfattar sju byggpar efter ett
uppvärmningspar, med växlande byggordning, `--locked --offline`, borttagen
binär och automatiskt jobbantal (10 logiska värdprocessorer på M5, 8 på
Mikparchy). Efter varje bygge spelades rutten `2,1` till Märta Venn.
Provspelningen låg utanför byggtiden. Tabellen visar medianen för varje
kompilator i sitt eget mätpar.

| Dunder | Apple M5, före → efter | Mikparchy, före → efter |
| --- | ---: | ---: |
| `24d93e2` → `75d862a` | 204,6 → 202,2 ms | 768,3 → 764,6 ms |
| `24d93e2` → `4c219c2` | 179,5 → 179,4 ms | 772,3 → 773,4 ms |
