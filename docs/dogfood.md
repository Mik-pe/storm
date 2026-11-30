# Vad Storm hittade i Dunder

Granskat 2026-11-23. Utgångspunkten var Storm `fdd9cc6` och Dunder
`62e1530`. Punkterna 1–22 kommer från den ursprungliga rapporten, 23–25 från Storm `14bd30c`,
26–36 från `9452ba3` och 37–39 från djupbufferten.
Dunders ändringar och regressionstester finns i [9b6dcd2](https://github.com/Mik-pe/dunder/commit/9b6dcd2e441c0fb88cb211347e2955d6716546df).

Omprovat 2026-11-24 med Dunder 0.12.0 och Storm `77d9b0c`. Roten och alla 15 paket gav 143 godkända test på både Macen och Mikparchy. Metals pixelprov passerade på Macen. Byggtidsprovet på Mikparchy gav 16,689 s mot gränsen 20 s.

## Språk och standardbibliotek

| Punkt | Vad som gick att verifiera |
| --- | --- |
| 1 och 17. Fält i `@c_layout` | Fasta arrayer av C-poster stöds som fält. Elementen ligger med C:s storlek och justering. Ett ägt `string`-fält ger E5003 vid fälttypen. [FFI-kontrakt](https://github.com/Mik-pe/dunder/blob/v0.11.3/docs/ffi.md) · [Storms ABI-prov](../packages/storm-vulkan/tests/suite.ddr) |
| 2. Trigonometri | Tidigare behövde Storm bredda en `f32` för `math.sin`, `cos` och `tan`. Med `import std.math as _` får en modul tillgång till `vinkel.sin()`, `.cos()` och `.tan()` för både `f32` och `f64`. Resultatet har samma typ som vinkeln. Kameran, perspektivprojektionen och scengrafen använder metoderna. |
| 3. Flyttalsliteraler | `mut sum := 0.0` ger `f64`. `mut sum: f32 = 0.0` ger en smal ackumulator. I `x * 0.5` där `x: f32` får redan literalen och resultatet typen `f32`. Detta fungerar i ursprungsversionen och beskrivs i [flyttalsmanualen](https://github.com/Mik-pe/dunder/blob/9b6dcd2/docs/floating.md). |
| 4. Ignorerade resultat | Ett anrop med returtypen `()` kan stå som en egen sats. Tidigare avvisades `_ := ping()` för ett sådant anrop. Nu godtas båda formerna. Regressionstestet kontrollerar att varje anrop utförs exakt en gång. |
| 5. Metodmottagare | `&mut self` lånar mottagaren för ändring. `self` och `move self` konsumerar den. En metod kan låna mottagaren och samtidigt ta ägarskap över ett annat argument, som `Pool.insert` gör. Dessa former finns redan i [syntaxmanualen](https://github.com/Mik-pe/dunder/blob/9b6dcd2/docs/syntax.md). |
| 6. Ta ut ett arrayelement | `remove(i)` flyttar ut elementet och förskjuter efterföljande element. Storm kombinerade det med indexuppdateringen för ett byte med sista elementet. Efter en borttagning mitt i en pool med fyra komponenter kunde fel komponent tillhöra en entitet. Poolen tar nu ut både ägare och värde med Dunders nya `array.swap_remove` och uppdaterar indexet för den ägare som flyttades. |
| 7. Byte-API i Hundmat | Hundmats publicerade Vulkan-exempel använde fortfarande `bytes.append_text`. Migreringen till `bytes.append_utf8` fanns redan på lokal `main` och ingår nu i [Hundmat](https://github.com/Mik-pe/dunder-hundmat/commit/b08de81602a5a70bd5cebd19f88b6a7763946cb8). `sys.append_text` skriver till en fil och är ett separat API. |
| 8. Bitoperationer | Heltal har bitmetoder. Storms shaderverktyg kan läsa ett helt little-endian-ord med det befintliga `u32(bytes.u32_le(&data, offset))`. Det ersätter den manuella uppackningen i avkodaren. |
| 9. Råbitar för glTF | `bytes.u32_le` ger ett `i64`-värde mellan 0 och 4 294 967 295. Den tidigare föreslagna konverteringen till `i32` avslutade programmet med status 101 för byteföljden `00 00 80 bf` (−1,0). Storm använder nu `wire.Reader.read_f32`. Dunder har även `bytes.i32_le` för direkt åtkomst på en offset tillsammans med `f32.from_bits`. |
| 10–12. Resultat, sökning och strängindex | På `Result<T, E>` ger `.is_ok()` en `bool` och `.ok()` en `Option<T>`. `text.find` och `bytes.find_byte` ger `Option<i32>`. `s[i]` ger en UTF-8-byte av typen `u8`. En otypad heltalsliteral kan få typen `u8` vid jämförelsen. [Standardbiblioteket](https://github.com/Mik-pe/dunder/blob/9b6dcd2/docs/standard.md) beskriver hur äldre anrop kan migreras. |
| 13. Beroendens kapabiliteter | Ett beroende som begär exempelvis `filesystem` behöver motsvarande grant längs importkedjan. En saknad grant gav E5002 vid Hundmats import av Skrift. Ett manifestexempel finns nu i [beroendemanualen](https://github.com/Mik-pe/dunder/blob/9b6dcd2/docs/dependencies.md). |
| 14. Skrift | API-migreringen fanns i [Skrift 46f0191](https://github.com/Mik-pe/dunder-skrift/commit/46f0191). Paketets 16 tester gick igenom på Mikparchy. Dunders ordinarie lokala verifiering kör nu även Skrifts paketsvit och Hundmats verifierare när reporna finns som syskon. Det fångade också den saknade granten i Hundmats textdemo. |
| 15. Komponenttyper | Storm lagrar varje komponenttyp i en egen `Pool<T>`. System tar de typade pooler de behöver som parametrar. Scengrafen använder en pool vardera för lokala transformer, världstransformer och föräldralänkar. |
| 18. Lån från en pool | Ett oanvänt metodlån kan redan upphöra efter sista läsningen i samma loopdjup. Ett bekräftat undantag var ett lån vars sista läsning låg **före** en inre loop. Det blockerade ett senare rekursivt `&mut self`-anrop i loopen. Kompilatorn godtar nu fallet och skyddar fortfarande referenser som kan läsas nästa varv eller efter loopen. Scengrafens fyra pakettester passerar även utan klonen av den lokala transformen och den tillfälliga barnlistan. |

## Grafikobservationer på Mikparchy

**16 och 20. Presentation vid låst session.** De två anteckningarna beskriver samma observation. Den tidigare körningen rapporterade fem presenterade bildrutor. Den fastställer ingen allmän gräns för Wayland. Kör fönsterprovet i en aktiv session och använd `--example scene` för scenlogiken över SSH. [Vulkans kontrakt för att hämta nästa bild](https://docs.vulkan.org/refpages/latest/refpages/source/vkAcquireNextImageKHR.html)

**19. Djupformat.** Ett fristående C-prov på samma Intel Iris Plus (ICL GT2) skapade en optimalt tilad djupbild på 512 × 512 med `vkCreateImage`. Både `D16_UNORM` och `D32_SFLOAT` gav `VK_SUCCESS` med Khronos valideringslager begärt i loadern. Storms tidigare returvärde −2 beskriver det anrop som gjordes då. Orsaken till skillnaden är öppen. Loaderinställningar kan aktivera installerade lager. [Lunarguidens lagerkonfiguration](https://vulkan.lunarg.com/doc/view/latest/linux/layer_configuration.html)

**21. Bildåterläsning.** Ett tidigt försök att kopiera från Vulkan till en buffert avbröts. Den exakta orsaken till det felet är okänd. Den första fungerande läsvägen mappade en linjärt tilad bild och behövde både `offset` och `rowPitch` från `VkSubresourceLayout`. I dag ritar Storm till en optimalt tilad färgbild. `vkCmdCopyImageToBuffer` skriver fyra byte per pixel i en sammanhängande värdsynlig buffert. En minnesbarriär och en fence gör GPU:ns skrivningar klara för läsning på CPU:n. Samma väg har verifierats på Intel Iris Plus genom att rendera och läsa två bildrutor på 719 × 451 pixlar utan skrivbordssession. [VkBufferImageCopy](https://docs.vulkan.org/refpages/latest/refpages/source/VkBufferImageCopy.html)

**22. Structretur med pekarfält.** Ett separat program returnerade två structar med två pekare vardera och olika storlekar. Båda behöll sina ursprungliga fält efter det andra anropet på ARM64/macOS och x86-64/Linux. Storm använder utparametrar vid bildallokering. Bildartefakten från det tidigare försöket har ingen fastställd koppling till Dunders returkonvention.

**23. Djupbilder via Storms bindning.** Skuggkoden märkte värdet 1 som optimal tiling. Vulkan definierar 0 som optimal och 1 som linjär. Storm bygger nu en typad `ImageCreateInfo` och använder namngivna konstanter för skuggbilden och återläsningen. Ett Dunder-program skickade Storms struct till ett C-prov som kontrollerade fälten och anropade Intel-drivrutinen. Både D16 och D32 på 512 × 512 skapades med `VK_SUCCESS`. Vilka fält de historiska misslyckade anropen skickade är okänt. Djupbilagan i renderpasset är klar (0c, fynd 37).

**24. Skrivning via beräknad adress.** Ett prov skrev det mittersta ordet i en justerad, ägd array via basadressen plus fyra byte och kontrollerade båda grannvärdena. Provet passerade på ARM64/macOS och x86-64/Linux, även med den ursprungliga Linuxkompilatorn. Orsaken till den tidigare kraschen vid skrivning i GPU-mappat minne är öppen.

**25. Push constants.** Intel-enheten rapporterar `maxPushConstantsSize = 256` byte. Den rapporterade begäran på 320 byte överskred enhetens gräns. Meshpasset använder 240 byte och ljusmatrisen ligger i en uniform buffer. Enhetsval, pipelinelayout och inspelning delar nu samma storlekskonstant, så en enhet med lägre gräns väljs bort före pipelineskapandet. [VkPushConstantRange](https://docs.vulkan.org/refpages/latest/refpages/source/VkPushConstantRange.html)

## Designbedömning

- **Behåll de explicita ägarreglerna.** `&mut self` lånar och `move self` gör konsumtion synlig. Ett lån ska upphöra efter sista möjliga läsning, även när nästa sats är en loop. Då kan scengrafen traverseras direkt och kompilatorn kan fortfarande skydda lån som lever till nästa varv. Typade `Pool<T>` ger systemen tydliga beroenden. Ett behov av komponenttyper som registreras under körning skulle motivera en separat design.
- **Ge ordnad och oordnad borttagning egna namn.** `remove` bevarar ordningen. `array.swap_remove` flyttar sista elementet till luckan och returnerar det borttagna värdet i konstant tid. Den skillnaden påverkar vilken entitet som äger komponenten efteråt. [Dunders implementation och tester](https://github.com/Mik-pe/dunder/commit/9f9b341)
- **Låt typen följa uträkningen.** Standardtypen `f64` för en fristående literal och kontextuell `f32` i en redan typad uträkning fungerar väl tillsammans. Samma metodnamn för trigonometri på båda typerna tar bort konverteringar från den faktiska kamerakoden. `import std.math as _` är dock svårt att upptäcka. En namngiven import som bara tillför metoder kan fortfarande få W1002 för oanvänt importnamn.
- **Skilj talomvandling från läsning av råbitar.** En kontrollerad konvertering ska fortsätta fånga spill. `wire.Reader.read_f32` uttrycker glTF-laddarens avsikt direkt. Vid slumpmässig åtkomst är `bytes.i32_le` användbar, men `bytes.u32_le` returnerar `i64`, medan `wire.Reader.read_u32_le` returnerar `u32`. Den skillnaden är lätt att missa och bör hanteras vid en samordnad API-migrering.
- **Behåll typerna som skiljer närvaro från innehåll.** `is_ok()` svarar på en ja/nej-fråga och `ok()` ger det eventuella värdet. `find` med `Option` gör byteposition noll entydig. `s[i]` är användbart för byteprotokoll men kräver UTF-8-avkodning för tecken. Explicita grants för transitiva beroenden gör resursåtkomst synlig hos konsumenten.

## Uppföljning: editor-UI, overlay-effekter och textatlasen

**26. Fasta arrayer av C-poster.** Den tidigare kraschen i `vkCreateGraphicsPipelines` ledde till en rekommendation om namngivna omslagsfält. Storms senare prov för två `Dep` visade 28 bytes elementstorlek, 56 bytes arraystorlek och rätt fältoffset. Både en fristående array och ett arrayfält kan skickas till C. Se fynd 54.

**27. `store_u32`/`store_f32` med framräknad pekaradress.** Skrivningar till
mappat minne med `store_*(ptr(usize(base) + offset), värde)` ger antingen
SIGSEGV (ljusbufferten) eller ingen effekt alls (textatlasen). `copy_bytes` mot
en lokal array fungerar. Använd alltid memcpy-vägen för bulkdata.

**28. `VkPipelineViewportStateCreateInfo` utan `pViewports` ritar ingenting.**
En pipeline med `viewportCount = 1` men `pViewports = NULL` skapar inga fel, men
rasteriserar noll fragment. Scenen ritades korrekt eftersom mesh-pipen hade en
viewport; overlay- och UI-pipelinerna saknade den och var helt osynliga.

**29. `storeOp = DONT_CARE` på en bilaga som läses efteråt.** Scenpasset hade
`VK_ATTACHMENT_STORE_OP_DONT_CARE` (vilket var rätt när resultatet gick direkt
till swapchain). När scenen i stället skulle samplas av ett post-pass kastades
innehållet och texturen blev svart. `STORE` krävs så fort någon läser bilden
efter passet.

**30. Linjärt tilade bilder går inte att sampla på den här drivrutinen.**
`vkCreateImage` med `VK_IMAGE_TILING_LINEAR` + `SAMPLED` lyckas, men
`vkCmdCopyImageToBuffer` kraschar (fynd 21) och `texture()` ger noll. Samma
innehåll i en optimalt tilad bild fungerar. Slutsatsen för Storm: rendera aldrig
till en linjär bild som ska samplas; använd staging-buffer +
`vkCmdCopyBufferToImage` när CPU-data ska upp till en sampelbar bild.

**31. Descriptor set binds per pipeline layout.** Att binda en descriptor en gång
räcker inte när nästa pipeline har en annan layout; `vkCmdBindDescriptorSets`
måste upprepas efter `vkCmdBindPipeline`.

**32. Attributformat 103 är `R32G32_SFLOAT`, inte 106.** 106 är
`R32G32B32_SFLOAT` (tre komponenter). Med 106 på ett vec2-attribut läste
drivrutinen 12 byte per vertex och hela UI-geometrin blev odefinierad – men
ingenting kraschade, vilket gjorde felet svårt att se.

**33. Alpha-blending i överlägget beter sig inte som specificerat.** Samma
blend-state (`SRC_ALPHA`/`ONE_MINUS_SRC_ALPHA`) ger korrekt resultat i
UI-pipen men en nästan additiv blandning i overlay-pipen: en quad med
`alpha = 1.0` lämnar scenen nästan orörd i stället för att ersätta den.
Skillnaden mellan pipelinerna är bara shader och push-konstanter. Tills orsaken
är hittad är effekterna opt-in (`--effects`) och avstängda som standard.
**Uppdatering:** orsaken hittades i fynd 40 — det var enum-värdena, inte
drivrutinen, och båda pipelinerna var felaktiga på samma sätt.

**34. En descriptor-layout som packas för hand måste matcha skrivningen.**
UI-seten deklarerade `binding[0] = u64(1).shl(32)`, vilket är binding 1 av typen
`SAMPLER`, medan `vkUpdateDescriptorSets` skrev binding 0 som
`COMBINED_IMAGE_SAMPLER`. `vkCreateDescriptorSetLayout` och
`vkUpdateDescriptorSets` rapporterade inga fel; setet hade bara ingen bindning 0,
så `texture(atlas, uv)` returnerade noll för varje fragment. Rätt packning är
`u64(binding) + (u64(typ).shl(32))`, samma mönster som skuggpasset använder.
Slutsats: packa aldrig två fält i en `u64` utan att skriva båda termerna.

**35. Två vertexattribut på samma location.** UI-pipen deklarerade både
`position` och `uv` på `location = 0` och satte
`vertexAttributeDescriptionCount = 2`. Attributet på `location = 1` (tint)
skickades därför aldrig in, och `v_color` blev odefinierad. Vertexen är åtta
floats: `location 0 = vec4(x, y, u, v)` på offset 0 och
`location 1 = vec4(r, g, b, a)` på offset 16. Drivrutinen accepterade den
dubbla locationen utan ett ord.

**36. UI-shaderns Y-axel använde OpenGL-konventionen.** `1.0 - y/h*2` ger NDC-y
uppåt; Vulkan har y nedåt, så hela editor-UI:t ritades upp och ner – kontrollraden
hamnade högst upp och glyferna stod på huvudet. Mesh-shadern hade rätt konvention
via sin projektion, men UI-shadern behövde `y/h*2 - 1`. Testa alltid en overlay
mot en känd kant innan slutsatser dras om textur eller blending.

**Textatlasen samplar nu.** De tre felen ovan var hela kedjan: glyferna packades
och laddades upp korrekt hela tiden. Editor-UI:t visar läsbar text i
`--capture`-bilden, och kontrollraden ligger längst ner där den ska.

## Uppföljning: djupbufferten

**37. `D32_SFLOAT` skapas via Storms egen bindning.** Fynd 19 och 23 lämnade
orsaken till de historiska `vkCreateImage`-felen öppen. Med den typade
`device.image_2d_info` (fynd 23) och `format = 126`, OPTIMAL tiling och usage
`DEPTH_STENCIL_ATTACHMENT` (32) skapas en 2256 × 1504 djupbild på Intel Iris Plus
utan anmärkning. Bindningen och drivrutinen är alltså rätt; det som fattades var
arbetet i Storm, inte i Dunder. Djupet delar swapchainens storlek och återskapas
tillsammans med den.

**38. Painter's algoritmen var inte ett djup-test.** Som kontroll byggdes gamla
binären med sorteringsjämförelsen vänd: golvet (närmast origo) ritades sist och
målade över alla tre kuberna — kvar på bilden var bara deras skuggor. Samma
felaktiga ordning med djupbuffert gav **noll** pixlar skillnad mot den korrekt
sorterade bilden. Renderordning spelar inte längre någon roll för opaque
geometri; sorteringen finns kvar enbart för glas, som blandas.

**39. ABI-testet som hade fel, inte strukturen.** Ett nytt test fasta
`pDepthStencilAttachment` till offset 40 i `VkSubpassDescription` och föll med
`left = 48`. Efter två `u32`-trippel med padding och tre pekare är 48 rätt; C
lägger fältet där också. Lärdomen är densamma som för fynd 1: räkna paddingen
innan ett offset-test skrivs, och låt testet fasta det C gör, inte vad man
minns.

## Uppföljning: textåtergivningen

**40. Fel `VkBlendFactor` i både UI- och overlay-pipelinen.** Fynd 33:s
"nästan additiva" överlägg var ett enum-fel, inte drivrutinen. Båda pipelinerna
satte `srcColorBlendFactor = 5`, `dstColorBlendFactor = 6` (och samma par på
alfakanalen) i tron att 5 var `SRC_ALPHA` och 6 `ONE_MINUS_SRC_ALPHA`. Enligt
Khronos är 5 `ONE_MINUS_DST_COLOR` och 6 `SRC_ALPHA`, alltså
`src * (1 - dst) + dst * src_alpha` — en inverterande blandning. Symptomet var
en smutsig brun låda runt varje glyf: atlas-quadens 1-pixelsutfyllnad har
täckning noll, men `(1 - dst)` ger ändå färg. Även toppraden, som ska vara
nästan svart (`alpha = 0.9`), lyste himmelblå. Orsaken till att det såg ut som
två olika fel är att mesh-pipelinen (`pipeline.ddr`) redan hade rätt 6/7/1/7;
endast UI och overlay var fel. Rättelserna sammanfogades i
`ui.blend_alpha_over` och fasta i ett test (`BLEND_SRC_ALPHA == 6`,
`BLEND_ONE_MINUS_SRC_ALPHA == 7`). Pixelpunkt `p{46,40}` i luckan mellan S och
T i "STORM": före `srgb(195,179,148)` (lådan), efter `srgb(72,83,98)` — exakt
toppradens bakgrund `p{10,50}`. Raden genom glyferna visar nu anti-aliasade
övergångar (101 → 140 → 170 → 187 → 193) i stället för tvåpixlars hartrapporter.

**41. Närmaste-granne-sampling på en nedskalad atlas.** Samplern använde
`VK_FILTER_NEAREST` medan glyferna rastrerades vid 30 px och ritades vid
skala 0.58–0.68, alltså 17–20 px på skärmen. Varje streck blev ojämna
trappsteg av hela texlar. Atlasen rastreras nu vid `RASTER_SIZE = 22` och
ritas vid skala 0.8–1.2 (26 px titel, 20 px status, 17.6 px brödtext), och
samplern använder `VK_FILTER_LINEAR` för både min och mag. Linjär filtrering
på en atlas med 1 px utfyllnad mellan glyferna kan i princip läcka in en
granne i kanten på en quad; i captures syns inget sådant vid dessa skalor,
men det är det första att kontrollera om texten senare ritas mycket mindre
än rastreringsstorleken.

**42. `VkSamplerMipmapMode` har inget `NONE`.** Uppföljningen av fynd 41
utgick från en felaktig uppsättning värden (0 NONE, 1 NEAREST, 2 LINEAR) som
cirkulerar i inofficiella sammanställningar. Khronos definierar bara
`NEAREST = 0` och `LINEAR = 1`. Samplerns okommenterade `mipmapMode = 1` var
alltså `LINEAR`, inte `NEAREST` — ofarlig på en atlas med en enda mipnivå,
men nu står `0` med rätt enum i kommentaren. Lärdom som för fynd 1 och 39:
hämta enum-värden från specen, inte från minnet, och skriv värdets namn
bredanför varje siffra.

## Uppföljning: enum vid FFI-gränsen

Efter fynd 40 ersattes alla råa Vk-enum-heltal i storm-vulkans structfält
(135 stycken i åtta moduler) med Dunder-enums i en ny modul `enums.ddr`
och konverterare (`enums.blend_factor(.SrcAlpha)`) som de enda platserna
där heltalen skrivs. Blendtillstånd blev ett värde: `apply_blend(&mut
attachment, &enums.alpha_over())`. Capturen före/efter är pixelidentisk
(AE = 0), inklusive `--effects`.

**43. Structliteraler som modulkonstanter.** Ett `const` av typen `Blend` ger E3007. Diagnostiken visar nu källans typnamn. Storms `alpha_over()` bygger värdet från typade enumvarianter. Dunder stöder också fasta strängtabeller från 0.12.0.

**44. Två layoutkommentarer som ljög, och en drivrutin som tolererade det.**
Djupbilagans `finalLayout` och subpassreferensen var `2` med kommentaren
`DEPTH_STENCIL_ATTACHMENT_OPTIMAL` (3), och atlasens
`vkCmdCopyBufferToImage`-övergång gick till `3` med kommentaren
`TRANSFER_DST_OPTIMAL` (7). Båda fungerade på Intel Iris Plus, som
uppenbarligen accepterar layouterna likgiltigt vid dessa övergångar.
Med enums blev `enums.image_layout(.TransferDstOptimal)` och
`.DepthStencilAttachmentOptimal` de enda stavningarna, captures är
fortfarande AE = 0, och testet `vk_enum_values_match_the_khronos_tables`
låser varje värde mot specen. Det är samma princip som fynd 1, 39 och 42:
en siffra med en kommentar är en försäran utan vittne.

**45. Radfortsättning med `||`.** Avsluta raden med operatorn för att fortsätta uttrycket. Med `||` först på nästa rad ger 0.12.0 E2006 vid den avslutade satsen och E1002 vid operatorn. [Dunders syntax](https://github.com/Mik-pe/dunder/blob/v0.11.3/docs/syntax.md)

**51. Subagenten återinförde den lögnerandiga konstanten.** IBL-arbetet
(skrevs parallellt med fynd 44:s rättelse) definierade i `ibl.ddr`
`const LAYOUT_TRANSFER_DST: u32 = 3` med kommentaren att det är
`TRANSFER_DST_OPTIMAL` — samma tal och samma lögn som atlasens barriär i
`ui.ddr`, dit den kopierats från. Den användes fyra gånger och Intel
tolerade den. Ett tal med en kommentar är inte ett värde: när rättelsen
bara ändrade *ena* platsen överlevde misstaget i kopian. Med enums i
`enums.ddr` finns det ingen kopia att göra fel i. *Rekommendation till
oss själva:* en spec-korrigering söks alltid med grep efter talet i hela
paketet, inte bara där symptomet syntes.

**52. Structar som fylls och kastas medan packade ord är sanningen.**
`shadow.ddr` fyller två `vk.SubpassDependency` (`before`, `after`) med
`enums.access(...)`, skriver sedan `_ := before` / `_ := after` och lägger
handpackade `u64`-ord (`4294967295`, `1024`, `128`, `32`) i arrayen som
drivrutinen läser. Structarna är död kod som ser levande ut; talen är det
som gäller, och inget av dem är enums. Orsaken är att `layout.ddr` inte
har en array-typ för beroendena och `addr(&mut before)` på två separat
deklarerade structar inte är en sammanhängande array. Detta är nästa
strukturella steg (designsteg 3): antingen en `[SubpassDependency; 2]`
i `@c_layout` eller en packningshjälpare som `binding_word`, så att
struct och minne inte kan skilja sig åt. *Löst 2026-11-23:* `shadow.ddr`
använder nu `vk.Dependencies { before, after }` (en delad wrapper i
`layout.ddr`), `vk.AttachmentDescription` i stället för nio handpackade
`u32`:ar, och de kastade structarna och `writes: [u64; 28]` (deklarerad,
aldrig fylld) är borta. AE = 0.

**53. Nollställ en array av C-poster.** `zeroed()` skapar en C-post. För en array av två poster fungerar `[zeroed(); 2]`. Arrayens storlek och elementens offset täcks av Vulkanprovet i fynd 54.

**54. Verifierad layout för arrayer av C-poster.** `c_record_pairs_and_arrays_are_contiguous` kontrollerar två 28-byteposter i en 56-bytearray och motsvarande omslag. Den tidigare uppgiften om 32 bytes steg berodde på en felläsning av mätutskriften. [ABI-provet](../packages/storm-vulkan/tests/suite.ddr)

**55. Skriv flyttalets bitmönster som ett Vulkan-ord.** `f32.to_bits()` ger ett tecknat `i32` och bevarar även negativ noll och NaN:s nyttolast. Exit 101 kom från den efterföljande konverteringen till `u32`. `depth.float_bits` breddar till `i64` och maskerar de lägsta 32 bitarna före konverteringen. Testet kontrollerar även negativ noll och en NaN med satt teckenbit.

## Uppföljning: IBL

Miljöbelysningen lade till tre en-gångs-pass (himlen in i en kub, GGX-prefilter
per mipnivå, cosinus-irradians), en CPU-genererad BRDF-LUT och tre nya
descriptor-bindings. Fynden är i tur och ordning.

**46. Push constants måste stämma över hela den delade vertexshadern.** De tre
konvolveringspassen återanvänder miljöpassets vertexshader, som bygger
ytans riktning ur `right`, `up` och `forward` i push constants. Första
versionen skickade bara roughness i blocket; basen blev noll, `normalize(0)`
gav samma riktning för varje pixel och **varje mipnivå blev en enda färg**.
Symptomet i bilden var att guld- och stålkuben fick identiska speglingar på
alla tre sidorna och att `textureLod(env, r, 1.0)` såg likadan ut över hela
himlen. Minsta repro: en vertexshader som läser `push.right` och ett pass som
trycker ett block med bara `push.roughness`. Åtgärd: `face_basis()` fyller
basen i varje pass och fragmentshadern läser roughness efter den. Khronos
valideringslager hade sett det som OOB-read i push constants; utan lager är
det tyst. Rekommendation: en push-blocklayout per vertexshader, aldrig per
fragmentshader, och en kommentar i varje shader som listar hela blocket.

**47. En mipview samplas på relativ nivå.** Kedjan binder källan genom en
`ImageViewCreateInfo` med `baseMipLevel = i`, `levelCount = 1`, men shadern
läste `textureLod(source, l, i)`. På en view med en nivå är LOD `i` utanför
intervallet och resultatet är odefinierat; Intel gav ett konstant
skräpvärde per mipnivå, inte ett fel.
Minsta repro: bind en view med `levelCount = 1` och sampla på LOD 1.
Åtgärd: `textureLod(source, l, 0.0)`, alltid. Rekommendation: samma regel som
för arrayer i Dunder — index relativt till det som är bundet.

**48. Vidarebefordra ett muterbart lån.** En funktion med `push: &mut [f32; 24]` skickar lånet vidare med `face_basis(&mut push, face)`. Formen visar att det andra anropet får ändra värdet.

**49. Flytlitteraler får typ från sammanhanget.** I 0.11.2 ger både
`x * 2.0` och `2.0 * x` ett `f32` när `x` och returtypen är `f32`.
En fristående `x := 2.0` skapar däremot ett `f64`.

**50. `perspective()` mappade närplanet till −1.** Testet för
`cube_projection()` (Vulkan, z i [0, 1]) avslöjade att det befintliga
`perspective()` fortfarande använde OpenGL-intervallet: `m[10] = −(far+near)/(far−near)`
ger z = −1 vid `near` och +1 vid `far`. Scenen fungerade ändå eftersom ingenting
ligger närmare än mittan av frustumet; allt där hade klippts bort. Fixen är
`m[10] = far/(near−far)` och `m[14] = far·near/(near−far)`, som ger 0 vid
`near` och 1 vid `far`. x, y och w är oförändrade, så bilden är densamma.
Rekommendation: testa projektionen mot intervallgränserna, inte bara mot
formen på matrisen.

**Grafikobservation: format på Intel Iris Plus.** Ett fristående C-prov med
handdeklarerade Vulkan-strukturar frågade `vkGetPhysicalDeviceFormatProperties`
för optimal tilning. `R8G8B8A8_UNORM` (37), `B8G8R8A8_UNORM` (44),
`R16G16B16A16_SFLOAT` (97), `R32_SFLOAT` (100) och `R32G32_SFLOAT` (103) har
alla `SAMPLED | COLOR_ATTACHMENT | BLEND | FILTER_LINEAR | TRANSFER_SRC |
TRANSFER_DST` (råord `0x0001dd83`). En kub med sex lager, sju mipnivåer och
`VK_IMAGE_CREATE_CUBE_COMPATIBLE_BIT` skapas med `VK_SUCCESS` i format 97.
IBL använder 97 för miljö- och irradianskubena (HDR-solskiva) och 103 för
BRDF-LUT:en. Provet lärde också att `VkPhysicalDeviceProperties` är 824 byte
på 64-bitars; en kortare struct gav skräpvärden och ett segfault.

## Uppföljning: render-grafen, editorn och glTF

*"Färdigställ editorn … render graph som fungerar … allt i Dunder."* Tre
timmar som gav fyra fynd, varav två var buggar som testerna inte såg.

**56. Byggtiden är Dunders, inte Storms.** Fem sekunder för 481 rader main
plus tio paket. Utan imports: 0,027 s. `shader.ddr` (12 768 rader, ett
SPIR-V-ord per rad) kostar 0,7 s; fyra ord per rad sparade **ingenting**
(4,98 s) — det är antalet element som typas, inte raderna. Ett paket med
`capability filesystem` kostar ~1 s även om det är 141 rader, för
stdlib-modulerna (`std.sys`, `std.dl`) kompileras med. Ett paket som bara
importeras utan att main når dess funktioner kostar 0,08 s — kompilatorn är
lat på **funktionsnivå**, så en paketvis mätning underskattar. Profilen:
Vulkan-lagret ~1,5 s, text ~0,7, stdlib ~0,5, resten ~2. *Uppföljning
senare samma dag:* med editorn, IBL och glTF-laddaren är `main.ddr` 747 rader
och bygget 6,6 s (`tools/build-time.ddr`, 20 s-budgeten i `AGENTS.md`); det är
fortfarande kompilatorn, inte koden, som sätter talet. *Rekommendation:*
mät ett varmt bygge med Dunders befintliga funktionscache innan ett separat paketcacheformat övervägs.

**57. `ERROR_OUT_OF_DATE_KHR` var −1000001003 — ett värde som inte finns.**
Rätt är −1000001004 (Khronos `VkResult`); 1000001003 är `SUBOPTIMAL_KHR`.
Konstanten användes på två ställen, så *resize-grenen kunde aldrig triggas*:
ett omdraget fönster föll igenom som "acquiring a swapchain image failed"
och fungerade ändå bara tack vare en separat `resized`-flagga; en suboptimal
present (bilden **visades**) rapporterades som fel. `lastResult: i32` fanns i
`Renderer`, deklarerat och aldrig skriven — någon hade börjat och gett upp.
Nu: `enums.VkResult` (Dunder-enum med Khronos värden, låst av test mot
referenssidan), `result_name`, och **81 Vulkan-anrop** binder sin kod före
testet (`code := r.api.X(...)`; `if code != 0 { return device.fail(&mut r,
code) }`) så `stage_name` kan säga *"pipeline (VK_ERROR_OUT_OF_DEVICE_MEMORY)"*.
En första draft skrev `fail(r, r.api.X(...))` i argumentet — **anropet körs
två gånger**, skapar två buffertar och läcker en. Skriptet som gjorde
omskrivningen är slängt; mönstret är nu i commit-historiken. Enum-cast av ett
okänt värde (`VkResult(code)`) **panikerar tyst, exit 108** (fynd 55:s
familj) — därför matchar `result_name` heltal.

**58. Payload-enum och C-enum är olika sorter.** `Shape.Mesh(i32)` går bra
att matcha (`i` är storable), men `i32(Shape.Cube)` på en enum med payload är
E3099 "integer conversion requires an integer". En enum är antingen
i32-backad eller bär data, aldrig båda. *Storm:* `Shape { Cube, Plane, Mesh }`
+ separat `Mesh { vertices: []f32 }`-komponent.

**59. glTF-parsern avvisade varje fil någon annan skrivit.** JSON-chunk-typen
jämfördes med 1313821723 = `b"\x1bTON"`; "JSON" är 1313821514. Testsviten
var grön: **fixturen i testet byggdes med samma felaktiga tal**, så den
bevisade bara att parsern var överens med sig själv. Sedan visade sig
`interleave` strunta i indexbufferten — Khronos Damaged Helmet (14 556
verticer, 46 000+ index) blev ett virrvarr av skärvor, Fox likaså. Nu:
Khronos `Box.glb` (1 664 byte) är fixtur och läses (24 verticer, 36 index,
alla koordinater ±0.5), `interleave` expanderar genom indexen, `--glb`
laddar en modell in i scenen (autoskalad till 2,4 enheter, stående på
marken) och den renderas med IBL och skugga. *Lärdom:* en fixtur som koden
själv producerat är inget bevis; ett test mot **en fil utifrån** är det.

**60. Härled typ från ett returnerat lån.** `join2(g.names(), g.locals())` gav E3003 i 0.11.2 även inom en modul. En lokal för varje argument eller explicita typargument fungerade. Dunder 0.11.3 härleder typerna från accessorernas delade lån. Orbräknaren skickar `graph.locals()` direkt.

**61. Dela zlib mellan WOFF och andra filformat.** Dunders paket `packages/zlib` tillhandahåller `decompress(src, max_bytes)`. Gränsen gäller även när ett komprimerat block hänvisar bakåt i utdata. Skrift använder WOFF-tabellens deklarerade längd som gräns. En PNG-läsare kan i stället härleda sin gräns ur bildmåtten.

**62. Oanvänd kod i beroendet.** Varningarna gick att reproducera i Skrift. De oanvända importerna har tagits bort och den gemensamma avkodaren använder `_` för överhoppade loopindex.

**63. Antal argument.** Anropet `f2(1.0, 2.0, 3.0)` till en funktion med två parametrar fick E3003 utan antal. Dunder 0.11.3 visar både förväntat och faktiskt antal. För metoder räknas de argument anroparen skriver.

**64. Hitta oanvända privata funktioner.** Dunders valfria
`check --unused-functions` söker efter referenser i paketets källkod och
inkluderar tester och funktionsvärden. Två privata hjälpfunktioner saknade
referenser i scen- och textpaketen och har tagits bort.

*Verifierat med Dunder 0.12.0.* `dunder --help` visar flaggan under `check`.
`W1003` gäller privata funktioner. Ett separat testprojekt importerade
`math.extras` direkt och skrev ut `42` från dess publika funktion, trots att
bibliotekets rotmodul aldrig importerade `extras`. En varning grundad på
rotmodulens referenser skulle alltså även träffa fungerande publika API:er.

Vid genomgången av Storm tog `d394ec0` bort sju publika funktioner som
saknade anropare här: `scaling`, `is_full`, `aligned`, `meshes`, `materials`,
`worlds` och `hot`. `vulkan.ui.reset` fick en anropare i `begin_frame`.

**Om vertexformatet (3a).** Stride, offset och format stod på två ställen
(`pipeline.ddr` via enums, `shadow.ddr` med `inputRate: 0`, `format: 106`
×2) och "ändra på båda eller ingen" var en regel att komma ihåg — AGENTS.md
kallar det ett bandaid över en grund som inte bär. Nu äger `layout.ddr`
-posten `VertexInput { binding, attributes }` hela beskrivningen
(`VERTEX_FLOATS = 8`, `VERTEX_BYTES = 32`, offset 0/12/24),
`enums.apply_vertex_input` skriver enum-fälten, och båda pipelinearna
deklarerar samma post; `mesh_pass` och `shadow.mesh` validerar mot
`VERTEX_FLOATS`. Tre råa heltal kvar → noll, och det finns ingen andra
plats att glömma. En mätfälla på vägen: testet `addr(&c) - addr(&b) == 16`
mätte tre *kopior* av fälten (`a := input.attributes.position` …), inte
posten — fynd 39/54 igen, råorden `[0,0,0,0][1,0,0,12][2,0,0,24]` mätta i
isolation var korrekta och testet var fel.

## Uppföljning: gränssnittet och Metal-backenden

Ett kontrakt (`storm-gfx`), en app generisk över det, och en andra backend
(`storm-metal`) som når AppKit och Metal genom Objective-C:s runtingen.
Fynden är i den ordning de träffades.

**65. Bädda in paketets egen fil.** `@embed_file("shaders/storm.metal")` hittar filen relativt Metal-paketets rot även när paketet är ett beroende. Det fungerar redan i Dunder 0.11.2. Den genererade kopian av shaderkällan har tagits bort.

**66. Formatera en kvalificerad traitimplementation.** `impl lib.Speaks for Cat` kompilerade men gav tidigare `expected '{'` i `dunder fmt`. Dunder 0.11.3 läser det kvalificerade namnet även i formateraren.

**67. Funktion med samma namn som en primitiv typ.** `fn string(value: string)` ska slå upp funktionen vid anrop och den primitiva typen i en typangivelse. Dunder 0.11.3 skiljer fallen åt. Diagnostik för generiska argument och konstanter visar källans typnamn.

**68. Ett lyckat resultat utan nyttolast.** Skriv `.Ok` för `Result<(), E>`. Från Dunder 0.11.3 visar felet för `.Ok(())` den giltiga formen.

**69. Fångstgren i heltalsmatchning.** `match n { 0 => 1, _ => 2 }` fungerar i 0.11.2. Det var `else` i mönstret som utlöste felet. Diagnostiken i 0.11.3 föreslår `_`.

**70. Byggtiden ökade med ny kompilator.** På Mikparchy byggde samma Storm-träd (`54214f3`) på 6,85 s med 0.11.0/0.11.1 och 9,1–10,3 s med 0.11.3. Det större trädet vid `77d9b0c` tog 15,1–15,7 s med 0.11.3. För att jämföra kompilatorversioner har Dunder nu en byggtidsserie med fasta källrevisioner, växelvis körordning och separata mätningar för nybygge, ändrad källa och oförändrat bygge. [Byggtider och rådata](https://github.com/Mik-pe/dunder/tree/b5a10f3/benchmarks/compiler/2026-11-24-project-builds)

**71. Hitta funktionerna som tar tid i MIR.** I 0.11.3 gick det att stänga av optimeringar och mäta hela passet. Dunders `main` visar nu upp till tio funktioner, längst tid först, med `dunder build --profile-compiler`. Varje rad anger funktion, källfil, rad och antal MIR-operationer. Samma uppgifter finns i `compiler_detail.slowest_mir_functions` med `--timings=json`. Profileringen kör seriellt. Byggbudgeten mäts fortfarande med ett vanligt bygge.

På Mikparchy, med Storm `4123d5a` och Dunder `5a1ed4e`, tog de tio
långsammaste funktionerna sammanlagt 2,14 s av MIR-fasens 9,56 s.
`run_session<Window>` (`src/app.ddr:184`, 332 ms) och `post_fragment`
(`shader.ddr:1747`, 321 ms) låg högst. Den profilerade binären var
byteidentisk med den från ett vanligt bygge.

**Vad Dunder gjorde bra, och vad som formade koden (inte brister).** Helt
utan C-shim, bindningsgenerator eller extern kompilator: `std.dl` + `ffi_fn`
för typade meddelanden, `callback(namn)` för femton Objective-C-metoder vars
kroppar är Dunder-funktioner, `static_bytes("native", N)` för det enda
tillstånd C kan nå (en post med automatisk nollställning), `target_is` för
att välja backend vid kompilering, och `@c_layout`-poster med flyttal per
värde i båda riktningar. Regelverket tvingade fram bättre kod än jag
skrev först: `&mut` vidarebefordras som `&mut r` (fynd 48), en ägande
parameter kräver `move x` på anropsplatsen, ett mutabelt argument får inte
stå bredvid ett annat lån av samma värde i ett anrop (därav `require_main(&r)`
och draws som binder med delade lån), en traitmetod som konsumerar är
`fn close(move mut self)`, en `mut`-parameter kan inte flyttas ifrån utan
`move`, `||`/`&&` ska stå på raden som avslutas (fynd 45), och en obunden
flytliteral med `:=` är f64 (fynd 49 — igen). Tre av reglerna hade en not
som sa exakt vad som skulle göras.

**Om ECS-frågorna.** Poolerna hade `entities()` och `values()` men inga
queries; fyra system loopade entiteter för hand med `contains`-kontroller
(`drawables`, orbräknaren, orbplockaren, editorns radlista). Nu: `Match
{ entity, a, b, c }` med dense-index per pool, `join2`/`join3` går från
första poolen (skicka den minsta först), `at(index)`/`at_mut(index)` läser
utan sparse-uppslag i den heta loopen, `dense_index` ger −1 för saknade
och för inaktiva handtag. En fråga är en ögonblicksbild: en komponent som
tas bort efteråt flyttar sista raden (swap-remove), så system som tar bort
samlar entiteter i loopen och tar bort efter den. `Graph` exponerar de
pooler systemen utanför paketet frågar (`names()`, `locals()`);
`drawables` är `join2(meshes, worlds)` med material som valfri tredje,
orbsystemen är `join2(names, locals)`. Sju ECS-tester, varav två för
frågorna; capture utan `--glb` AE = 0 mot editorbaslinjen, `--eye`-spelet
fortfarande orbs 7/8 / objects 13.

**Om render-grafen.** Den var dekorativ: `main.ddr` byggde den, sorterade
den och körde sedan skuggpasset före loopen och matchade namn inuti loopen.
Nu är varje pass en `PassKind`-variant i schemaläggaren, loopen kör
`compiled.steps` i grafens ordning, skuggpasset är ett pass bland de andra,
och huvudrenderpasset öppnas lat av exekutorn vid första passet som inte har
ett eget. Togglen tas bort som pass, inte som flagga inuti ett pass. Skillnaden
mot HEAD var **9×15 pixlar**: siffran "passes" i HUD:en, som nu är sann (6).

**Om editorn.** Den var en statisk HUD med hårdkodade ord ("Gold cube",
"1.00 0.76 0.30"). Scenen bodde i en `[]Item` i main. Nu: `Name`, `Shape`,
`Mesh`, `Material` och en olikformig skala är komponenter i `storm-scene`,
`drawables()` är vad renderaren konsumerar, `storm-ui` har displayfria
widgets (`button`, `slider`, `row` med `Pointer` och hot/active-id; nio
tester utan fönster), trädet listar `nodes()` med indentering efter djup,
ett klick väljer, slidrarna skriver rakt in i ECS:t via `MaterialField` /
`TransformField` (en `Option` kan inte bära `&mut` i Dunder — E3099 — så
fält-id:n är gränssnittet). Spelloopen: åtta emissiva orber i en ring, går
man in i en förstörs den och HUD:en räknar; `--eye x y z` startar kameran
var som helst, vilket är hur capture-körningen bevisar plockningen (orbs 7/8,
objects 13) utan tangentbord.

## Uppföljning: vk.xml som källa

`tools/vk.ddr` läser Khronos register och skriver `api.ddr`: 80 prototyper
och 80 symboluppslag som tidigare stavades för hand. Tre saker i registret
som en taggläsare måste veta, och som den första skissen felade på innan
mätning rättade den: `<type category="handle">` omsluter en inre `<type>`
(`VK_DEFINE_HANDLE`), så den första `</type>` stänger inte posten;
`<implicitexternsyncparams>` innehåller `<param>`-element som är prosa, inte
parametrar; och en parameter kan listas en gång per API-profil
(`api="vulkan,vulkanbase"` mot `api="vulkansc"`), där `vulkansc` är ett annat
API som bara delar prefix. Handkoden hade **ett** fel på 80 prototyper:
`vkGetPhysicalDeviceQueueFamilyProperties` deklarerades `-> i32`, registriet
säger `void`. De 79 andra var identiska med genereringen.

**72. Byteoffset i en `string` måste ligga på en teckengränns — och bryter den tyst med status 106.** En genomsökning av en 3,3 MB `vk.xml` med `source[i..i + needle.len] == needle` vid varje offset avslutas med utgång **106** utan text, vid det första `©` i en kommentar. Symptom: `dunder run` skriver inget alls; sista `print` är den före loopen. Minimal repro: en fil med `<a>©</a>` och en loop som läser `s.value[i..i + 1]` för alla `i`. Workaround här: registryn läses som `[]u8` (`sys.read_u8`) och text dekodas bara mellan två taggränser (`bytes.decode_range`), som alltid är ASCII. Det fungerar och är snabbt (3,6 s för hela registret), men två saker saknas: en diagnostik som säger *vilken* operation och *vilket* offset som bröt gränsen (fynd 60: samma tysta slut som `to_bits()` på ett negativt flyttal), och en stdlibfunktion som söker ett ASCII-mönster i en `string` från en offset — `std.text.find` har ingen `from`-parameter, så varje anrop efter en träff börjar om från 0. Rekommendation: (a) status 106 ska peka ut operation och offset som status 103 gör för arrayer; (b) `text.find_from(text, needle, from)` eller en `[]u8`-vy av en `string` utan kopia.

**73. `_ := f()` på en funktion utan returvärde kompilerar — så en felaktig `-> i32` syns inte när den rättas.** Skill-regeln är att ett anrop som returnerar `()` ska stå bart och att `_ := f()` på ett sådant är `E3002`. Mätt på 0.12.0 med en `extern fn(ptr)` (inget returvärde) i en `@c_layout`-post: `_ := f.void_ret(ptr(0))` går igenom `dunder check` grönt. Konsekvensen i Storm: `device.ddr` band `_ := r.api.GetPhysicalDeviceQueueFamilyProperties(…)` medan prototypen ljög `-> i32`, och när prototypen rättades till `void` kompilerade samma rad oförändrad — ingenting tvingade fram det korrekta bara anropet. Minimal repro: structen ovan. Workaround: raden ändrades för hand till ett bart anrop. Rekommendation: `E3002` för `_ :=` på `()`, som dokumentationen redan lovar; då blir en rättad prototyp ett compile-fel på varje anropsplats som bar på lögnen.

**74. `i32(u32)` avbryter programmet när teckenbiten är satt — så ett `u32`-ord ur minnet kan inte bli ett `f32` via `from_bits`.** Symptom: `i32(w)` där `w: u32 >= 0x80000000` skriver `integer overflow or conversion out of range` och avslutar med utgång **101**. Den enda bitvägen till ett flyttal är `f32.from_bits(i32)` (fynd 55), och den vanliga källan till ett ord är `bytes.u32_le`/ett `[]u32`, alltså `u32`. Konsekvensen: varje negativt flyttal i en binär fil (en glTF-ACCESSOR med min/-max, en normals komponent, en `-0.0`) är oläslig på det sätt dokumentationen rekommenderar. Minimal repro: `w: u32 = 0xC1200000` (bitmönstret för −10.0); `i32(w)` dör på raden. Workaround här: magnitud plus aritmetisk negation (`m := f32.from_bits(i32(w.bit_and(0x7FFFFFFF))); v := 0.0 - m`), vilket stämmer för alla ändliga värden utom `-0.0` (blir `+0.0`) och NaN (blir `-NaN`, fortfarande NaN). Probemätningen av drivrutinsgränser träffade det: `maxSamplerAnisotropy` lästes på fel ord (ett teckenbitat mönster) och tolkades först som en kompilatorbugg. Rekommendation: `i32.from_bits(u32)`/`u32.from_bits(i32)` som syskon till `f32.from_bits`, eller att `i32(u32)` definieras som omtolkning (wrapping) på samma sätt som Rusts `as`.

**75. `dunder run fil.ddr arg` ger tre olika missvisande meddelanden — inget nämner `--`.** `dunder --help` dokumenterar `dunder run [input.ddr] [-- program-args...]`, men när `--` glöms är diagnostiken annorlande beroende på argumentet och leder fel: `dunder run tools/vk.ddr --check` → `unknown option: --check` (utgång 2; låter som att *programmet* inte känner flaggan, som `git foo --bad`), `dunder run fil.ddr foo bar` → `expected a single source file` (låter som att två källfiler gavs), och `dunder run fil.ddr -x` → `unknown option: -x`. Samma för `build --help`. Orsak: `run` parserar allt efter filnamnet som kompilatorflaggor tills en `--` kommer. Konsekvensen i Storm: `tools/vk.ddr` dokumenterar `--check` i sin usage-rad, men raden som står i design.md/next-steps saknade `--`, och första körningen vid dokumentationsgenomgången tog fel väg. Minimal repro: ett program med `fn main() -> i32 { print(sys.arg_count().str()); 0 }`; `dunder run p.ddr --check` dör innan `main`. Workaround här: alltid `dunder run tools/vk.ddr -- /tmp/vk.xml --check` (nu skrivet så i next-steps och i verktygets usage-rad). Rekommendation: (a) när en okänd flagga följer källfilen, säg "program arguments require `--`: dunder run FIL -- ARGS"; (b) när ett andra icke-flaggargument följer källfilen, samma text i stället för "expected a single source file"; (c) `dunder run --help` ska visa `run`-användningen, inte "unknown option".

**76. En `ptr`-ut-parameter kan läsas som om den vore handtaget den pekar på — tre olika krascher, ingen diagnostik.** Symptom: en hjälpare `unsafe fn create_image(r: &state.Renderer, …, image_out: ptr, memory_out: ptr, view_out: ptr) -> i32` med `r.api.CreateImage(r.device, addr(&info), ptr(0), image_out)` och sedan `r.api.GetImageMemoryRequirements(r.device, image_out, …)`, `view.image = image_out`, `BindImageMemory(…, image_out, …)`. Det kompilerar grönt (`image_out` och en `VkImage` är båda `ptr`), och `CreateImage` skriver handtaget *dit pekaren pekar*, alltså till anroparens lokala variabel — medan de följande raderna läser pekarens eget värde (adressen till den lokala variabeln) som om det vore handtaget. Konsekvensen i Storm: texturuppladdningen (3b) kraschade tre gånger med tre olika bilder och ingen rad som pekade på orsaken — `SIGSEGV` i `vkGetBufferMemoryRequirements` (handtaget var `VK_NULL_HANDLE` eftersom `staging_buffer` gjort samma misstag och `staging` förblev `ptr(0)`), loader-abort i `vkBeginCommandBuffer: Invalid commandBuffer`, och en tredje abort i `vkQueueSubmit` som visade sig vara en *annan* bugg (en glömd `EndCommandBuffer`) som dolles av att de två första krascherna aldrig nådde dit. Minimal repro: `unsafe fn fill(out: ptr) -> i32 { store_ptr(out, ptr(42)); _ := load_ptr(out); 0 }` — anropad som `mut v := ptr(0); _ := fill(addr(&mut v))` gör det rätt, och `fill(v)` (samma typ, också grönt) skriver in i adressen `0`. Det är den andra formen en ut-parameter bjuder in till när samma namn sedan läses som ett handtag. Workaround här: varje hjälpare binder sina handtag till lokaler (`mut image := ptr(0)`), skickar `addr(&mut image)` till Vulkan, och skriver ut-parametrarna i slutet med `store_ptr(image_out, image)` — formen `ui.ddr` och `ibl.ddr` redan använder; det blev en regel i texture.ddr och en granskning av varje `*_out: ptr` i paketet. Rekommendation: (a) en `ptr`-parameter ska inte kunna användas både som mål för `store_ptr` och som värde utan att typen skiljer dem — t.ex. en `out T`-parameter som bara får förekomma som `addr`-mål och som `store_ptr`-mål, eller (b) en varning när en parameter som är `addr`-mål i ett anrop (`f(p)` där `f` deklarerar `out`) också läses som `ptr`-värde i samma funktion. Idag är det enda skyddet konvention.

**77. En tabellpost i en `const` går inte — och ett `{ f: v }` utan typnamn är inget uttryck, inte heller i en funktion.** Symptom: `const ENUMS: []Enum = [{ dunder: "Blend", block: "VkBlendFactor" }]` ger `E3007 unsupported constant type '__dunder_module_N'` (meddelandet namnger en intern modul, inte typen; det gäller även en struct av bara `string`, mätt i `/tmp` mot 0.12.0). Flyttad till `fn table() -> []Enum { [ { dunder: … }, … ] }` ger i stället `E1002 expected expression` med markören på `{`. Minimal repro: `struct Pair { a: string, b: string }` + `fn t() -> []Pair { [ { a: "p", b: "q" } ] }`. Det som kompilerar är `Pair { a: "p", b: "q" }` med typnamnet på varje rad (mätt: grönt). Workaround här: `tools/vk.ddr`:s tre urvalstabeller (`selected_enums`, `flag_sets`, `named_constants`) är funktioner som returnerar literalen med typnamn på varje post, byggda en gång i `main` och skickade som `&[]T` nedåt. Rekommendation: (a) en post på tabellform ska få härleda sin typ från elementtypen i en array-literal med känd returtyp (`-> []Pair`), så som `let x: Pair = { … }` får det; (b) E3007:s meddelandet ska namnge typen som avvisades, inte modulen.

**78. Varken `parse.integer` eller `parse.hex` läser ett radixprefix — `0x…` ger `ok = false` i båda.** Symptom: `<enum value="0x00000003" name="VK_CULL_MODE_FRONT_AND_BACK" />` ur Khronos-registret gick genom `parse.integer` med `ok = false` och konstanten saknades i registret, vilket yttrade sig som "FrontAndBack is not numbered" tre funktioner senare. En väg dit via `parse.hex("0x00000003")` såg rimlig ut men gav också `ok = false` (mätt: `0x7FFFFFFF` likaså; `parse.hex("00000003")` ger 3). Minimal repro: `parse.integer("0x1F".clone()).ok` och `parse.hex("0x1F".clone()).ok` — båda falska. Workaround här: `enum_value` skär av `0x`-prefixet och ger resten till `parse.hex`. Rekommendation: `parse.hex` ska acceptera (eller `parse` erbjuda en funktion som accepterar) `0x`/`0X`, som C:s `strtoul` med bas 16 och `0` med bas 0 gör; registret, JSON-scheman och hashutdata skriver alla prefixet.

**79. `text.starts_with(text, prefix)` — en parameter som heter som modulaliaset skuggar modulen.** Symptom: `fn f(text: string) -> bool { text.starts_with(text, "0x") }` ger `E2003 unknown field 'starts_with'` på `text`, för `text` är parametern, inte `import std.text as text`. Samma regel som kompetensen redan har för lokaler (`widgets := widgets.State::new()`), men den biter också på en *parameter*, och diagnostiken säger "field" — inte att namnet skuggar en modul. Workaround här: modulfunktioner nås via ett alias som ingen parameter heter (`import std.text as text` + parametrar döpta `value_text`, `source`). Rekommendation: E2003 bör nämna att namnet är skuggat av en parameter med samma namn som modulen ("`text` is a parameter; the module alias `text` is shadowed — import as another name"), som den redan gör för `&mut`-vidarebefordran.

**80. `packages/zlib` dekodar rätt men 20–26× långsammare än libpng/stb — och kostnaden sitter i slingan, inte i algoritmen.** Symptom: `zlib.decompress` är korrekt på varje PNG i `~/Work/Katla/resources/models/` (13 bilder, `got == inflated`, Adler-32-grönt), men genomströmningen är 3,9–14,8 MB/s mot libpng/stb_images 100–300 MB/s (Wuffs upp till 1 GB/s). Mätt på Mikparchy med `sys.now_ms()` runt `decompress`, Dunder 0.12.0: Fox 1024² RGB (IDAT 26 kB, 118:1) 212 ms; Tiger 1024² RGBA (1,18 MB, 4:1) 814 ms; Tiger 2048² RGBA (7,5 MB, 2:1) 4 323 ms. Hela Tiger.glb är 10,0 s att inflate. **Kostnaden per dekad byte styrs av kompressionsförhållandet**, inte av utdatastorleken: Fox 67 ns/B, Tiger 0 258 ns/B, 4× skillnad. Var tiden går (uppdelat med prov i `/tmp`, `pngprobe`): 4,2 M `out.push` utan inflate ~190 ms och 4,2 M index-skrivningar ~60 ms, så push är en fjärdedel; resten är läsning i slingan: `HuffTable.decode` läser **ett bit i taget** (`bs.read_bits(&src, 1)` i `for bits in 1..16`, `ensure` om i varje) och en back-referens pushar **en byte i taget** (`for _ in 0..copy_len { b := out[out.len - dist]; out.push(b) }`). Långa referenser betalar push, korta betalar Huffman — därav förhållandet. **Var tiden går — mätt, inte läst ur koden (2026-11-25, `/tmp/pngprobe`):** tre former för back-referenskopian på 4,2 M byte (en `push` per byte som i dag; noll-push + index-skrivning; samma med löpande index; `array.resize` + index) ligger på **145–168 ms** för långa referenser (dist 1000) och 158–215 ms för korta (dist 8): kopieringsformen är brus. Att stoppa strömmen vid första utbyte (`max_bytes = 1`) kostar 0–1 ms på Tiger 0, Tiger 1 och Fox, dvs. rubriker och tabellbygge är ingen del av tiden. Allt sitter i tokenloopen, och eftersom kopieringen där är ~190 ms av Tiger 1:s 762 ms är **resterande ~75 % `HuffTable.decode`** — upp till 15 `read_bits(…, 1)`-anrop per symbol, `ensure` i varje, `!bs.ok` i varje. Minimal repro: `zlib.decompress` på vilken PNG:s sammanfogade `IDAT` som helst (ett 60-radars chunk-prov räcker); jämför med `python3 -c 'import zlib,sys;zlib.decompress(open("idat","rb").read())'`. Workaround här: ingen i Storm — avkodaren är korrekt, och Storm bygger glTF-bilder (next-steps 3c) mot `decompress` som det är; det är för långsamt för Tiger men inte för Fox. Rekommendation, i storleksordning efter **mätt** vinst: (a) läs *n* bitar i ett anrop i `decode` — en bitläsare med `n` som parameter och `ensure` en gång per symbol, eller en tabell över de första nio bitarna (tjäderns/Marks klassiska 9-bitarsuppslag) — är den enda posten som kan flytta 75 % av tiden; (b) kopiera en back-referens i ett anrop är **noll vinst** (mätt ovan) och dessutom inte uttryckbart som `bytes.extend(&mut out, &out[a..b])` (E4003, se fynd 81); (c) `out.reserve(expected)` hjälper högst mot pushes ~45 ns/B, en fjärdedel av Tiger 1. **Olöst:** inget — var tiden går är mätt; vad som återstår är att mätningen ovan upprepas i Dunder-repot när (a) är gjort.

**81. Glömt `&mut`-vidarebefordran till en *generisk* funktion ger E3003 "cannot unify argument 1 (got '[]u8')" — utan noten som säger vad som är fel.** Symptom: `fn f(values: &mut []u8, n: i32) { array.resize(values, values.len + n, &u8(0)) }` ger
`E3003: cannot unify argument 1 for generic function 'resize' (got '[]u8')` med caret på `values`. Samma misstag till en vanlig funktion ger `E3001: type mismatch: expected &mut []u8, got []u8` **med noten** "'values' is a '&mut' parameter that auto-dereferences; pass '&mut values' to forward it" (rättat blir kompilatorn grön). Noten saknas för den generiska mottagaren, och "cannot unify … got '[]u8'" läses som att *elementtypen* är fel — tre argument, och diagnostiken säger inte vilket. Minimal repro (0.12.0): `import std.array as arr` + funktionen ovan + `mut a: []u8 = []; f(&mut a, 1)`. Workaround: regeln är redan känd (för vidare `&mut r`); det som kostade tid var att diagnostiken inte påminde om den. Rekommendation: när ett argument till en generisk funktion inte unifierar och argumentet är en `&mut`-parameter som skickas utan `&mut`, sänd samma not som E3001 gör. Generiska mottagare med `&mut []T` finns i stdlib (`array.resize`, `array.fill`); de konkreta (`bytes.extend`, `bytes.extend_range`) ger E3001 med noten.

**82. 156 rader PNG-dekodare kostar 1,1 s kompilering — och det är inte slingindexeringen.** Symptom: Storms `--glb` med texturer nådde `storm-image/src/decode.ddr` (156 rader) och `packages/zlib` (287 rader) från `main` för första gången (2026-11-25, `05a0250`): byggtiden gick 16,4 s → 18,2 s, dvs. **91 % av 20 s-budgeten**, för en kod som är en tusendel av trädet. Uppdelat med `dunder build --timings` på prov i `/tmp` (ett manifest, en `main` som når en funktion, Dunder 0.12.0, Mikparchy): `zlib.decompress` ensam = 14 funktioner, 4 263 MIR-operationer, `compiler=408 ms` (0,096 ms/op); `image.decode_png` + zlib = 21 funktioner, 8 177 operationer, `compiler=1 315 ms` — PNG-filtren är alltså 7 funktioner, 3 914 operationer, **+907 ms (0,23 ms/op, 2,4× zlib:s per op)**. Hela Storm före ändringen: 1 389 funktioner, 423 473 op, 14,7 s (0,035 ms/op). En gissning testades och **föll**: en slinga med `(y * w + x) * 4 + 1`-index kostade 261 op mot 242 för en platt slinga (3 ms) — indexaritmetik är inte det dyra. Vad som skiljer de sju PNG-funktioner (radfilter, palettuppslag, kanalexpansion) från zlib:s bitläsare är **inte mätt**; per-operationstalen säger bara att kostnaden per op varierar med 2–8× mellan moduler, så "MIR N operations" förutsäger inte byggtiden. Minimal repro: `dunder build --timings` på ett manifest med `img = { path = "packages/storm-image", capabilities = ["filesystem", "unsafe"] }` och en `main` som bara matchar `img.decode_png(&data)`; subtrahera samma tal för `zlib.decompress`. Workaround här: ingen — koden är rätt och läslig, budgeten har 1,8 s kvar. Rekommendation: `--profile-compiler` per *modul* (fynd 56 bad om det per funktion; per modul räcker för att hitta dessa 0,9 s utan provmanifest) — tills dess är "vilka op som är dyra" en öppen fråga och en kompilatoroptimering utan den mätningen är en gissning.

**83. Ett ensamt namn som `match`-mönster binder alltid — även när namnet är en `const` i scope, och diagnostiken säger "unreachable match pattern" på *nästa* arm i stället för vad som är fel.** Symptom (0.12.0): med `pub const NEAREST: i64 = 9728` ger
```
match v { NEAREST => 1, _ => 2 }
```
`E3006: unreachable match pattern` med caret på `_`; med tre armar (`NEAREST`, `LINEAR`, `_`) står careten på `LINEAR`; med `9728 => 1, NEAREST => 2, _ => 3` står den på `_` — och `NEAREST => 2` fångar då *allt utom 9728* utan ett ord. Mätt: ett gemens namn (`other => 2`) binder likadant, så regeln är Rusts (ett ensamt namn är en binding, konstanter matchas bara som sökväg), men Dunder har ingen sökväg att skriva (`NEAREST` *är* konstantens hela namn), och det finns inget sätt alls att matcha en `const` i ett mönster. Minimal repro: `/tmp`-manifest, `const NEAREST: i64 = 9728`, `fn pick(v: i64) -> i32 { match v { NEAREST => 1, _ => 2 } }`, `dunder run` → E3006 på `_`. Uppstod i Storm `storm-gltf/src/textures.ddr` (`05a0250`-serien): glTF:s filter är tal (9728, 9729, 9984–9987), och en `match` med konstantnamn som mönster var den naturliga översättningen — den såg ut som en enum-`match`. Workaround här: if-kedjor med `==` (sex tal, läsbart), med en kommentar som pekar hit. Rekommendation: när ett mönster är ett ensamt namn som också är en `const` i scope, är det nästan alltid avsett som konstant: antingen (a) gör det till en konstant-match (då behöver Dunder en regel för när ett namn är konstant och när det binder — Rust skiljer på sökväg, och `self.path::CONST` är en sökväg Dunder redan har i `Enum.Variant`-mönster), eller (b) flytta diagnostiken till det första mönstret: "'NEAREST' binds a new variable and matches every value; a name that is a constant in scope cannot be matched — compare with `==`". E3006 på armen efter är korrekt men ett symptom.

**84. Diagnostiker namnger varje användardefinierad typ som `__dunder_module_N` — struct och enum, i alla moduler, även i samma modul.** Symptom (0.12.0): en funktion som väntar en enum och får en annan ger
```
src/shadow.ddr:244:19: error[E3001]: type mismatch: expected __dunder_module_437, got __dunder_module_421
```
Minimal repro (tio rader i `main.ddr`, mätt i `/tmp`):
```
pub enum Shape { Cube, Plane }
pub enum Blend { Opaque, Alpha }
fn draw(shape: Shape) -> i32 { i32(shape) }
fn main() { x := draw(Blend.Opaque); print(x) }
```
ger `expected __dunder_module_0, got __dunder_module_1`. Samma sak med två structar (`Shape { n }`, `Blend { n }`): `__dunder_module_0` mot `__dunder_module_1`. Mot en inbyggd typ namnges den inbyggda: `draw(1)` ger `expected __dunder_module_0, got i32`. Samma nummer i E2003: `x := make()` där `make() -> Shape`, sedan `x.nope` ger `unknown member 'nope' on __dunder_module_0`. Numret är modulens ordning i trädet, inte typen, och ingenting skiljer `Shape` från `Blend` i texten. I Storm (över 100 moduler) är det oläslbart: under städningen av pipeline-skapandet stod `vertices: pipelines.mesh_vertices()` (en `vk.VertexInput`) där `Vertices` väntades, och diagnostiken skickade mig till `enums.ImageTiling`/`ImageUsage` — två enumtyper som inte ingick i felet alls. Workaround här: läsa signaturen på det anrop som careten pekar på och räkna argumenten (fynd 63), och när det inte räcker byta en mot en `i32` för att se vilka sidor som byter — inget av det är en diagnostic. Rekommendation: varje diagnostic som skriver en typ ska skriva namnet som den deklarerades (`expected vk.VertexInput, got pipeline.Vertices`; för en anonym post fälten). Typen bär namnet — `dunder check` på ett program utan fel skriver inga nummer — så det är en formatteringsfunktion som används av E3001 och E2003, inte typkontrollen, som saknar det; en funktion att rätta på ett ställe.

**85. En lokal som skickas till en `move`-parameter kräver `move` vid anropet — även när det är lokalens enda användning, och diagnostiken säger det med en text som måste läsas bokstavligt.** Symptom (0.12.0): `fn asset(move images: []Img) -> Asset`, kallat med `asset(images)` där `images` är en lokal som inte används igen, ger
```
tests/executor.ddr:331:25: error[E4001]: consuming parameter requires 'move value' or a fresh owned expression
331 |     model := asset(parts, images)
    |                         ^
```
Med markören på det *andra* argumentet lästes det som att `images` redan var flyttat — E4001 är nämligen också koden för "use of moved value", och en läsare som ser E4001 på ett argument letar efter en tidigare flytt av det värdet; två rundor gick åt till det innan en prob i `/tmp` visade att lokalens enda användning räcker för att få felet. Mätt i `/tmp` att regeln inte har med "sista användning" att göra: `takes(arr)` där `arr: [f32; 4]` är en lokal som aldrig nämns igen ger samma E4001, och `takes(move arr)` kompilerar — en **immutable** lokal får alltså flyttas med ett uttryckligt `move`. Ett färskt uttryck (litteral, funktionsanrop) behöver inget. Minimal repro:
```
fn takes(move a: [f32; 4]) -> f32 { a[0] }
pub fn main() {
    arr: [f32; 4] = [0.0, 1.0, 0.0, 3.0]
    one := takes(arr)
    print(one.str())
}
```
ger E4001 på `arr`; `takes(move arr)` går. Uppstod i Storm `tests/executor.ddr` (tre tester som bygger en `gltf.Asset` ur lokaler). Skillen hade regeln för *parametrar* utan `move` (de lånas) men inte denna sida: att en lokal utan `move` **inte** flyttas vid sista användningen heller. Workaround här: `move` på varje argument som konsumeras, eller bygg värdet i anropet (`asset([part(...)], jpeg_and_png())`). Rekommendation: antingen (a) en sista användning av en lokal flyttar den automatiskt (Rusts regel; då är `move` på argument overflödigt och E4001 blir ett verkligt fel — använd efter flytt), eller (b) behåll kravet men låt diagnostiken säga *vilket* av de två fallen det är: "pass 'move images' — a local is not moved by its last use" mot "use of moved value" (E4001 är idag samma text för båda, och den ena är ett syntaxkrav, den andra ett verkligt fel). Dessutom: E4001 på raden gjorde att `one` på nästa rad rapporterades som `E2002 unknown local 'one'` — ett följdfel utan egen orsak.

**86. En testmodul som testroten inte importerar körs aldrig — och `dunder test`, `dunder check` och `check --unused-functions` är alla gröna och tysta om den.** Symptom (0.12.0): `test_root` namnger *en* fil och `dunder test` samlar `@test` från "den valda rotfilen och i importerade projektmoduler" (`docs/syntax.md`) — inget annat, så en svit med flera testmoduler registrerar var och en med en rad `import .namn as _` i sviten (Storm `tests/suite.ddr`, `packages/storm-scene`, `packages/storm-image`). En ny fil `tests/zz_unimported.ddr` med en `@test` och utan den raden ger, mätt i en worktree av `620d2f3`:
```
$ dunder check --unused-functions            → exit 0, ingen diagnostik
$ dunder check --unused-functions tests/suite.ddr
checked tests/suite.ddr (89 modules)          → ingen diagnostik
$ dunder test
62 passed, 0 failed                           → exit 0; testet finns inte i talet
```
Det är fynd 64:s klass (en funktion utan anropare varnar aldrig) men med ett större hål: en `@test fn` som inte nås är inte död kod utan en **tappad kontroll** — sviten sjunker med ett och blir *grönare*, aldrig rödare. Hur lätt det glöms är mätt i git-historiken: **5 av 16** commits till Storms rot-svit (`6885819`, `ea708c0`, `6ffbc60`, `396c875`, `1ac2860`) ändrade *enbart* registreringsrader — `+1` till `+3` rader `import .x as _`, inga andra, i en separat commit efter att modulen landat. Mellan de två commit:arna kördes modulens tester aldrig. Minimal repro: ett manifest med `test_root = "tests/suite.ddr"`, en `tests/suite.ddr` med en `@test`, och en `tests/other.ddr` med en `@test` som sviten inte importerar (`dunder check --tests` ser den inte heller — typkontrollen omfattar samma rotfil och importer). Mätt: i worktraven ovan (`620d2f3`, utan vakt-testet) rapporterade rot-sviten `62 passed` *med* `zz_unimported.ddr` på plats — samma tal som utan den (60 egna `@test` + Skrifts 2); provens test fanns inte i räkningen. Workaround här: ett test i varje svit med flera testmoduler (`every_test_module_beside_the_suite_is_imported_by_it`) listar `tests/` med `fs.list_dir`, läser varje `.ddr` som innehåller `@test`, och kräver en rad `import .<namn>` i sviten — bevisat i en skrapkopia i båda riktningarna: orörd → grönt; en avregistrerad modul eller en ny oimporterad testfil → rött med filnamnet (`tests/suite.ddr never imports a test module: `import .orb as _` (tests/orb.ddr has tests)`); en fil *utan* `@test` (ett delat hjälpmedel) → grönt. Tre sviter bär samma 30 rader (tre oberoende testbinärer, ingen gemensam testmodul att importera). Rekommendation: (a) låt `test_root` få vara en **katalog** (`tests/`) så varje `*.ddr` i den är en testmodul — då finns det inget att glömma och `import .x as _`-tricket försvinner; eller (b) om filen ska vara enheten, låt `dunder test` **varna** (W1004: `tests/x.ddr has @test but is not reachable from the test root`) — verktyget vet redan vilka filer det samlade från och kan lista katalogen. (a) är den rätta grunden: det finns inget scenario där en fil med tester i `tests/` ska vara oimporterad. *Uppföljning 2026-11-28, ett ställe i stället för en kopia att komma ihåg:* vakten ovan stod i tre sviter (rot, scene, image) och **inte** i de två som behövde den mest — `storm-render` (två testmoduler) och `storm-studio` (sex: sviten är fem `import .x as _`-rader och inget annat) — för exakt det skäl fyndet beskriver: den var en kopia att komma ihåg, och fyndet rekommenderade redan "inget att glömma". Sedan den här dagen äger `tools/check.ddr` regeln, en gång, för varje svit den redan härleder ur trädet: varje `.ddr` bredvid en `suite.ddr` som håller `@test` måste vara en `import .<namn>`-rad i den (mötande rad slutar där eller vid blanktecken, så `.geom` godkänner inte `geometry.ddr`), rapporterad med filnamnet och utgång 1; en svitfil som inte går att läsa är 2 med sökvägen. Bevisat i en full kopia av trädet, sju fall: orörd → 0 (26 rötter); en ny oimporterad testfil i studio → 1 med `ghost.ddr`; `import .geometry` bortkommenterad i render → 1; en fil utan `@test` → 0; `import .geom` som prefix → 1; `suite.ddr` bortflyttad → 2; återställd → 0. De tre kopiorna i sviterna togs bort med sina importer, och två sviter behövde då varken sin `capability`-rad eller `stdio` (image behåller `filesystem, unsafe`): en rättighet som deklarerades för en vakt som inte längre bor där. (a) ovan är fortfarande det som gör hela frågan till en icke-fråga; grinden är vad som håller tills dess.

**87. En obalanserad klammer i användarens fil rapporteras i en stdlib-modul som laddas efter den — aldrig i filen som är trasig.** Symptom (0.12.0): Storms `packages/storm-vulkan/tests/suite.ddr` hade ett test med två `unsafe {` och en stängande `}` för lite (ett skript som klistrade in ett block tog med dess kommentar och `unsafe {` och lade ett eget `unsafe {` utanför). `dunder test` skrev:

```
<stdlib/bytes/utf8.ddr>:12:1: error[E3004]: @derive is only valid on top-level struct or enum declarations
12 | @derive(Eq)
```

och ingenting om `suite.ddr`. Minimal repro (paket med `src/lib.ddr` = `pub fn one() -> i32 { 1 }`):

```
capability stdio, unsafe

import sys
import ..src.lib as lib

@test fn unbalanced() {
    unsafe {
    // a comment
    unsafe {
        mut x: i32 = lib.one()
        assert(x == 1)
    }
}

@test fn other() {
    _ := sys.eprint("other")
    assert(true)
}
```

```
$ dunder check tests/suite.ddr
<stdlib/sys.ddr>:380:45: error[E2003]: unknown type '__dunder_module_69'
380 |     pub fn into_result(&self) -> Result<(), IoError> {
```

Tar du bort `sys.eprint`-raden (så att stdlib inte laddas efter brytpunkten) blir det i stället det rätta:

```
tests/suite.ddr:1:1: error[E1001]: unterminated body
1 | capability stdio, unsafe
```

Orsak: parsern stänger de öppnande blocken i tur och ordning på nästa `}` den möter, så felet syns först när det som kommer efter den punkt som borde varit slutet på filen tolkas som kod på fel nivå — och det som kommer näst är nästa modul i importordningen, som råkar vara stdlib. Eftersom modulnumret (`__dunder_module_69`) också förskjuts med antalet moduler före brytpunkten, säger varken fil, rad eller typ var det började. En obalanserad klammer är den vanligaste konsekvensen av ett skript som klistrar in block (fynd 85:s lärdom, att två migrationsskript aldrig får matcha samma rad, är samma klass), och här kostade den en misstänkt kompilator och en bisektion av tre tester innan den hittades. Workaround: när en diagnostik pekar i `<stdlib/…>` och samma kolla är grön på orört träd, räkna klambrarna i den egna filen först (`python3 -c "s=open(f).read(); print(s.count('{')-s.count('}'))"`). Rekommendation: när parsern når filens slut med öppna block, rapportera **det** — E1001 på sista raden, med raden för den senaste öppnande klammern i noten — innan nästa modul laddas. Idag görs det bara när inget importeras efteråt, alltså precis när det inte behövs; med det skulle E3004/E2003/E5003 i stdlib alltid vara en äkta stdlib-upptäckt och aldrig ett eko från användarens fil.

**88. En `extern fn` kan inte jämföras med `ptr(0)`, så "load() lämnade varje fält null" går inte att testa.** Symptom (0.12.0): storm-vk:s `Api` är en `@c_layout`-post av `extern fn(…) -> i32`-fält som `load()` fyller från `dl.symbol`; ett test ville bevisa att `load()` med ett bibliotek som saknar Vulkan-symboler vägrar *utan att ha skrivit något* (`assert(table.CreateInstance == ptr(0))`):

```
tests/suite.ddr:130:37: error[E5003]: type 'extern fn(ptr, ptr, ptr) -> i32' does not implement Eq
```

`ffi_fn(ptr)` går åt ett håll (ptr → extern fn) och inget åt det andra, och `Eq` saknas. Minimal repro: `@c_layout struct Api { CreateInstance: extern fn(ptr) -> i32 }`, `mut table: Api = zeroed()`, `assert(table.CreateInstance == ptr(0))`. Workaround här: asserta returvärdet (`assert(!api.load(&mut table, libc, false))`) och bevisa det starkare på det riktiga biblioteket i stället för "inget fält skrivet" — `assert(api.load(&mut table, loader, false))` mot `/usr/lib/libvulkan.so.1`, alltså att varje namn registret gav tabellen finns i loadern. Rekommendation: antingen `Eq` (jämförelse med `ptr(0)`) på `extern fn`-fält, eller en `fn_addr(extern fn) -> ptr`-builtin, spegelvändningen av `ffi_fn`. Det är frågan varje FFI-test vill ställa: är den här funktionspekaren noll?

**89. Två generiska funktioner över samma trait-bundna typ på en kedja kostar kompileringstid för den inres hela nåd — enligt `--timings` utan att en enda MIR-operation läggs till.** Symptom (0.12.0): Storms `src/app.ddr` fick en hjälpfunktion `uploaded<B: gfx.Backend>(window: &mut B, …)` som anropades från den generiska `upload_model_textures<B>`; `tools/build-time.ddr` gick från 18,2 s till 20,1 s (över budget) medan `dunder build --timings` rapporterade 1431 → 1433 funktioner och 433 611 → 434 139 operationer — tre funktioner och 1 900 op som enligt fynd 82 är värda ~0,1 s. `--profile-compiler` visade +212 ms fördelat på faserna men +2 172 ms på `compiler=`-totalen, dvs. nästan allt låg utanför varje namngiven fas. Bisektion på riktig kod (samma worktree, samma kompilator, `git stash` mellan mätningarna): exakt samma två rader `decode_png` + `upload_texture` **inline** i `upload_model_textures<B>` gav 18,3 s; samma rader i en egen `uploaded<B>` gav 20,1 s; en extra generisk funktion `<B>` som bara anropade en trivial trait-metod kostade 0 ms. Minimal repro (`/tmp`, beroende `storm-image` som `path`, `decode_png` som tung löv; två mätningar per variant, Mikparchy):

```
fn direct<B: Backend>(window: &mut B, data: &[]u8) -> i32 {
    decoded := image.decode_png(data)
    match decoded { .Ok(d) => d.pixels.len + window.name().len, .Err(_) => 0 }
}
fn leaf<B: Backend>(window: &mut B, data: &[]u8) -> i32 { …samma kropp… }
fn through<B: Backend>(window: &mut B, data: &[]u8) -> i32 { leaf(&mut window, data) }
```

| `main` når | byggtid |
|---|---|
| `direct<B>` (ett generiskt lager) | 1 900 ms |
| `through<B>` → `leaf<B>` (två) | 2 170 ms |
| `through<B>` → `leaf` **utan** `<B>` | 1 913 ms |

Så det är inte nestling i sig och inte antalet call sites (en oanropad-generisk funktion kostade 0; decode i en *icke-generisk* funktion utöver den generiska kostade 0): det är att den inre funktionen är generisk över samma `B`. Workaround här, och den design som är rätt ändå: **en generisk funktion per kedja** — `upload_or_refused` (icke-generisk) avgör vad som ska laddas (decode, uppslag i tidigare uppladdningar, vägran med text) och lämnar det enda `window.upload_texture(…)`-anropet inline i `upload_model_textures<B>`; 18,4 s. Rekommendation: när två generiska funktioner instansieras med samma typargument ska den inres nåd inte kompileras en gång till — eller, om den gör det av skäl jag inte sett, ska `--timings`/`--profile-compiler` redovisa kostnaden per funktion så att 1,8 s syns var den finns i stället för i mellanskillnaden mellan `compiler=` och summan av faserna.

**90. En `@embed_file`-shader har ingen kompileringskontroll vid `dunder check`, så en Metal-shader kan vara trasig i flera commit medan allt är grönt.** Symptom: `packages/storm-metal/shaders/storm.metal` läste `in.uv` i `mesh_fragment` sedan `6f325a8` (3b, 2026-11-24), men `struct MeshOut` aldrig haft fältet `uv` (`c876002`-matchen var `MeshVertex.uv`, attributet): shadern har inte kompilerat på Mac sedan dess, och `newLibraryWithSource` hade fallit vid start. `dunder check`, `dunder test` och `tools/shaders.ddr --check` (GLSL → SPIR-V via glslang) var alla gröna, för `.metal`-filen är en sträng (`@embed_file` i `shader.ddr`) som kompileras först vid körning. Upptäcktes av en slump vid läsning av shadern för MR-kartan. Fix: `uv` i `MeshOut`, skrivet i `mesh_vertex` (två rader). Workaround: inget på Linux — Metal-kompilatorn (`xcrun metal`) finns bara på macOS. Rekommendation: två saker. (1) I Dunder: ett `@embed_file`-alternativ som validerar innehållet mot ett verktyg vid bygget (`@embed_file("x.metal", check = ["xcrun", "metal", "-std=metal3.1"])`) eller allmän `dunder build --prebuild`-steg så `tools/shaders.ddr`:s kontrakt (`--check` exit 1/2) kan gälla Metal-shadern på Mac. (2) I Storm: `packages/storm-metal/tools/shaders.ddr` som `tools/shaders.ddr`, med en QA-punkt i `selftest.ddr` att shadern kompilerar — nästa steg 0f.

**91. En fast array implementerar inte `Eq`, så två `[i64; 5]` kan inte jämföras — och därmed inte heller en struct som bär en.** Symptom (0.12.0): ett test ville jämföra de fem texturhandtag en inspelad draw bar mot en literal, `a == b` med `a, b: [i64; 5]`:

```
tests/executor.ddr:336:10: error[E3004]: type '[i64; 5]' does not implement Eq
```

Workaround här: elementvis helper i testet (`fn same_maps(a: [i64; 5], b: [i64; 5]) -> bool`, en `&&`-kedja av fem `==`). Rekommendation: `Eq` för fasta arrayer av `Eq`-element — samma regel som gäller structar av sådana fält.

**92. En `if`-gren kan aldrig vara ett lånande uttryck — inte ens när båda grenarna lånar samma värde — och diagnosticen säger varken varför eller vilken form som gäller.** Symptom (0.12.0, Storm `src/particles.ddr`): `c := if i == 0 { &pink } else { &gold }` i en loop är `error[E4003]: if branch cannot return a borrow` med markören på den **första** grenens `&`. Mätt i en minimal repro (fyra varianter): (a) samma uttryck **utan** loop — samma fel, loopen är alltså inte orsaken; (b) en `if` av två **ägda** värden (`{ a } else { b }`) kompilerar — det är bara lån som vägras; (c) `{ &pink } else { &pink }`, **samma källa i båda grenarna** — samma fel: regeln är inte "två källor kan inte förenas" utan "en gren returnerar inget lån", och den form som vore den säkra (en källa, två grenar) vägras med; (d) den form diagnosticen för en *funktion* erbjuder (`-> &[f32; 4] from pink`, docs/syntax.md) vägrar den andra källan (`E4003: returned borrow must come from its declared shared parameter 'pink'`), och `from pink, gold` är `E1002`. Ett lån ur ett val mellan två källor är alltså inte uttryckbart som lån alls. Det är rimligt (ett lån har en livstid per källa), men `if`-diagnosticen är den enda av de tre som varken förklarar regeln eller pekar på `from`-formen, och den pekar på grenen i stället för uttrycket. Workaround här: en ägd kopia — `mut c := pink.clone(); if i != 0 { c = gold.clone() }` (fyra `[f32; 4]`, och det är den form `particles.ddr` har). Rekommendation: (1) låt `if`-grenar låna när alla grenar lånar samma källa (variant c) — det är ett lån, inte två; (2) annars säg det i diagnosticen: "an `if` expression cannot return a borrow; take `from` in a function or clone", så läsaren inte söker felet i loopen (det gjorde jag: tre minuter på en loop som var oskyldig).

**93. En Dunderfunktion har ingen adress, så ett `extern fn`-fält kan bara fyllas från ett C-bibliotek — och en loop som läser råa bytes genom en sådan post går inte att testa utan biblioteket.** Symptom (0.12.0, mätt i en probe): en `@c_layout`-post med fältet `poll: extern fn(ptr) -> i32` (formen `sdl.ddr`:s `Window` har) och en Dunder-`fn fake_poll(event: ptr) -> i32` som skriver samma bytes SDL skulle. Tre vägar, tre diagnostiker: `h.poll = ffi_fn(addr(fake_poll))` är `error[E1002]: expected '&'` med markören på `addr(`; `addr(&fake_poll)` är `error[E3099]: addr requires a stored place` på `&`; `var calls: i32 = 0` på modulnivå (för anropstillståndet) är `error[E2001]: expected fn, struct, enum, trait or impl (imports must be loaded first)` — det finns inga globala `var`. Workaround här: det som är rent bryts ur loopen till en funktion av värden — `sdl.ddr`:s `sdl_button(number) -> u32` är testad mot SDL:s rubrik, medan `poll` (som läser `button` på offset 16 vid `kind` 1025/1026) inte är det; poll-vägen är bevisad bara i ett fönster med riktiga tangenter. Samma hål som fynd 88 (en funktionpekare-post går bara att observera genom att kallas), nu från andra hållet: den som *fyller* posten kan bara vara `dl.symbol`. Rekommendation: antingen `ffi_fn(fn name)` — en Dunderfunktion med C-kompatibel signatur som funktionsvärde; det är samma ABI kompilatorn redan genererar för callbackerna i `storm-metal/appkit.ddr`, som C anropar via riktiga adresser — eller en diagnostik som säger det rakt ut ("a function has no address; fill an `extern fn` field with `ffi_fn(dl.symbol(…))`"): E1002 `expected '&'` läses som ett stavfel och kostade två försök till.

**94. `dunder check` och `dunder test` känner manifestets rötter och `--tests`/`--example` — men ett program under `tools/` är en rot som ingen form når, så \"checked … 0 fel\" ser komplett ut medan fem rötter står utanför.** Symptom (0.12.0, Storm): `packages/storm-metal/tools/selftest.ddr` kompilerade inte på `main` i **26,4 timmar under 45 committer** (`496d59b` 11-25 07:28 → rättat 11-26 09:50, fillens mtime; `git rev-list --count 496d59b..5e9c109` = 45), och varenda en av dem rapporterade \"`dunder check` 0 fel\" — sanningen, och ändå inte hela. Två fel i följd: `E3099 enum variant needs a type` när `mesh` fick fem texturargument (`e264590` ändrade signaturen och selftestet följde inte — felet är committens, inte kompilatorns), sedan `E2002 unknown local 'plain'` när ett skript (`5361964`) lade till `&plain, &unlit` i sju `mesh`-anrop men deklarerade de två värdena bara i `frame_checks` — inte i `post_frame`, som också anropar. Mätt vad som nås: `dunder check` i roten = `src/main.ddr` (108 moduler), `--tests` = `tests/suite.ddr`, `--example scene` = `examples/scene.ddr`, i ett paket = dess `root` (`src/metal.ddr`, 26 moduler) och `--tests` = `tests/suite.ddr` (19) — och `tools/selftest.ddr` är **27 egna moduler** som bara kontrolleras när den namnges (`dunder check packages/storm-metal/tools/selftest.ddr`). `dunder --help` listar `--example name` och `--tests` som manifestmedvetna former; en katalog med program har ingen. Felet är alltså inte att kompilatorn var tyst om ett fel den såg — den fick aldrig se filen — utan att den gröna raden *ser ut* som ett uttalande om projektet. Workaround här: `tools/check.ddr` — härleder rötterna ur trädet (`tools/`, `examples/`, `packages/*/tools/`, `packages/*/examples/` genom `fs.list_dir`; ingen tabell att glömma), typkontrollerar varje och sig själv, utgång 1 med namnet på den som faller, 2 när den inte kan köra; kontraktet bevisat i fyra fall (orört → 0, buggen tillbaka → 1, en ny oregistrerad tool → 1 med dess namn, argument/fel katalog → 2), 15 s för sju rötter. Rekommendation: en manifestmedveten form som når *varje* rot — `dunder check --all` (eller att `[examples]` får sällskap av en `[tools]`-tabell i `dunder.toml`, så `--example`/`--tools` blir samma sak och `--list-examples` listar dem) — och att `dunder check` utan argument, när katalogen håller `.ddr`-filer den *inte* kontrollerar, säger det: \"checked src/main.ddr; not checked: tools/x.ddr, …\". Det sista är det som hade stoppat båda felen vid första committen: inte en ny vakt att komma ihåg, utan att den befintliga talar om vad den inte såg. **Uppföljning 2026-11-27, samma hål en nivå ner:** grinden ovan härleder *program*, inte *sviter*. Mätt: `dunder check` i ett paket kontrollerar bara dess `src/` (en `@test` med `E2002` tillagd i en kopia av `packages/storm-scene/tests/suite.ddr` → `checked src/scene.ddr`, utgång 0), `--tests` når bara det ena paketet den körs i, och de sexton under `packages/` nåddes av inget annat än `dunder test`. Så när `gfx.Backend::mesh` fick en elfte parameter stod test-backenden i `tests/executor.ddr` med den gamla signaturen och "check: 0 fel" i vart och ett av paketen var sanning. Grinden har nu en andra sortens rot, avledd ur trädet på samma sätt: rotsviten och varje `packages/<namn>` med en `tests/`, kontrollerade med `--tests` inifrån sin katalog (`Command.set_cwd` — stdlib har ingen `chdir`, och språket ingen array-spread, `add_args` är uttrycket). Kontraktet bevisat i en kopia: orört → 0 (24 rötter), trasig pakettestfil → 1 namnger `packages/storm-scene --tests` (och bara rotsviten, som når den genom `path`), trasig källa → 1 (fem rötter), ett nytt paket utanför allt → 1 med dess namn, argument → 2. Priset: 24,1 s för sju program och sjutton sviter (de sju ensamma tog 15 s enligt ovan). **Uppföljning 2026-11-27, den gröna raden:** grinden namngav sin rot bara när den föll, så en grön körning skrev `checked tests/suite.ddr` **sjutton gånger** utan ett paketnamn, och domen sa inte vilken kompilator den frågade (fynd 103 b, rekommenderad och inte infriad). Nu står grindens egen etikett på stderr före kompilatorns rad (`storm: packages/storm-core --tests` → `checked tests/suite.ddr (3 modules)`), rotsviten heter `tests/suite.ddr --tests` i stället för `.` (som namnger inget), och domen bär `--version`-raden hos den kompilator `installed_compiler` valde — eller `dunder (version unknown)` när den inte svarar, aldrig en version ingen frågade efter. Kontraktet bevisat igen på den nya grinden: trasig `packages/storm-core`-svit → 1 med paketnamnet, trasig rotsvit → 1 med `tests/suite.ddr --tests`, orörd → 0, 24 rötter, 24 s.


**95. Ett skift med ett negativt eller för stort antal avslutar programmet tyst med status 103 — inget meddelande, ingen rad.** Symptom (0.12.0, mätt i en probe): `i32(1).shl(-1)`, `i32(16).shr(-1)` och `i32(1).shl(32)` avslutar alla med utgång **103** och skriver ingenting; `i32(1).shl(31)` ger `-2147483648` (wrapping till `i32`, rimligt). Det är samma tysta slut som fynd 60 (`to_bits()` på ett negativt flyttal, 101) och 72 (`i32(u32)` med teckenbiten satt, 101), men den här gången med ett mönster som är vardag i varje binär parser: skiftantalet kommer ur *data*, inte ur en literal, så kompilatorn kan inte se det (E3007 kontrollerar literals, inte värden). I Storm dök det upp i JPEG-avkodaren (`packages/storm-image/src/jpeg.ddr`): `extend(v, n)` räknade `1.shl(n - 1)` för DC-kategori `n = 0` — den vanligaste kategorin i ett riktigt foto (DC-skillnaden noll) — och hela 2048²-bilden dog efter två block utan ett ord, medan sju små fixturer var gröna därför att ingen av dem innehöll kategorin. Workaround här: `if n == 0 { return 0 }` före skiftet, vilket är rätt matematik (T.81: kategori 0 är skillnaden 0), men det är en regel man måste *komma ihåg* per skift, och det är precis formen AGENTS.md förbjuder som bandaid. Rekommendation: (a) antingen definiera skiftet för alla `n` i `0..typbredd` och **ge en diagnostik med rad för övriga** (status 103 med texten `shift amount -1 out of range for i32` och källpositionen — och detsamma för en array-indexering utanför gränsen, som i 0.13.1 också är tyst: fynd 101), eller (b) låt `shl`/`shr` på ett värde ur data vara wrapping inom typens bredd (`n.bit_and(31)`) — vilket som, men inte tyst: en avrundadbild som slutar efter två block utan en rad är den dyraste formen av ett avgränsat fel.

**96. Ett import-alias och en funktion kan inte heta samma sak i en modul — och `E2005 duplicate declaration` säger inte vilken av dem som är importen.** Symptom (0.12.0, Storm `packages/storm-image/src/image.ddr`): modulen `import .decode as decode` (sibling-modulen för PNG) och en ny `pub fn decode(data) -> Result<Image, string>` som känner igen formatet ger `error[E2005]: duplicate declaration 'decode'` med markören på `fn decode`. Samma sak igen med aliaset `png` (mot den befintliga `pub fn png` som skriver en PNG-fil). Diagnostiken är korrekt och regeln är rimlig (ett namn, en sak), men läsaren står med två kandidater och en markör på den *nya*, så det läses som att modulen redan hade en `decode`-funktion. Workaround här: aliaset heter `png_file` (`import .decode as png_file`), vilket också säger vad det är — modulen heter `decode.ddr` men dess innehåll är PNG. Rekommendation: låt diagnosticen räkna upp båda — `duplicate declaration 'decode': imported from .decode at line 3, declared as fn at line 40` — så det är ett val av namn och inte en sökning.

**97. En generisk funktions kropp typkontrolleras inte där den berör typargumentet — trait-metodernas *existens och signatur* kontrolleras först vid instansiering, så en generisk funktion som `main` inte når kan anropa trait-metoder hur fel som helst under en grön `dunder check`.** Symptom (0.12.0): README:s fönsterexempel (`window.mesh(…)` med åtta argument mot kontraktets tio, kameran som `[f32; 4]` mot `[f32; 3]`) kompilerade grönt i en probe med `fn snippet<B: gfx.Backend>(mut window: B)` — probefunktionen var aldrig anropad. Samma rad med en *konkret* backend (`window: &mut vulkan.Window`) gav direkt `E3001: type mismatch: expected &[f32; 3], got &__dunder_module_117` — `sky` i kamerans position, en typ utan namn (fynd 84) — och när kameran rättades nästa fel (`&Textures` där `&Sky` väntades): ett fel per körning, ett argument i taget. Mätt i isolering (en fil per fel, varje med en generisk `g<S: Shape>` och en `main` som inte når den; sedan samma fil med ett anrop): fel som inte berör `S` fångas oinstansierat — fel argumentantal till en *vanlig* funktion (E3003), typfel på ett värde (E3001), okänd lokal (E2002), saknat `return` (E3002), oanvänt värde (E2006) — men **fel argumentantal till en trait-metod** (`s.area()` mot `fn area(&self, scale: f32)`) och **en metod som inte finns på traiten** (`s.volume()`) är gröna tills `g` instansieras, och då E3003/E2003 på samma rad. En `pub` generisk funktion i en *importerad* modul är lika osynlig, och `--unused-functions` (fynd 64) ser den inte heller eftersom den är `pub`. Så hålet är inte detsamma som fynd 64 (döda funktioner varnar inte) utan bredare: en generisk kropp som *nås* av modulsystemet men inte *instansieras* bär fel. I Storm just nu: de fyra generiska funktionerna i `src/app.ddr` med en `B`-parameter (`stop`, `upload_model_textures`, `load_model_into`, `load_ground`) är alla skyddade — ett injicerat `window.method_that_does_not_exist()` i en scratchkopia gjorde rotens `dunder check` röd på var och en — men varje `<B: gfx.Backend>`-funktion i `examples/`, i ett pakets `pub` yta eller i dokumentationens form är oskyddad tills något anropar den, och det är precis den form nästa backend börjar i. Workaround här: gränssnittets anrop skrivs mot en *konkret* backend när de ska bevisas (en probe med `window: &mut vulkan.Window`, 32 moduler, 0 fel), och README:s exempel är nu en kopia av `src/app.ddr` `record_mesh`, inte av minnet. Rekommendation: typkontrollera varje generisk kropp mot traiten *deklarerat* — trait-metodens namn och signatur är kända utan typargumentet, så "metoden finns inte" och "fel argumentantal" kan kontrolleras vid deklarationen som för en vanlig funktion; det som verkligen kräver en instans (traitens *impl* uppfyller den, returtypens förening med andra `S`-uttryck) kan vänta. Tills dess bör `dunder check` i en modul med generiska funktioner som inget anropar säga det, av samma skäl som fynd 94: den gröna raden ska tala om vad den inte såg.


## Grafikobservationer på macOS (Metal)

Mätta på en Apple M5 med macOS 27.2 och Xcode installerat (Metal 4). Ingen
av punkterna är en Dunder-brist; de är vad en port till en andra backend
möter, och var och en kontrolleras nu av en capture eller av self-testet.

**Klippyta och speglad viewport.** Metals NDC har y uppåt, Storms och
Vulkans nedåt. En viewport med origon längst ner och negativ höjd avbildar
klipp-y = −1 på översta raden, bevisat med en gradient som lästes tillbaka
från en offscreen-textur. Självtestet låser det två gånger (en UI-fyrkant på
punkterna (0,0)–(80,80) är blå i övre vänstra hörnet; med identisk
view-projection är horisontens röd överst och zenitens grön underst) och
captures visar detsamma i scenen: text rättvänd, himmel överst. Frontface är
moturs på en skärm där y pekar nedåt — samma regel som Vulkan — och
markytan syns uppifrån och är gallrad underifrån (`--eye 6 -4 3`).

**Selektorer kontrolleras, inte stavas från minne.** Backenden skickar 107
olika selektorer. Var och en kontrolleras mot SDK:s rubriker (269 delar: en
setter `setFooBar:` kräver en property `fooBar`, skiftlägeskänsligt): det
hittade `setRGBBlendOperation:` (rätt: `setRgbBlendOperation:`), en
`depthAttachments` som är `depthAttachment` (ett objekt, inte en array), och
`waitUntilAllCommandsCompleted`, som inte finns i några rubriker. Kontrollen
är i dag ett skript utanför repot; som Dunder-program i `tools/` vore den
naturlig nästa gång någon rör vid selektorer. (En property i
`NSRunningApplication.h` flaggades felaktigt: kontrollen läste inte den
rubriken; anropet fungerar.)

**Apple arm64-ABI packar smala argument som hamnar på stacken.**
`+[NSEvent keyEventWithType:…isARepeat:keyCode:]` har tolv argument; de två
sista går på stacken. Ett ObjC-referensprogram som skickade dem som `BOOL`
och `unsigned short` fick keyCode 13; samma anrop med två `uint64_t`-ord gav
0: Apple lägger en `BOOL` på +0 och en `unsigned short` på +2, utan den
8-bytes-avrundning som standard-ABI:n har. Dunder skickar dem rätt när de
deklareras med exakta bredder (`u8`, `u16`). En C-oracle med `uint64_t`-parametrar
hade visat att *den* formen var rätt — det var fel form att fråga om.

**`objc_msgSend` måste omkastas till metodens typ.** Dess variadiska
deklaration är en lögn; på Apple arm64 går variadiska ord på stacken och
meddelandets i register. Alla 40 anropsplatser deklarerar en typad
funktionspekare och binder den med `ffi_fn`.

**Metals valideringslager** står på ("Metal API Validation Enabled") och
fångade fyra fel innan de blev tysta: `setDepthStencilState:` med nil för ett
pass utan djupbilaga; en fragmentfunktion (`env_fragment`) utan bindning för
sitt block i fragmentsteget; vertexbuffer och UI-block på samma index (0);
och `setCullMode:` på pipeline-descriptorn — cullning och frontface är
encoder-state i Metal, inte pipeline-state som i Vulkan.

**Skuggkartan är omvänd.** Vulkan-backenden håller *störst* avstånd till
solen (ytan närmast); en djupkarta håller *minst* djup. Jämförelsen och
biasen måste alltså byta tecken. Den första capturen hade hela golvet i sin
egen skugga — 55 % av bildrutan skiljde sig mot `--no-shadows` — och efteråt
4 %, alltså bara de verkliga skuggorna. Biasen är i världsenheter som på
Vulkan och översätts med projektionens djupintervall, läst ur matrisen
(kolumn 2, rad 2 är 1/(near − far)) i stället för skrivet för hand.

**Tangentfokus kommer genom händelseloopen.** Ett fönster blir nyckelfönster
bara när applikationen är aktiv, och det blir den bara om systemet låter den
aktivera sig: lanserad av LaunchServices (Finder, Docken, `open`) var fönstret
nyckelfönster 0 ms efter öppnandet och applikationen aktiv; lanserad från en
agents skal var den inte aktiv efter 5 s (främst var `UserNotificationCenter`),
och tangenterna kommer då först efter ett klick på fönstret. En mätning som
inte pumpade händelseloopen sa "inte nyckelfönster" även för LaunchServices
och hade fel; appens `poll()` varje frame räcker.

**En klass föds en gång per process.** Objective-C vägrar skapa en klass vars
namn redan finns. Självtestets andra fönster avslöjade det: ett fönster gick
att öppna en gång per process, stängt eller inte. Klassen skapas nu bara om
den inte finns.

**Shaders kompileras av systemet, utan Metal Toolchain.** `xcrun metal` svarar
"missing Metal Toolchain; use: xcodebuild -downloadComponent MetalToolchain":
kompilatorn är en separat nedladdning på flera gigabyte. `newLibraryWithSource:`
kompilerar Storms 433 rader (17 kB) på 42 ms första gången och 0–1 ms efteråt;
systemet cachar. Ett pass utan bindning för sitt block, en buffer på fel
index eller ett djuptillstånd som är nil hade varit tysta fel utan
valideringslagret.

**Retina.** `backingScaleFactor` är 2, så ett 1280 × 800-poängsfönster har en
2560 × 1600 drawable; capturen är i den upplösningen och self-testet låser
att dess storlek följer skala × poäng. Texten rastreras med displayens
täthet (design.md §5b) och är skarp i captures.

**Minne och taktfart.** Högsta minnesanvändning 98,6 MB vid 30 visade
bildrutor, 100,0 MB vid 600 och 100,3 MB vid 2 400: platt, alltså ingen
läckage per frame (den första stigningen är uppvärmning: drawables, Metals
pipeline-cache). 2 400 bildrutor på 20,5 s med displayens synk, cirka 117 Hz,
och 4,7 s CPU-tid: omkring 2 ms per frame på en kärna.

## Verifiering

Mätning på Mikparchy, 2026-11-24 (låst session, generatorn för `layout.ddr`
+ `X::new()`-fabriker, Dunder 0.12.0 byggd 09:02): **152 egna `@test fn`
gröna** i 16 sviter, varje svit lika många som sin `@test`-räkning (räknat
som egna PASS-rader per fil; Skrifts två och paketens källmoduler hålls
utanför), `dunder check` 0 varningar i Storms paket, `check
--unused-functions` rent, `tools/build-time.ddr` **16 480–16 550 ms** av
20 000 — samma siffra på oförändrad `0fd104e` i en worktree med samma
kompilator, alltså kostar de 71 fabrikerna inget. `tools/vk.ddr --check`
grönt för både `api.ddr` och `layout.ddr`, och `--check` utgång 2 med ett
namngivet fel när en post i `STRUCTS` ligger efter den som nästlar den.
Migreringens 135 borttagna `sType`-tal verifierades vart och ett mot
registret (inkl. `PresentInfoKHR` = 1000001001 via extension-regeln) innan
det togs bort: alla stämde. Capture 1280 × 800 före/efter (`0fd104e` i en
worktree mot det nya trädet): **AE = 0**. Storlekspinnarna i
`storm-vulkan` (17) håller oförändrade mot den genererade layouten.

Mätning på Mikparchy, 2026-11-24 (låst session, `5a0a9ec`, Dunder 0.12.0,
vid genomgången av dokumentationen mot koden): **188 egna tester gröna** —
43 i roten och 145 i de 15 paketen, 16 sviter, varje svit lika många som sin
`@test`-räkning (Skrifts två följer med i `storm-text` och `storm-ui`) —
`dunder check` 0 varningar i Storms paket, `check --unused-functions` rent
i roten, `tools/build-time.ddr` **16 036 ms** av 20 000, och `tools/vk.ddr
-- /tmp/vk.xml --check` grönt mot den committade `api.ddr` (80 kommandon).
Bara dokumentation rördes, så ingen capture togs.

Storm `4123d5a` gav 185 godkända test i roten och de 15 paketen på både
Macen och Mikparchy. Tabellen jämför Dunder 0.12.0 med `5a1ed4e` på
samma träd. Varje tid är medianen för tre hela byggkommandon efter
uppvärmning, med växlande körordning och automatiskt jobbantal.
Nybygget skrev till en ny utdatafil. Ombygget använde den befintliga filen.

| Värd | Bygge | 0.12.0 | `5a1ed4e` |
| --- | --- | ---: | ---: |
| Mac, ARM64 | Nybygge | 1,162 s | 0,713 s |
| Mac, ARM64 | Oförändrat | 1,182 s | 0,183 s |
| Mikparchy, x86-64 | Nybygge | 15,601 s | 8,077 s |
| Mikparchy, x86-64 | Oförändrat | 15,666 s | 1,109 s |

Mätning på Mikparchy, 2026-11-24 (låst session, `1bd197a` + generatorn
för `api.ddr`, Dunder 0.12.0): **147 egna `@test fn` gröna** i 16 sviter
(43 rapporterade i roten och 149 i paketen; de tre sviter som når
`storm-text` räknar med Skrifts två), `dunder check` 0 varningar i Storms
paket, `check --unused-functions` rent, `tools/build-time.ddr` **16 072 ms**
av 20 000. `tools/vk.ddr --check` grönt mot den nya `api.ddr` och utgång 1
mot en avsiktligt ändrad kopia. Capture 1280 × 800 före/efter den genererade
`api.ddr` (standard och `--glb Fox.glb`): **AE = 0**.

Mätning på Mikparchy, 2026-11-24 (låst session, `a84ade9`, Dunder
0.12.0): **140 egna tester gröna** (27 rot + 113 paket, 16 sviter, varje
lika många som sin `@test`-räkning), `dunder check` 0 varningar i Storms
paket, `check --unused-functions` rent i de sju kontrollerade paketen
efter genomgången av publika funktioner (fynd 64), och
`tools/build-time.ddr` **14 900–15 100 ms** av 20 000. Capture 1280 × 800
före/efter raderingarna: **AE = 0**. `tools/bench-frame.ddr` och
`dunder run --example scene` kördes efteråt och fungerar: inget av dem var
dött. Historiken för varje svit (`git log --numstat -- tests packages`)
visar att varje teständring följer en funktion i samma commit, ingen
omskrivning utan anledning och ingen flaky svit — därför raderas ingen.

Äldre mätning, behållen för tal som inte mätts om: rotpaketet och de nio
underpaketen kördes var för sig och alla 81 tester passerade (mätning
2026-11-24: 8 rot + 73 paket, 6 850 ms byggtid): de 60 som
fanns sedan djupbufferten (där två fasta clear-value-packning och
renderpass-ABI), ett som låser samtliga Vk-enum-värden Storm använder mot
Khronos tabeller och `apply_blend` för alpha-over och skuggmax (de två äldre
pinning-testerna från textåtergivningen är inflyttade i det), och sju nya i
`storm-core` för IBL:n, samt två till i `storm-vulkan`: C-postparet OCH arrayen är
sammanhängande på C-offsets (fynd 54) och `float_bits` tar båda tecken
(fynd 55), och två i `storm-ecs` (`join2`/`join3` med dense-index per pool;
`dense_index` följer swap-remove och avvisar inaktiva handtag) — kubytornas baser mot Vulkans (sc, tc)-axlar,
projektionens z-intervall, när-/färplane-djup och fyra värden på BRDF-LUT:en
mot en Python-referens (skala 1, bias 0 vid N·V = 1 och roughness 0; skala
0.69 och bias 0.025 vid 0.5/0.5; energiförlust med roughness).
De tretton nya: två i `storm-render` (skuggpasset deklarerat före opaque
köras först och en avstängd skugga inte tar opaque-passet med sig; en senare
skrivare räknas inte), fyra i `storm-scene` (namn/form/material som
komponenter, neutralgrå åt materiallösa, hierarkins world-matriser i
`drawables`, en laddad mesh som komponent med sin vertexström), fyra i
`storm-ui` (träffyta, knappens kant, sliderns drag och klämma, radval), ett i
`storm-vulkan` (alla `VkResult`-koder mot Khronos) och ett i `storm-gltf`
(Khronos `Box.glb`: 24 verticer, 36 index, expanderad ström). Efter 3a:
en till i `storm-vulkan` (`vertex_input_declares_the_whole_stream`: storlek
48/60, 16 byte mellan attributen, råorden i C-ordning) och en till i
`storm-gltf` (`FoxFixed.glb`: 464 verticer, 1728 index, `TEXCOORD_0` utan
`NORMAL`, uv (0.5287, 0.6786) för index 0 utläst ur filen med Python).
Scenexemplet verifierade ECS och textlayout. En bildruta renderades på Intel Iris Plus via
SSH med tillgång till Wayland-sessionen; textatlasen samplar och editor-UI:t
står rättvänt i den bilden. Textåtergivningen verifierades med parvisa
captures före/efter (`/tmp/storm-text-base.ppm` och `/tmp/storm-text-cap.ppm`)
och pixelpunkter i luckan mellan S och T i "STORM" samt i toppradens bakgrund
(fynd 40): lådorna runt glyferna är borta, fps-etiketten slutar exakt 30 px
från högerkanten och de tre chipsen har 16/13–14 px utfyllnad på vardera sidan
om etiketten. En capture med `--effects` visar överlägget som en vanlig
alpha-over (vignett mörkar hörnen, mitten orörd, inga inverterade områden).
Djupbufferten verifierades med tre Captures från
samma kamera: korrekt sortering, felsortering utan djup (kuberna försvinner)
och felsortering med djup (identisk med den korrekta bilden, noll pixlar).

IBL verifierades med pixelprober på 2256 × 1504 mot en capture av den
oförändrade binären (`/tmp/storm-ibl-base.ppm`). Guld (metallic 1, roughness
0.10): ovansida 225,203,188 → 186,157,142, framsida 221,197,181 → 172,143,128,
skuggsida 207,190,184 → 140,123,119. Stål (0.28): framsida 222,218,186 →
167,161,127, sida 212,211,200 → 138,138,126. Golvet (metallic 0.05) flyttade
sig fyra nivåer (207,210,217 → 203,205,211), himlen och UI:t noll.
`magick compare -metric AE -fuzz 2%` gav cirka 2,5 % av bilden; skillnaderna
ligger på kubernas sidor, glaset och golvents ambient, inte på himlen eller
UI:t. (Två olika AE-tal stod här från samma commit, 85 417 och 99 301; ingen av
dem går att återuppmäta eftersom capture-filerna var i `/tmp`. Andelen är det
som var beviset, inte talet.) `--no-glass` och `--no-shadows` kördes
utan krasch. Prefilterkedjan kontrollerades med `textureLod` på fasta nivåer:
nivå 0 har struktur (framsida 100, ovansida 107, golv 146), nivå 4 är
konvergerad (121,139,162 överallt).
Miljöbelysningen verifierades på samma sätt med en capture före (`55a22ab`,
`/tmp/storm-ibl-base.ppm`) och efter sammanslagningen på `main`
(`/tmp/storm-captures/ibl-merged.ppm`), båda med `--frames 1` på
2256x1504: guldframkanten `srgb(223,200,184)` → `srgb(177,148,133)`,
stålsidan `srgb(221,225,204)` → `srgb(183,188,168)`, golvet −6 per kanal och
himlen `srgb(180,200,226)` oförändrad. Efter att IBL:s egna råa enum-tal
migrerats till `enums.ddr` (30 structfält, 9 lokala konstanter och
`LAYOUT_TRANSFER_DST` 3 → 7, fynd 51) är scenen pixelidentisk mot IBL:s
egen capture: enda skillnaden (AE 115 068) ligger i topprad, paneler och
underkant, alltså textåtergivningen som inte ingick i IBL:s bas.

**QA 2026-11-24 (låst session, fyra captures på 2256 × 1504).**
Standardcapturen mot baslinjen från samma timme: **AE = 0** (baseline oförändrad
efter att kamerans yaw/pitch flyttade från `main.ddr` till `args.aim`).
`--eye 6 4 -7` gav före ändringen en tom horisont (kameran flyttades men såg
rakt fram, AE 73 710 mot baslinjen = 2,2 % himla- och markförskjutning);
efter att `--eye` vänder kameran mot scenens mitt syns kubarna bakifrån,
glaset, orberna och skuggorna (AE 156 753 = 4,6 %). `--glb Fox.glb` stod
förut på (5.4, 0, 0.8) och skars av vid högerkanten: differensmasken mot
baslinjen sträckte sig från kolumn 1 932 till 2 252 av 2 256; på (0, 0, 4.2)
står räven hel i mitten av bilden, på golvet, med skugga, i storlek mellan
kuberna (`objects` 15, "model" i scengrafen). `--effects`: hörnen i himlen
(181,201,227) → (170,189,215), mitten (203,205,211) oförändrad, inga
inverterade områden. En visionmodell som skulle läsa effects-capturen fick
i stället fox-capturen förbi (samma filnamn, ny konvertering) - därför står
pixelproberna här, inte bildbeskrivningen. `--frames 5` utan capture på den
låsta sessionen: SIGSEGV i första framen mellan `acquired image 0` och
`render pass begun` (next-steps, kända begränsningar). *Rättat samma kväll,
se nästa stycke: på `a919b02` kraschar det inte.*

**QA 2026-11-24 kväll (låst session, `a919b02`, Dunder 0.12.0, tolv captures på
1280 × 800 och fönsterläge).** Fönsterläget på den låsta sessionen: `--frames 5`
**status 0, 10/10**, 4,4 s; `--frames 20` med `--studio`, `--play`, `--glb
Fox.glb`, `--effects`, `--no-post --no-aa`: alla status 0 på 4,6–5,1 s, och
`--trace` visar `acquired image` → `render pass begun` → `present` →
`presented 0` för varje frame. Samma commit-bygge av `ac268f0` i en worktree
med samma kompilator: SIGSEGV **0/10**. Bisektionen dem emellan är icke-monoton
(`bc2b300` grönt, `38942e5` kraschar, `fb4d5a7` grönt; `924dd7e`, `7c17c6d`,
`a2ccbf3`, `a823658` bygger inte med 0.12.0: `E3006 non-exhaustive match` i
`app.ddr`), så ingen enskild fix-commit kan namnges. Captures mot standard:
`--eye 6 4 -7` AE 172 373 (16,8 %), `--eye 0 0 4.2` AE 175 318,
`--glb Fox.glb` AE 419 764 (räven vit: Fox.glb har `baseColorTexture` men
ingen `baseColorFactor`, så spec-default `[1,1,1,1]` gäller tills 3c),
`--studio` AE 418 555, `--no-shadows` AE 39 599, `--no-post` AE 6 958,
`--no-aa` AE 1 564. **AE = 0**: `--play` (standard är redan spelet),
`--effects` (redan på i Blomsterskogen) och `--no-glass` i spelet (inget
transparent i play-scenen). `--no-glass` i studion fungerar: reglaget Glass
står av och `Glass / left`/`right` är borta ur scenträdet, AE 372 på
standardkameran (panelerna står vid cyclorama-väggen på z = −2,8 med alfa
0,20 och syns knappt), AE 104 med kameran rakt mot dem. Färgtoningen är
avsiktligt diskret: `--no-post` skiftar 1–5 per kanal (himlen `(252,201,209)`
mot `(251,198,208)`, marken `(191,216,198)` mot `(186,214,197)`); i studion
är `--effects` 2 421 pixlar. Felvägarna ger alla status 1 med text:
`--capture` utan fil, `--glb` utan fil, `--scene` utan fil; `--frames abc`
och `--eye 1 2` faller till default.

**QA 2026-11-25 (låst session, `c213029`, Dunder 0.12.0, tjugoen captures på
1280 × 800, sju fönsterkörningar).** Felvägen gav ett fynd och en commit:
`--capture --frames 1` **skrev en fil döpt `--frames`** i arbetskatalogen
(3 MB), `--glb --capture x.ppm` läste `--capture` som modellnamn och
`--texture --studio` läste `--studio` som textur — `args.value` tog ordet
efter en flagga som dess värde även när det var en annan flagga, och bara
`--scene` hade regeln "nästa ord börjar med `--`" inbakad vid anropet
(`c213029`: regeln i `args.value`, `--scene`:s egen kontroll en enrading som
`--capture`:s; AE = 0 mot baslinjen). Nu: `--capture --frames 1` → status 1
`--capture requires an output file`; `--glb`/`--texture`/`--font` utan värde
är "not given" (standardscenen), som `--eye 1 2` alltid varit. Övriga
felvägar oförändrade: `--capture`/`--scene` utan fil, `--glb /nope/x.glb`,
`--glb base.ppm` (`glTF file is neither GLB nor UTF-8 JSON`),
DamagedHelmet (`image 0 is image/jpeg`) — alla status 1 med texten.

Fönsterläget på den låsta sessionen: `--frames 5` **7/7 status 0**
(standard, `--studio`, `--play`, `--glb Fox.glb`, `--effects`,
`--no-post --no-aa`, `--trace`), 4,3–4,8 s, och `--trace` visar
`acquired image` → `render pass begun` → `presented 0` × 5. Captures mot
baslinjen: `--eye 6 4 -7` AE 172 373, `--eye 0 0 4.2` AE 175 318,
`--eye 12 9 14` AE 134 217, `--studio` AE 418 555, `--glb Fox.glb` AE
420 815, `--no-shadows` AE 39 599, `--no-post` AE 6 958, `--no-aa` AE
1 564, `--studio --effects` mot `--studio` AE 2 421, `--studio --no-glass` AE
372 — **samma tal som 2026-11-24 kväll** (deterministiskt: en andra
baslinjecapture är AE = 0 mot den första). `--play`, `--effects` och
`--no-glass` i spelet: AE = 0.

**QA 2026-11-26 morgon (låst session, `a9e5a68` → `707edc7`, Dunder 0.12.0,
fyrtiofyra captures på 1280 × 800, alla kontrollerade mot
`16 + 1280·800·3` byte).** Spelscenen och studion mot `a9e5a68`: foxen står
på gräset med fyra tassar i marken och skugga, himmel, moln, blommor,
fjärilar, bi, HUD läslig rättvänt; scenträdet, inspektorn och statusraden
`0/8 collected  6 passes  – fps` oskurna. Reglagen: `--effects` i spelet
**0 ändrade pixlar** (temat är redan graderat, `graded(theme_grade)`;
`--no-post` ändrar 96,9 % och är det som slår av det), `--effects` i
studion 59 % (slår på det som är av). `--texture` med en capture som golv
fungerar (golvprobe (300, 600): (93, 124, 125) → (67, 102, 92)).

Två fel hittades och rättades samma timme:

- **Laddade modeller stod i bordet.** `place_model` centrerade varje modell
  på en fast punkt (0, 0, 4.2), oavsett djup. Mätt med Storms egen glTF-läsare
  (bakade nodtransformer): Box 1,0 djup, Avokado 0,063 (y), Lantern 25,7 (y),
  Fox 155 (z) — längsta sidan blir `MODEL_SIZE`, och en kub på 2,4 fick
  bakkanten på z = 3,0, **0,2 in i pallen** som når 3,2. Fix `fa226c2`:
  `at.z` är modellens *närmaste* sida (`MODEL_EDGE_Z = 3.7` = pallems kant
  plus marginal) och modellen breder ut sig mot +z; `MODEL_SIZE` 2,4 → 2,0
  för att en kub (värsta fallet, lika djup som hög) vid den nya platsen
  annars når rad 756 av bildytans 55..755. Mätt med kamerans egen
  projektion och mot captures: Box 401..719, Avokado 401..637, Lantern
  401..608, Fox 496..719 — alla hela. **Rättat 2026-11-27: den mätningen var
  fel** — den använde pitch 0,279 rad (kamerans är −0,22) och en 700 rader
  hög vy (fönstret är 800, panelerna ritas *över* scenen). Genom kamerans
  egen projektion och capturens röda pixlar stämmer Box vid 2,0 till
  **448..804**, alltså 36 rader under statusraden. Testet
  `a_loaded_model_fits_the_studio_camera` (`tests/app_frame.ddr`) pinnar
  båda ändarna och `MODEL_SIZE` är 1,3.
- **En flagga ingen läser ignorerades tyst.** `storm --bogus --frames 1`
  startade och renderade standardbilden utan ett ord; `tests/flags.ddr`
  höll varje `--x`-literal i `src/` mot tabellen men inte orden på
  kommandoraden. Fix `707edc7`: `args.unknown` räknar ur samma tabell och
  `main` vägrar med `storm: unknown option --bogus`, usage och utgång 2.

Två påståenden som en vision-modell gav om captures var **fel** och togs
inte om: att Lanternens arm gick *genom* bordsskivan (en capture från
`(7, 3, 6)` visar stolpen på golvet och lyktan fri, hela framför pallen)
och att Fox.glb låg ner eller var klippt (från `(9, 3, 4,6)` står räven
upprätt på fyra ben, huvudet mot −z, hel). Det som är sant i standardkameran
är att räven är **liten**: 0,32 bred och 1,0 hög efter skala, på golvet
bakom pallems kant i den låga vinkeln. Captures läses för komposition;
varje påstående om geometri kontrolleras från en annan kamera.

Öppet: **radvis banding i molnkanterna** (horisontella trappsteg där två
molnytor möts, inte i den släta ytan; 5×-snitt av `(50, 100)`–`(550, 400)`),
inte utrett — misstänkt lågupplöst element eller 8-bitars gräns, mätt i
ingen shader. Glaspanelernas låga synlighet är den avsiktliga alfa 0,20
ovan (2026-11-25), inte nytt.

**QA 2026-11-26 (låst session, `5361964`, Dunder 0.12.0, tolv captures på
1280 × 800).** Emissive (3d steg 2) mot worktree-baslinjer
av `28665c4` (samma kommandon, `git status` ren, binären raderad och
ombyggd): spelscenen, `--studio`, Box, Fox och Avokado **AE = 0**; Lantern
skiljer sig i exakt **501 pixlar**, alla i en 22×67-ration vid (698–719,
471–537) — lyktans glas, ingenting annat i bilden (+316 pixlar med R > 200;
i ett 5×-snitt är glaset släckt före och varmt gult-orange efter). Två
mätverktyg som ljuger hittades på vägen och är värda sin plats här:
(a) **`magick compare -metric AE` på råa PPM är inget pixelantal.** På
Lantern-paret (501 ändrade pixlar, räknade i Python över P6-kroppen) säger
ImageMagick **264 352**, och dess diffbild är icke-svart i alla 1 024 000
pixlar: den skalar om en otaggad PPM vid inläsning, så varje pixel
"skiljer". AE = 0 är fortfarande ett giltigt identitetstest (samma
skalning på båda filerna), och de äldre AE-talen ovan är jämförbara
sinsemellan — men ett AE-skilt-noll är ingen siffra att tolka. Decimaltecknet
är locale:ets (`264,352` under sv_SE). (b) **`/tmp` är en per-användarkvot
som sviktar mitt i en fil.** `df` visade 753 MB ledigt medan mikpe ägde 3,1 GB
mot en kvot på 3,7 GB; `write_bytes` fick `EDQUOT` efter en 64 MB-probe på
noll byte. Symptomet i appen var `could not write the capture` med **status
1 medan filen låg på disk**: 1 777 664 byte (58 %) i en körning, 0 i nästa —
både binären i worktree:n och den nya, alltså miljön och inte koden. En
halvskriven capture mot en annan ger ett meningslöst AE utan något fel från
`magick`. Sex övergivna agentkataloger (`/tmp/storm-captures`, `-qa`,
`-review.*`, `-vkpost.*`, `-macos-verify.*`, `-post-main.*`, 23–25 nov,
1,07 GB) togs bort och alla tolv captures togs om till `$HOME` med
filstorleken kontrollerad mot `16 + 1280·800·3` = 3 072 016 byte varje gång;
talen ovan är från den omtagningen.

Alla elva Katla-modeller (`~/Work/Katla/resources/models`) genom `--glb`:
nio laddar med status 0 (Box, BoxInterleaved, Fox, FoxFixed, FoxBlender,
Regular_plane, Avocado, Lantern) och två vägras med text: DamagedHelmet
(JPEG, ovan) och Tiger (nedan). Läst i bilderna: Avokadon bär skal och kärna, Lanternen bär
trätextur, kedja och hänge, Tiger är **helt vit** — dess material är
`KHR_materials_pbrSpecularGlossiness` (`diffuseTexture` i en extension,
inga `pbrMetallicRoughness`-fält) och filen listar den i
`extensionsRequired`, så extensionens tabell säger "fail to load"; Storm
laddade den och ritade vit. Rättat direkt efter: nu status 1 `requires
extension KHR_materials_pbrSpecularGlossiness, which Storm does not read`
(beslutet i next-steps 3c). Fox.glb är riggad
(`JOINTS_0`/`WEIGHTS_0`, tre klipp) och ritas i bind-posen: Steg 4.
Från `(6,4,-7)` står kameran mitt i molnen (`Cloud / Pearl`), som då fyller
högra halvan av bilden med en grå yta — kameran, inte motorn.

Editorn i studion: scenträd med sju objekt (`+ Collectibles 8` kollapsad),
inspektorn med Metallic 0.98 / Roughness 0.24 / Opacity 1.00 och
Rendering-reglagen, statusraden `0/8 collected  6 passes  – fps` oskuren.
Spelet: Vallmo på gräset med fyra tassar i marken, skugga, somrar, bi,
blommor, studsmolnet med guldpilar, inga svarta facetter, inget z-fighting.

**På macOS, 2026-11-23 (gränssnittet och Metal).** Dunder 0.11.0, Apple M5,
macOS 27.2. Trädet kompilerade inte på macOS innan detta arbete
(`static_bytes("linux")`). Efteråt: `dunder check` rent på arm64-macos,
x86_64-linux och arm64-linux (0 egna varningar; de sex från dunder-skrift
står kvar, fynd 62), en statisk x86_64-linux-binär länkad från Macen, och
**86 egna tester gröna**, varje svit lika många som den har `@test`: 4 rot +
82 paket (var 75 dagen innan). Vulkan-backenden har inte körts på en bildruta
från den här maskinen — den är bara typkontrollerad för Linux — så dess
pixelbevis står kvar som de äldre mätningarna ovan.

Metal-backenden mättes så här:

- **En capture**, `dunder run -- --capture a.ppm --frames 1`, 2560 × 1600 på
  ett 1280 × 800-poängsfönster på Retina: himmel, horisont, solgolv, tre
  metallkuber med skuggor, glaspaneler, orber och hela editorn med läsbar
  text rättvänt. Captures med `--no-shadows` och `--eye 6 -4 3 --no-glass`
  jämfördes mot den: se *Grafikobservationer på macOS (Metal)* ovan.
- **Self-testet** `packages/storm-metal/tools/selftest.ddr`: 60 kontroller,
  utgång 0, 1,4 s, tre körningar i rad med Metals valideringslager tyst. Det
  läser varje påstående från en capture eller från input: se
  *Grafikobservationer på macOS (Metal)* ovan.
- **2 400 visade bildrutor** på 20,5 s (ca 117 Hz, displayens synk), ingen
  validering, och högsta minnesanvändning platt: 98,6 MB vid 30 bildrutor,
  100,0 MB vid 600, 100,3 MB vid 2 400.
- **Byggtid** `tools/build-time.ddr`: 424 ms på M5:n. Budgeten i AGENTS.md
  är definierad på Mikparchy och har inte mätts där efter detta arbete.

**Om att räkna tester.** Skrifts två tester följer med när Storms svit importerar textpaketet. Räkna Storms egna `@test` i roten och i varje pakets testsvit och jämför med vilka testnamn som faktiskt kördes.

**98. Byggbudgeten är ett träds egenskap, inte en grens: två grenar som var för sig är under
20 s landar över budget när de mergeas, och inget verktyg säger det förrän pushen stannar.
Mätt 2026-11-26 på Mikparchy, kompilator 0.12.0 (oförändrad sedan 24 nov), load 1,2:
`ea1e7c2` (origin/main, cron-linjen) 17 148 ms, 1 467 emitterade funktioner; `9067ef3`
(Mickes gren, första commit) 14 517 ms, 1 306; `5a2edf3` (samma gren, 26 commiter senare)
16 781 ms, 1 432; merge `4578263` 19 666–19 753 ms, **1 593**; `9e487b5` ( HEAD på origin)
19 761–19 791 ms `compiler=` och **21 721–21 780 ms** enligt `tools/build-time.ddr`, som
mäter hela `dunder build`-processen (kompilator + länk + uppstart), inte bara `compiler=`.
Skillnaden mot 17 s är alltså +2,3 s från Mickes 26 commiter och +2,9 s från den sammanslagna
titeln, enbart därför att 126 funktioner till nås av `main`. Minimal repro: bygg de fyra
commits i varsin worktree med samma kompilator och jämför `compiler=` och emitted (skriptet
`build_shas.py`-formen: `git worktree add`, `dunder build --timings`, läs `functions N reused,
M emitted`). Workaround: ingen — pushen stannar. Rekommendation: (1) `build-time.ddr` ska
rapportera `compiler=` vid sidan av väggklockan, så att en långsam länk inte läses som en
langsam kompilator; (2) kompilatorn: 512 017 MIR-op för 1 593 funktioner är 0.039 ms/op —
det finns inget enskilt hett loop att peka på, och `--profile-compiler` är nästa mätning
innan något förenklas. Skillnaden 21,7 − 19,8 = 1,9 s är *inte mätt* som länktid — det är
`build-time.ddr`:s väggklocka minus `compiler=` och innehåller allt utöver
kompilatorn; nästa steg är att mäta den delen för sig, inte att anta vad den är.
*Rättat samma dag efter en bisektion per commit (28 first-parent-committer `ea1e7c2..HEAD`,
var och en byggd i en worktree med samma kompilator; `compiler=`/emitted ur `--timings`):*
bilden ovan av två andelar är fel, och den sista meningen är nu mätt. (1) Merge-effekten
är **noll**: `5a2edf3` (Mickes spets) 1 432 fn = basen 1 306 + hans 126; merge `4578263`
1 593 = 1 432 + **161**, exakt cron-linjens eget antal (`ea1e7c2` 1 467 = 1 306 + 161). De
+2,9 s är cron-linjens 161 funktioner som följde med i merge:en, inte något sammanfogningen
tillför — två grenar som var för sig är under budget landar över den därför att deras
*funktionsantal* adderas (14,3 ms/fn i genomsnitt över hela serien, linjärt). (2) Den
omätta 1,9 s är `module_load_lex_resolve`: **1 700–1 705 ms** (`--timings=json`), alltså
modulladdning av 111 moduler, inte länk — `build-time.ddr` mäter processens väggklocka och
`compiler=` börjar först efter att modulerna är lästa; rekommendation (1) är nu infriad:
verktyget kör `dunder build --timings=json` och skriver `storm: compiler … ms, module load
… ms, N functions emitted` efter sin domsrad, så nästa överbudget-träd säger vilken halva
som växte. (3) Kostnaden per funktion är **inte** jämn över trädet: bildavkodarna som
kostade 1 100 ms (PNG, fynd 82) och 220 ms (JPEG) när de landade kostar nu **42 ms** respektive
**27 ms** (stubbad en i taget i en worktree, `compiler=` 19 626 → 19 584 / 19 599; båda 203 ms) —
MIR-operationerna sjönk 3 703 respektive 9 266, så ms/op skiljer sig 10× mellan löv. Det som
driver `mir_pipeline` (45 % av profilen) är analysen: `--timings=json` rapporterar
`ssa_analysis_units` 216,8 M och `value_analysis_units` 294,8 M för 512 017 MIR-op, ~1 000
analysenheter per op, och 18 + 4 `budget_refusals` — kompilatorn har en budget per funktion
och vägrar 22 gånger. `run_session<B>` i `src/app.ddr` (450 rader, 109 lokaler, 138 anropade
funktioner) når 961 av de 1 593 (stubbad: 11 728 ms, 632 fn, 199 823 op) — men det är
*spelloopen*, dvs. hela appen, ingen anomali. En generisk nästlingskedja kostar kvadratiskt
i djupet (fynd 100), men att stubba `record_mesh` (−22 fn) eller `record_list` (−24 fn)
kostar under 40 ms vardera: appens nio `<B>`-funktioner är inte boven. Kvarstår som
rekommendation till kompilatorn: analysenheterna per op, mätta per funktion — inget
verktyg namnger en funktion i `--profile-compiler` (fynd 70–71).

**99. `target_is("macos")` hoppar över den onåbara grenens typkontroll och `@extern`-symboler — men en generisk instansiering i grenen kompileras ändå, så hela andra backenden emitteras på varje plattform och inget säger det.** Symptom (0.12.0, Storm): `src/main.ddr` väljer backend med `if target_is("macos") { app.run<metal.Renderer>(…) } else { app.run<vulkan.Window>(…) }` — den form `docs/ffi.md` och `docs/targets.md` beskriver som compile-time-predikat där "onåbara grenar hoppas över före typkontroll och importregistrering". Mätt i en worktree: samma tre instantieringar omskrivna till `vulkan.Window` ger **1 377 emitterade funktioner mot 1 593** och `compiler=` 19 307 mot 19 662 ms — alltså **216 Metal-funktioner kompilerade på ett Linux-bygge**, 355 ms (1,7 ms/fn, FFI-records är små), och i binären som död kod som AGENTS.md:s "noll död kod" inte kan se (`--unused-functions` är privat-fn och tyst). Minimal repro (en fil, Linux): `trait Backend`, två implarer `Linux`/`Other`, `fn run<B: Backend>(s: &B) -> i32 { s.name().len }`, `mut n := if target_is("macos") { run(Other { }) } else { run(Linux { }) }` → `functions 0 reused, 5 emitted`; enbart `run(Linux { })` → 3; `run(Linux { }) + run(Other { })` (båda nås) → 5. Grenen kostar exakt som en nådd. Workaround här: ingen ändrad — kompositionsroten är skriven i den form språket erbjuder, och att byta ut `metal.Renderer` mot något annat på Linux vore att lappa för kompilatorn och bryta macOS; 355 ms är inte budgetens problem (fynd 98). Rekommendation: `target_is` i ett `if`/`else if`-villkor ska vara känd *före* instansiering på funktionsnivå, inte bara före typkontroll av grenens kropp — den mekanism som redan hoppar över `@extern`-registreringen ska även utesluta grenens anrop från `main`:s reach, så `app.run<metal.Renderer>` aldrig instansieras på Linux. Tills dess bör `--timings=json` räkna funktioner per gren eller `dunder check` säga "instantierade N funktioner i en `target_is`-gren som är falsk för målet".

**100. En nästlad kedja av generiska funktioner över samma typparameter kostar kvadratiskt i kedjedjupet — varje nivå kompilerar hela sitt reach igen — medan samma lokaler i en funktion kostar linjärt.** Symptom (0.12.0, mätt i en ren probe utan paket, Mikparchy, `dunder build` två gånger per punkt, minsta väggklocka): `fn top<B: Shape>` anropar `level1<B>` anropar … anropar `leaf<B>`, varje nivå med K = 10 lokaler av `[f32; 4]` som alla läses i slutet (samma arbete, ingen logik): djup 1 → 383 ms, 2 → 416, 4 → 486, 8 → 659, **16 → 1 132 ms**; samma antal lokaler i **en** generisk funktion: 384, 393, 417, 513, 589 ms. Skillnaden 0 / 23 / 69 / 146 / **543 ms** växer ≈ 2 ms × djup², den platta linjärt ≈ 1,3 ms per lokal. Fynd 89 mätte *två* nivåer (+270 ms) och gav rådet "en generisk funktion per kedja"; det här är kurvan bakom det rådet. (Antalet lokaler *ensamt* är också superlinjärt, men knappt: 1,4 ms per lokal upp till 100, 3,5–3,9 ms vid 150–200 — 200 lokaler kostar 500 ms, så lokaler förklarar inte ett stort träd.) I Storm mätt: appens nio `<B: gfx.Backend>`-funktioner är **inte** boven — `record_mesh` (anropas 7 gånger, av `record_list` som är generisk) stubbad: −22 fn, −35 ms; `record_list` stubbad: −24 fn, −46 ms — för deras reach är liten. Workaround här: inget ändrat; rådet i fynd 89 står och är nu mätt i djupled. Rekommendation: när en generisk funktion instansieras ska dess anrop på *samma* typargument inte kompilera om callee whole-reach —memoisera instansieringen per (funktion, typargument) i pipeline, eller vyd ned `B` genom kedjan så att `level1<B>` som bara vidarebefordrar `B` delar `top<B>`:s instansieringskostnad. `--timings` visar inget av detta (`functions N emitted` är lika för kedja och platt).

**101. En arrayindexering utanför gränsen avslutar programmet tyst med status 103 — inget meddelande, ingen rad, ingen position (0.13.1; fynd 95 antog att arrayer fick en text, och det är fel).** Symptom, mätt i en probe: `xs := [1, 2, 3]; print("before"); print(xs[5])` skriver `before` och avslutar med utgång **103**; samma sak med indexet ur ett värde (`s := 7; xs[s]`). I Storm var det en riktig bugg: en dekodare med en offset deklarerad *utanför* komponentloopen (`mut offset := 0` före `for c in &mut components`) läste den andra komponentens koefficientbuffert utöver dess längd — med hela komponent 0:s längd (65 536 int) för mycket, i komponent 1:s buffert — och programmet dog efter två komponenter utan ett ord, i ett test som en minut tidigare varit grönt på samma form. En felaktig läsning *inom* processens minne ger istället fel pixlar, som var fallet i ~5 block innan offseten växte ur buffer: samma bugg, två symtom, inget av dem namnger platsen. Minimal repro: tre rader ovan. Workaround här: offseten in i loopen den hör till; för att hitta den skrevs komponent 0:s och 1:s DC-koefficienter ut och jämfördes mot en oberoende referens — skillnaden fanns bara i komponent 1, vilket pekar på "något per komponent", inte på IDCT eller Huffman. Rekommendation: en indexering utanför gränsen ska vara en panik med index, längd och källposition (stderr, utgång 101), inte 103 tyst. Det är det enda runtime-felet i Dunder som varken har text eller rad, och det är det som ser ut som "försvunnen kod" i en dekodare: den sista `print` före döden är i ett helt annat funktionssammanhang än den felande raden.

**102. `dunder test` har en standardgräns på ca 5 s per test, och en tung men korrekt test svit rapporteras som FAIL med utgång 124 utan kodfel (0.12.0 och 0.13.1, mätt på Storm).** Symptom: Storms rotsvit (112 `@test`, varav några räven-animationstester tar 5–8 s) kör `dunder test` → **5 FAIL**, varje rad `FAIL tests/x.ddr::name` utan orsak, utgång 1; under 0.12.0 var det 6 FAIL. Samma svit med `--timeout-ms 120000` → **114 passerade, 0 misslyckade på 22 s**. Ingen FAIL-rad säger "timeout", och det finns ingen rad i `dunder test --help` som nämner gränsen eller flaggan. En körning som mäter "äntligen grönt" på 5 tester och ser FAIL läser det som en regression från kompilatorbytet (0.12.0 → 0.13.1) — det var den första hypotesen här, och den tog en mätning att avfärda (0.12.0 gav också FAIL). Minimal repro: `@test fn slow() { mut s := 0; for i in 0..2_000_000_000 { s += i } assert(s != 0) }`. Workaround här: `--timeout-ms 120000` i `tools/`-skriptet som kör alla sviter, och gränsen namngiven i commit-meddelandet. Rekommendation: (a) en timeout-rad ska säga `TIMEOUT after 5000 ms` (ordet finns inte i utgången idag); (b) gränsen står i `dunder test --help` med flaggan som ändrar den; (c) överväg en per-svit gräns i `dunder.toml` så ett projekt med tunga tester inte behöver komma ihåg flaggan (formatet är delat med `test_root`, som redan är där).

**103. Vilken kompilator ett träd kräver syns ingenstans, och grinden som mäter byggtiden frågar inte vilken den körde (Storm, 2026-11-26).** Symptom: Storm `9fa699c` (skrivet på Macen mot 0.13.1-dev) ger under den installerade 0.12.0: `E2002 unknown member 'zeroed' on 'bytes'` i `storm-metal/src/metal.ddr:574` — diagnostiken säger vad som saknas men inte att det är *kompilatorn* som är gammal, och inget i `dunder.toml` säger vilken version trädet kräver. Release 0.13.0 gav samma E2002 (`bytes.zeroed` landade i `ee96969` "Prepare Dunder 0.13.1", efter releasen), så utvägen var att bootstrappa `ee96969` från källan (64 s, tre steg till fixpunkt) och installera för hand (`mv` som `install.sh`, med `.bak` av 0.12.0). Under tiden sade `tools/check.ddr` "ok" för varje programrot *efter* att 0.13.1 byggts: den spawnar `dunder` via PATH, som i en agents terminal faller tillbaka på `~/.dunder/bin/dunder` (fortfarande 0.12.0), och dess rad säger inte vilken kompilator den frågade — en grön rad om ett träd den sedan inte byggde. (Releasesidan är hel: `install.sh` läser SHA ur `release.txt` och `x86_64-linux.gz` finns; en första läsning här konstruerade en URL som 404:ade och skyllde på releasen — fel av den som mätte, inte ett fynd.) Minimal repro: en commit som använder en stdlib-funktion nyare än `~/.dunder/bin/dunder`; `dunder check` säger `E2002` utan versionsrad. Workaround här: `~/.dunder/bin/dunder --version` före varje mätning, 0.13.1 installerad, alla siffror om mätta. Rekommendation: (a) `requires = "0.13.1"` i `dunder.toml`, vägrad med namn vid `dunder build` ("this tree requires Dunder 0.13.1, this is 0.12.0"); (b) `tools/check.ddr` ska skriva `dunder 0.13.1` på sin rad — en grön rad som inte säger vilken kompilator den frågade är inte en mätning (samma form som fynd 86). *Infriat 2026-11-27:* domen säger nu `dunder 0.13.1 (x86_64-linux)`, läst ur själva kompilatorns `--version` — inte ur en tabell — och `dunder (version unknown)` när den inte svarar (fynd 94:s uppföljning).

**104. Ett E5002-capability-fel i *någon* modul får W1002 "unused import" att rapporteras för importer som är i bruk — varningen kommer från ett ofullständigt reach, inte från koden (0.13.1, Storm QA 2026-11-27).** Symptom: en probe med `path`-beroenden till Storm-paketen, utan `capability stdio` så att `sys.eprint` gav `E5002` i probens egen rot, skrev samtidigt `packages/storm-input/src/input.ddr:8:1: warning[W1002]: unused import name 'gfx'` och `packages/storm-ecs/src/ecs.ddr:17:1: warning[W1002]: unused import name 'array'` — två importer som används (`input.ddr:65` tar `&gfx.Input`, `ecs.ddr:82` anropar `array.swap_remove`), i två paket som är gröna i sin egen `dunder check`. Med capability-raden på plats: 0 varningar. I Storm läste sig det som skuld i paketen; det var probens fel som målades på dem. Minimal repro (fyra filer, `dunder check probe3.ddr`): paket `types` med `pub struct Thing { value: i32 }`; paket `helper` (beroende `types`) med `import types`, `pub struct Holder { items: []i32 }`, `pub fn reachable(x: i32) -> i32 { x + 1 }` och `impl Holder { pub fn uses_import(&self, x: types.Thing) -> i32 { self.items.len + x.value } }`; roten `import helper`, `import sys`, `fn main() { _ := sys.eprint("x"); h := helper.Holder { items: [] }; _ := h.items.len; helper.reachable(1) }` **utan** capability-rad. Mätt, fem varianter: (A) som ovan → `helper/src/helper.ddr:1:1: warning[W1002]: unused import name 'types'` + `E5002` i roten; (B) samma med `capability stdio` → 0 varningar; (C) roten når `uses_import` också, med capability → 0; (D) roten når `uses_import`, **utan** capability → **W1002 igen, för en import roten når och använder**; (E) ett `E2002 unknown local` i roten i stället för E5002, med capability → 0 varningar. (D) är den som visar att varningen inte är om importen: E5002 stoppar passet före reach är klart, och W1002 körs på det som hinner finnas — ett annat fel (E2002) gör det inte. Workaround här: capability-raden i proben; varningar från `path`-beroenden läses först när trädet är fritt från E5002. Rekommendation: en diagnostik som beror på ett färdigt reach (W1002, och sannolikt W1001) ska inte rapporteras när något E5002 stoppade modulens kontroll — antingen hoppas varningspassen över när ett capability-fel finns i trädet, eller (bättre) E5002 körs som *sista* pass så reach är helt när det avgörs. En varning om annans paket är den typ av rad som kostar mest att avfärda: den ser ut som ett fynd. *Rättat i efterhand (2026-11-28, Storm QA): det är inte bara E5002, och variant (E) var snäv.* En `E2002` på en **modulmedlem** ger samma kaskad: `fn probe() -> i32 { ui.nope(1) }` tillagd sist i `storm-ui/tests/suite.ddr` (ett fel, på en rad i testet) gav **12 st W1002** för importer som är i bruk — `src/ui.ddr: unused import 'gfx'` (använt på rad 63, 107 och 146), Skrifts tio och zlib:s en — och 0 varningar när raden togs bort. Variant (E) mätte `unknown local` (E2002 för en *lokal*), som alltså inte utlöser det; `unknown member` (E2002 för en medlem av en modul) gör det. Skillnaden är att medlemsuppslagningen aldrig blev klar, så varningspasset såg inga användningar av importerna. Regeln för den som läser en varning är därför bredare än den stod: en varning om annans paket läses först när trädet är fritt från **varje** fel som stoppar en moduls reach — E5002 och E2002 unknown member är de två som är mätta.


**105. `?` finns, men bara för de två inbyggda `Result` och `Option` — en egen enum vars ena variant betyder "ingenting föll" har inget kort uttryck, och varje steg i en sådan kedja är två rader (0.13.1, Storm 2026-11-27).** Symptom: `window(n)?` i en funktion som returnerar enumen `Step` ger `E3099: '?' requires a Result operand and a function returning Result` (caret på `?`, ett fel per `?`). Mätt i en probe: `?` på `Option` i en funktion som returnerar `Option` **fungerar** (`chain_e`), `?` på `Result<_, Step>` där felet är en egen enum **fungerar** (`chain_g`, `"g=1"`), `?` på enumen själv gör det inte — diagnostikens "Result" är alltså snävare än språket (`Option` går också), och det som saknas är varje annan typ med en "fortsätt"-variant. I Storm är formen inte teoretisk: `storm-vulkan` har **17 kopior** av `mut step := x(&mut r)` / `if step != .Ready { return step }` i tre filer (`vulkan.ddr` 9, `device.ddr` 5, `pipeline.ddr` 3, räknade med `grep -c`), medan `storm-metal` för samma arbete — öppna, skapa, förbereda, släppa vid fall — har `prepare` → `Result<(), string>` och `?` på tjugo steg. Skillnaden mellan backends är inte smak: Vulkan har ett tal att rapportera (`VkResult` i `r.lastResult`, som `describe` skriver bredvid stegets namn) och en exhaustiv `name()` över var det föll (E3006 när ett steg läggs till utan namn, 17 namn pinnade i `setup_steps`); en `string` bär ingen av delarna. Att skriva om Vulkan till `Result` för `?`:s skull vore att välja språkets form framför problemets — så design.md tog upp det och skrev av målet (§4). Minimal repro: `enum Step { Ready, Window }`, `unsafe fn window() -> Step { .Window }`, `unsafe fn chain() -> Step { window()?; .Ready }` → E3099 på `?`. Workaround här: de två raderna per steg, och en rad i design.md som säger varför de får stå. Rekommendation: låt `?` gälla varje enum som är deklarerad med en "fortsätt"-variant (t.ex. `enum Step { Ready, … } continue .Ready` eller ett attribut), med samma krav som idag att funktionen returnerar samma enum — det är exakt den utvidgning som gör `Option` möjlig, och den tar bort 34 rader i Storm utan att röra en testpinnad namntabell. Tills dess säger diagnostiken åtminstone vad språket gör: "`?` requires a Result or Option operand and a function returning the same`".

**106. Ett enum har inget antal: en lista som räknar upp dess varianter kan inte kontrolleras mot enumen, och `Enum(n)` förbi sista varianten avslutar programmet tyst med status 108 (0.13.1, Storm 2026-11-27).** Symptom: `storm-vulkan/tests/suite.ddr` har `fn setup_steps() -> [state.SetupStep; 17]`, en handskriven rad per variant, och kommentaren sa sanningen: *"A new variant that is not added here leaves these two tests one step shorter than the enum"* — en regel att komma ihåg, i ett test. Tabellen föddes med sina 17 namn (`0dbc4dd`) och har inte ändrats sedan `62e22ae` lyfte ut den ur två tester till en funktion; enumen har 18 varianter (17 + `Ready`) och ingen har lagts till efteråt, så regeln har **inte** brutits än — det är därför den är kvar. Försöket att göra den självkontrollerande **såg ut att lyckas och bevisade ingenting**: `assert(steps.len == i32(state.SetupStep.Texture))` plus `assert(i32(steps[i]) == i + 1)` var grönt i en worktree med `.Skinning` tillagd i enumen och dess namn i `name()` — pinnen frågade en namngiven variant, inte enumens slut, och det finns inget att fråga. (Att pinnen är grön med en saknad variant är den mätning som gör detta till ett fynd och inte en gissning: den första worktree-körningen gav E3006 på `name()`, vilket är den halva språket håller; den andra, med namnet på plats, var 25/25 grön med tabellen ett steg kort.) Mätt i en probe mot `SetupStep` själv (samma worktree, 19 varianter, `Ready = 0`): `SetupStep(18)` ger `"skinning"`, `SetupStep(19)` avslutar med **utgång 108 och 21 byte utdata** — bara `print`-raden före, ingen diagnostik, ingen fil, ingen rad. Samma död som fynd 95 (skift) och 101 (arrayindex), och samma grund: ett värde ur data når en operation som bara kontrolleras vid kompilering. Vad som *håller*: `dunder test` kör varje test i egen process och skriver `FAIL tests/suite.ddr::overruns_the_enum (exit 108)` vid namn, och testet efter det kör — döden är lokaliserad i en svit, men den är inget värde ett test kan vänta sig. Minimal repro: `enum Step { Ready, Window, Instance, Texture }` och `print("before"); print(Step(4).name())` → utgång 108, `before` är allt. Vad som saknas i språket: (1) ett antal per enum (`Step.count` eller liknande) — med det är `assert(steps.len == state.SetupStep.count - 1)` en vakt som fallerar med tabellens namn; (2) en fallibel form av valideringen (`Step.try(n) -> Option<Step>`), så gränsen kan sökas och fel blir värden i stället för processen. Workaround här: inget som håller — kommentaren vid `setup_steps` säger nu varför den inte kan hålla, med mätningen; `name()` är den halva som hålls, så det som kan fallera tyst är bara att `fail_hands_back_its_step…` blir ett steg kortare. Rekommendation: ett antal per enum är den minsta ändringen som gör "listan täcker enumen" till ett påstående; nästa är en fallibel enumvalidering, för 108 är den tredje tysta döden i den här boken (95, 101) och den enda av dem som inte går att fånga inifrån en funktion. *Rättat i efterhand samma dag*: den första versionen av detta fynd sa att tabellen rördes i 15 committer och att filen hade 131 — båda var kontextrader ur `git log -U0` (`@@ fn setup_steps()…` är hunkens *granne*, inte dess ändring) lästa som ändringar; `git log -S` och en diff per commit ger 0 tillägg och 34 committer i filen.

**107. `size_of` är inte ett konstantuttryck, och diagnostiken låter som att namnet saknas: `pub const N: u32 = size_of(A) / size_of(B)` ger `E3007 unknown or non-constant identifier 'size_of'` (0.13.1, Storm 2026-11-27).** Symptom: `storm-vulkan/src/records.ddr` ville äga antalet vertexattribut på ett ställe — `pub const VERTEX_ATTRIBUTES: u32 = size_of(VertexAttributes) / size_of(VertexInputAttributeDescription)` — och kompilatorn svarade med att `size_of` vore okänt, i ett träd där samma anrop i en funktion en rad senare är grönt. Läsningen i diagnostiken är "du har stavat fel", inte "det här är inte tillåtet i en `const`"; noten som skulle säga det finns inte. Mätt i en probe (`~/tmp-emis/tangent/probe`, en `@c_layout struct Pair { a: u32, b: u32 }`): `const BYTES: u32 = size_of(Pair)` → E3007; `pub fn bytes() -> u64 { size_of(Pair) }` → grönt, och `size_of` returnerar **`usize`**, så ett `u32`-resultat kräver `u32(size_of(A) / size_of(B))` (grönt); heltalsaritmetik på `const` (`const FROM: i32 = FLOATS * 4`) är grönt — det är bara anropen som vägras. Workaround här: `pub fn vertex_attributes() -> u32` — en ren funktion, beräknad ur posten varje gång, med en kommentar som säger varför den inte är en const; `pipeline.ddr` läser den där `vertexAttributeDescriptionCount` tidigare var hårdkodat `3`. En femte attributmedlem följer nu med utan att någon kommer ihåg en siffra. Rekommendation: (a) låt `size_of` (som bara läser en typ) vara ett konstantuttryck — det är det självklara värdet i en `const`; (b) tills dess ska E3007 för ett *känt* namn säga "non-constant call 'size_of' in a constant", inte "unknown identifier".

**108. `Result::unwrap()` på ett `Err(string)` skriver `called Result::unwrap() on Err` — utan nyttolasten, och i en svit med 48 fallande tester utan en enda assertionstext fanns felet bara i prob-form (0.13.1, Storm 2026-11-27).** Symptom: efter att `gfx.Vertex` vuxit från 8 till 12 floats föll 48 av 136 rottester med `exit 104`, och loggen hade *två* sorters rader: `tests/suite.ddr:62: assertion failed: … left = 36 * 8` (ett test med en siffra i meddelandet) och 48 × `called Result::unwrap() on Err` med inget mer. Felet var två handskrivna formatläsare i äkta kod — `storm-scene/src/scene.ddr` `bind_skin` (`vertices.len != indices.len * 8 { return false }`) och `skinning.ddr` `deform` (`slot * 8`) — som `play_view.build` nådde via `woodland.build(…)?`, och `?`-kedjans Err var en `string` med en text som `unwrap` aldrig skrev. Minimal repro: `fn f() -> Result<i32, string> { .Err("the mesh has 36 vertices, expected 48") }` och `f().unwrap()` → `called Result::unwrap() on Err`, nyttolasten syns inte. Workaround här: ett prob-test i repots svit, med `sys.eprint` av `.Err(s)`-grenen (backup och återställning av `tests/suite.ddr`, för proben inte ska lämnas kvar); 20 minuter av timmen gick till att hitta en text som en rad utdata skulle ha sagt. Rekommendation: `unwrap()` på `Err(e)` ska skriva `called Result::unwrap() on Err: <e>` när `e` är en `string` (och motsvarande för `Option`: inget att skriva, men koden är densamma); en panik som döljer värdet den dog av är den typ av rad som kostar mest att avfärda.

**109. E2006 på `sys.eprint(name + "\n")` pekar på operanden, inte på anropet — och orsaken är att `sys.eprint` returnerar ett värde (0.13.1, Storm 2026-11-27).** Symptom: en probe skrev `_ := …`-lös `sys.eprint(path + "\n")` och fick `E2006 unused value` med careten på anropet och texten "bind it or return it" — som lästes som att `path + "\n"` vore problemet (första hypotesen: en `move`-parameter på `path`, dogfood 85 — fel), för ingenting säger att det är *returvärdet* som är oanvänt och att funktionen lagt till radbrytningen själv. I stdlibkällan (`~/Work/dunder/stdlib/sys.ddr:152`) står `pub fn eprint(text: string) -> Status { write_stderr(text + "\n") }`: funktionen lägger själv till radbrytningen **och** returnerar `Status`, så en probe som skriver ut diagnostik behöver `_ := sys.eprint(…)` på varje rad — annars E2006. Under samma prob mättes två stdlibformer till: `sys.args()` finns inte (det är `sys.arg_count()` och `sys.arg(i)`, programargument börjar på 1), och `string + i32`/`string + bool` finns inte heller (`i32.str()` är den idiomatiska vägen). Minimal repro: `import sys` + `capability stdio` + `fn main() { sys.eprint("x") }` → E2006. Workaround här: `_ :=` på varje `eprint` i prober, `.str()` för tal. Rekommendation: (a) en diagnostik som säger *vilket* värde som är oanvänt — "value of type Status returned by 'eprint' is unused" i stället för "bind it or return it", som inte skiljer ett oanvänt returvärde från ett oanvänt uttryck; (b) `eprint` är i praktiken en procedur, så `-> ()` vore den ärliga signaturen (`write_stderr` kan fortfarande returnera `Status` för den som vill läsa den).

**110. Ett felaktigt argumentantal rapporteras bara när alla *närvarande* argument är typ-rätta — den första typmissen bland dem vinner, och antalsfelet kommer aldrig fram. Ett argument som saknas mitt i förteckningen visar sig därför som en typmiss på nästa position, eller som en falsk `E3099` (0.13.1, Storm 2026-11-27, mätt på elva isolerade varianter).** Symptom: README:s `mesh`-exempel saknade `occlusion: f32` näst sist (`…, &emissive_factor, .Opaque)` mot kontraktets tolv parametrar). Med enumen i fullt namn blev diagnostiken `E3001 type mismatch: expected f32, got __dunder_module_43` med careten på enumen — som lästes som att `Surface` vore fel typ på *sin* plats, fast varje argument från den saknade positionen och framåt är förskjutet ett steg. Med enumen bar (`.Opaque`, som exemplet skrev den) blev det `E3099 enum variant needs a type` — och *den var falsk*: samma rad med rätt antal (`…, &emissive_factor, 1.0, .Opaque)`) kompilerar grönt med den bara enumen. Minimal repro, varje fall i sin egen fil (kompilatorn ger ett fel per körning, så flera prob i en fil är en mätning — de andra funktionerna nås ändå genom `_ := f`, så `active`-variabeln i en första prob valde ingenting): `fn four(a: i32, b: bool, c: i32, d: bool) -> i32 { a + c }` och anropen `four(1, true, 7)` → `E3003 wrong argument count: expected 4 arguments, got 3`; `four(1, true)` → `E3003 … expected 4 arguments, got 2`; `four(1, true, 7, true, 9)` → `E3003 too many arguments: expected 4 arguments, got 5` (fynd 63 gäller fortfarande: sedan 0.11.3 finns siffrorna); men `four(1, 2, 3)` → `E3001 type mismatch: expected bool, got i32` med careten på `2`, och inget om att ett argument saknas. Mekanismen: argumenten paras med parametrarna i ordning och typkontrolleras parvis, och antalet kontrolleras först när inget par misslyckats — så en positionsförskjutning (det vanliga felet när något saknas mitt i) får sin första *synliga* felställning där typerna råkar skilja, och den döljer orsaken. Workaround här: räkna argumenten mot deklarationen (fynd 63) och läs en E3001 på ett arguments *sista* position som "något före denna saknas eller är fel", inte som en fel typ på platsen. Rekommendation: kontrollera antalet före typerna — `expected 12 arguments, got 11` är hela felet, och den bilden står sig oavsett vilka typer de närvarande argumenten har. `E3099 enum variant needs a type` på en position vars parametertyp kompilatorn känner är dessutom en diagnostik om positionsförskjutningen den inte vet om: variantens typ gick att härleda i C men inte i A, för i A är parametern på den faktiska positionen en `f32`.

**111. Ett lån från `from` kan aldrig nå `addr`, även när adressen används lokalt (Dunder 0.13.1).** Symptom: `E4005: scoped borrow reaches a raw address` på `stream(&mesh)` och noten `raw address taken here` på `addr(&vertices[0])`. Minimal repro:

```dunder
capability unsafe

struct Mesh { vertices: []f32 }

fn stream(mesh: &Mesh) -> &[]f32 from mesh { &mesh.vertices }

fn upload(vertices: &[]f32) -> bool {
    unsafe { addr(&vertices[0]) != ptr(0) }
}

fn main() {
    mesh := Mesh { vertices: [1.0] }
    assert(upload(stream(&mesh)))
}
```

I Storm kopierar grafikbackendarna omedelbart strömmen till sitt eget minne. Renderaren behåller ändå en ägd kopia per geometrirevision så att backenden kan ta adressen till källan. Rekommendation: överväg en begränsad adress- eller kopieringsoperation vars kontrakt garanterar att lånet stannar inom anropet.

**112. `dunder fmt` läser inte en två nivåer kvalificerad variant i ett `match`-mönster — `Module.Variant` går, `alias.Module.Variant` är `expected ')'` — medan kompilatorn accepterar båda (Dunder 0.13.1).** Symptom: `dunder check --tests` grönt på 81 moduler och `dunder test` grönt, men `dunder fmt --check tests/editor_tree.ddr` svarar `tests/editor_tree.ddr:32:34: expected ')'` med utgång 1 — kolumn 34 är den *andra* punkten i `.Some(scene.Shape.Cube) => { … }`. Alla tre former är lagliga för kompilatorn (mätt: `.Some(.Cube)`, `.Some(Shape.Cube)` och `.Some(scene.Shape.Cube)` ger alla `checked`), så det är ingen felaktig kod som formateraren vägrar utan korrekt kod — och `fmt --check` i pushlistan blir då ett fel på rätt kod. Minimal repro, två filer:

```dunder
// scene.ddr
pub enum Shape { Cube, Plane }
```

```dunder
// d.ddr
import scene

fn pick(shape: Option<scene.Shape>) -> bool {
    match shape {
        .Some(scene.Shape.Cube) => true,
        _ => false,
    }
}
```

`dunder check d.ddr` → `checked d.ddr (2 modules)`; `dunder fmt --check d.ddr` → `d.ddr:5:26: expected ')'`, utgång 1 (kolumn 26 är punkten efter `Shape`). Mätt varianter: `.Some(Shape.Cube)` med enumen i samma fil → både `check` och `fmt` gröna; `.Some(scene.Shape.Cube)` genom en import → `check` grönt, `fmt` rött. Formateraren har alltså en egen mönsterparser som klarar en nivå av kvalificering men inte två, och den hänger inte med när kompilatorns grammatik utökas — samma grund som fynd 87 (två parserar, ett språk). Workaround här: bind nyttolasten och jämför — `.Some(shape) => { found = shape == scene.Shape.Cube && … }` (`Shape` är `i32`-backed, så `==` går; `Option<Shape>` saknar `Eq`, så `if x == .Some(scene.Shape.Cube)` är `E3004` och inget alternativ). Rekommendation: låt `fmt` och kompilatorn dela mönstergrammatiken — en form som den ena accepterar och den andra vägrar gör `fmt --check` i pushlistan till ett fel på korrekt kod, och nästa fix i den ena parsern är en ny skillregel i den andra.

**113. En lokal referens från `ref_at` nekas även i ett `unsafe`-block (Dunder 0.13.1).** När AppKit tar emot text från en callback behöver den läsa sin fasta händelsebuffert. Att binda `ref_at(sink_address())` till `&mut Sink` ger `E4003: local borrow requires a named owner; temporary borrows are limited to calls`. En namngiven pekare leder i stället till `E4005: scoped borrow analysis was not prepared`. Minimal repro:

```dunder
capability unsafe
struct Counter { value: i32 }

fn main() {
    unsafe {
        address := static_bytes("native", 8)
        counter: &mut Counter = ref_at(address)
        counter.value = 1
    }
}
```

Storm skickar `ref_at(address)` direkt till en funktion med en lånad parameter. Den formen går att bygga och köra. Dunder bör ge samma konkreta råd om anropsformen för båda diagnostikerna.

**114. En `pub fn` utan anropare i trädet är en *hypotes* om död kod, inte en mätning — det enda som skiljer "död" från "nedströms kontrakt" ligger i ett annat repo, och inget verktyg ser det (Dunder 0.13.1, Storm 2026-11-28).** Symptom: `gltf.skin_bindings` (rad 544–608, 65 rader: typen `SkinBinding` plus funktionen) hade **noll** referenser i hela Storm-trädet — `grep -rnw skin_bindings --include=*.ddr --include=*.md` gav bara definitionsraden, `dunder check --unused-functions` var tyst (fynd 64: flaggan ser bara privata funktioner), och `dunder test` grönt — sedan Micke:s `849d2da` flyttade spelet ut ur repot och tog bort den enda anroparen (`src/art_asset.ddr`). Avläst mot trädet är det ett självklart raderingsärende (AGENTS.md "noll död kod"): mätt med `grep -rnw <name>` över `src/`, `packages/`, `tools/` och `tests/` är `skin_bindings` den **enda** `pub fn` i `storm-gltf` och `storm-scene` utan anropare i trädet (0 träffar utanför definitionsraden; `bind_skin`/`skinning.deform` nås bara av `storm-scene`:s egna tester). Mätt mot ägaren: Blomsterskogen (`0fd8517`, ett annat repo som beroende via `storm = { git = …, rev = "46a5c93" }`) anropar `gltf.skin_bindings`, `gltf.asset_from_json` och `scene.bind_skin` från `src/art_asset.ddr:37` och `woodland.ddr:165`. Att radera hade brutit spelet vid nästa rev-bump, och inget i Storm hade märkt det. Minimal repro (två paket, `lib` + `app`, `app` beroende av `lib` via `path`; `lib/src/lib.ddr` med `pub fn used_by_app`, `pub fn used_only_downstream` och `fn private_uncalled`, `app/src/main.ddr` anropar bara `used_by_app`): `dunder check` i `lib` → `checked src/lib.ddr (1 modules)`; `dunder check --unused-functions` i `lib` → `W1003 private function 'private_uncalled' has no references outside its own definition` och **inget** om `used_only_downstream`; samma flagga i `app`-trädet → `checked src/main.ddr (2 modules)`, tyst. Tre funktioner med noll anropare i det hårda trädet, tre olika sanningar: en privat (död, sedd), en publik med anropare i trädet (levande, osedd), en publik med anropare i ett annat repo (levande, osedd). Verktyget kan inte skilja de två sista, och det är inte ett verktygsfel: frågan "vem anropar detta?" har inget svar i ett repo när svaret ligger utanför det. Workaround här: en publik funktion utan anropare i trädet är en hypotes att *bekräfta* innan radering — (1) `grep -rnw <name>` över hela trädet inkl. `docs/` och `tools/`; (2) om repot har nedströmskonsumenter (design.md länkar dem: Blomsterskogen för Storm), klona dem grunt (`git clone --depth 1`, `~/.dunder/git/checkouts/` håller redan de rev:en ett annat repo låser) och grep där; (3) ett `@test` som når funktionen är den enda hållbara markören i trädet — `skin_bindings` hade inget, så dess enda livslina var ett annat repo. Rekommendation (två delar, den första är verktygets): (a) `--unused-functions` bör kunna rapportera `pub fn` utan referenser i *trädet* som en egen, svagare klass (`W1004 public function 'x' has no references in this tree`) — inte som fel, för publik är ett löfte om externa anropare, men som en rad som säger vad den såg; idag är den gröna raden ett påstående om `main`:s räckvidd som läses som hela projektet (fynd 94:s grund). (b) Ett paket som är ett bibliotek (har `test_root` och konsumenter via `git`/`path`) bör kunna deklarera sina externa kontrakt — en `pub fn` i `[exports]` i `dunder.toml` eller en `@export`-markering — så att "publik och utan anropare i trädet" antingen är *deklarerat* (kontrakt, testas) eller *odeklarerat* (död, W1004 blir ett fel). Sedan 0.12.0 finns flaggan; det som saknas är skillnaden mellan "osedd" och "sedd och levande". I Storm bokförs nu `skin_bindings`-familjen i `docs/next-steps.md` §4 som kontrakt för Blomsterskogen, och det är en dokumentsats som håller den levande — inte ett test.

**115. Ett adapterobjekt kan inte lagra ett exklusivt lån (Dunder 0.13.1).** En RHI-adapter som vill behålla åtkomst till en befintlig enhet fick `E4003: a field cannot store an exclusive borrow`. Minimal repro:

```dunder
struct Adapter { device: &mut i32 }

fn main() {
    mut device := 0
    adapter := Adapter { device: &mut device }
    _ := adapter
}
```

I runtime äger loopen grafikenheten och skickar ett avgränsat `&mut` till inkopplingsfunktionen vid varje anrop. Rekommendation för språket är ett uttryckligt lån som kan ingå i ett adaptervärde när dess räckvidd kan bevisas statiskt.

**116. `size_of` på en vanlig struct ger `E5003 C layouts can contain only unmanaged C fields` — diagnosticen beskyller fältet, felet är typen (Dunder 0.13.1, Storm 2026-11-28).** Symptom: en pin av en Dunder-posts storlek (`assert(size_of(state.Renderer) == 5736)`, formen fynd 76 rekommenderar för varje kluster) skrevs på en struct *utan* `@c_layout`, och kompilatorn svarade med C-layoutens fältregel och caret på **`size_of`**, inte på typen. Las som "något fält i `Renderer` är ohanterat" — men inga fält är det; `size_of` accepterar bara C-layouter (`docs/ffi.md` beskriver den enbart där, så vägran är avsiktlig). Minimal repro:

```dunder
capability stdio
import sys

pub struct Point { x: i32, y: i32 }

fn main() { _ := sys.eprint(usize(size_of(Point)).str()) }
```

`dunder check` → `error[E5003]: C layouts can contain only unmanaged C fields` med caret under `size_of`. Samma struct med `@c_layout` framför sig kompilerar och skriver `8`. Två structar med *samma* fältnamn ger alltså två olika svar på samma uttryck, och det felande svaret namnger inte skillnaden. Workaround här: läs E5003 vid `size_of`/`align_of` som "typen är inte `@c_layout`" och lägg på `@c_layout` när det är sant (det var det inte för `Renderer` i Storm — den håller `string`-fält och fick ingen pin; `size_of`-pinnen är för C-poster, och det är formen `state.Renderer` i `storm-vulkan` har). Rekommendation: en egen diagnostik för `size_of`/`align_of` på en icke-C-typ — `E50xx size_of requires a @c_layout type, got __dunder_module_N` — med den type-namnande not fynd 84 efterfrågar; fältregeln E5003 ska brandas på fältet den gäller, inte lånas ut av ett uttryck som vägrar en hel typ. Mätt: 0.13.1, `~/tmp-emis/p4probe/{d,e}.ddr`.

**117. En bindning i en match-arm utan block är `E2002 unknown local 'x'` — diagnostiken letar efter en deklaration som saknas när felet är formen (Dunder 0.13.1, Storm 2026-11-28).** Symptom: en prob som skulle skriva ut ett matchat värde skrevs som `match r { .Ok(steps) => _ := sys.eprint(steps.str()), .Ok(.Skipped) => _ := sys.eprint("skipped"), .Err(e) => _ := sys.eprint(e) }` och `dunder check` svarade `error[E2002]: unknown local '_'` med caret på `_` i den *första* armen — och ingenting om de två andra, inte heller att en arm är ett uttryck och en bindning inte är ett. Las som "`_` är inte deklarerat i den här modulen", vilket är nonsense (`_ :=` är språkets eget kast-form), och de naturliga gissningarna går fel väg: att `_ :=` inte vore tillåtet på en `Status`-return (fel — det är regeln för `sys.eprint`, fynd 109), att `steps` vore fel typ (fel — inget om `steps`), att tre kopior av felet vore tre fel (fel — kompilatorn stannar vid den första armen; var och en av tre är samma fel). Minimal repro, fyra varianter i samma fil-form (`fn f() -> Result<i32, string> { .Ok(1) }`, `capability stdio`, `import sys`):

```dunder
// A: _ := i arm  ->  error[E2002]: unknown local '_'      (caret på _)
match f() { .Ok(v) => _ := sys.eprint("ok"), .Err(e) => _ := sys.eprint(e) }
// B: x := i arm  ->  error[E2002]: unknown local 'x'      (samma fel, namngiven bindning)
match f() { .Ok(v) => x := sys.eprint("ok"), .Err(e) => x := sys.eprint(e) }
// C: block-arm   ->  checked (grön; W1001 unused 'v' är ett separat, rätt fel)
match f() { .Ok(v) => { _ := sys.eprint("ok") }, .Err(e) => { _ := sys.eprint(e) } }
// D: bart anrop  ->  error[E3006]: unused match arm value  (caret på SISTA armens värde)
match f() { .Ok(v) => sys.eprint("ok"), .Err(e) => sys.eprint(e) }
```

A och B visar vad som händer: en arm parses som ett *uttryck*, så `x := e` läses som uttrycket `x` följt av `:= e`, och `x` slås upp som en lokal — därför "unknown local 'x'" för varje namn, inte bara `_`. D är släkt med fynd 110:s "caret på nästa arm": värdet som klagas på är den sista armens, inte den första som bar ett värde. Workaround här: en arm som ska binda eller skriva skrivs som ett block (`{ _ := … }`), eller hoistas till en lokal före matchen (`steps := match r { … }; _ := sys.eprint(steps.str())`) — den andra formen är den som fick proben att köra. Rekommendation: när en arm börjar med en bindning (`ident :=` eller `_ :=`) ska diagnostiken vara E1002/E3006-formen "a match arm is an expression; wrap statements in a block", med caret på `:=` — inte E2002 på namnet; E2002 ska betyda "namnet är inte deklarerat", och här är namnet precis det som håller på att deklareras. Mätt: 0.13.1, `~/tmp-emis/swallow/{a,b,c,d}.ddr`, alla fyra med `dunder check` i samma katalog.

**118. `assert(a && b)` faller utan `left`/`right` — en kedjad assertion skriver villkoret som text men inte vilket led som föll eller med vilka värden (Dunder 0.13.1, Storm 2026-11-28).** Symptom: en assertion `assert(n.len == 6 && n[5] == "post" && window.posts == 1)` föll med `tests/executor.ddr:321: assertion failed: n.len == 6 && n[5] == "post" && window.posts == 1` och *inga* `left`/`right`-rader; samma test med `assert(n.len == 0)` skrev `left = 7` och `right = 0`. Kedjan är den form en passordningstest naturligt tar (längd, sista element, räknare i ett påstående om en ram), och när den faller är det enda som står vilken rad — inte vilket av tre led, och inte det mätta talet. Tre körningar till gick åt till att dela upp den i enbart `n.len == 0` för att läsa `7` (ett test i paketet `storm-render`, 20 s per körning med `--timeout-ms 120000`). Minimal repro, två tester i samma fil (`root` och `test_root` = filen):

```dunder
@test fn chain_falls() {
    xs := [1, 2, 3]
    assert(xs.len == 0 && xs[0] == 9)      // assertion failed: xs.len == 0 && xs[0] == 9   — inga värden
}

@test fn bare_falls() {
    xs := [1, 2, 3]
    assert(xs.len == 0)                   // left = 3, right = 0
}
```

Det som är rätt och ska behållas: kortslutningen. `xs[0]` i den första aldrig utvärderas (ett_index utanför_ hade dött med 103 enligt fynd 101, och gör det inte), så en kedjad assertion är säker att skriva. Det som saknas är bara det som skrivs när den faller. Workaround här: dela kedjan i en assertion per led när ett test faller och talet behövs (`assert(n.len == 0)` → läs `left` → skriv talet → behåll kedjan), eller skriva talet i texten (`"four frames: " + n.len.str()` i assert-meddelandet) när det finns. Rekommendation: när en fallen assertion innehåller `&&` ska runtime skriva vilket led som var falskt och dess båda sidors värden (`n.len == 6  left = 7, right = 6`) — kompilatorn har uttrycket vid assert-bygget, och en `&&`-kedja är ett Träd av binära uttryck den redan går igenom för att skriva villkoren. En assertion som döljer vilka värden den dog av är samma form som fynd 108:s `unwrap()` utan nyttolast. Mätt: 0.13.1, `~/tmp-emis/skyhook/probe/a.ddr`, `dunder test`: `chain_falls` (exit 104, text utan värden) och `bare_falls` (exit 104, `left = 3`, `right = 0`) i samma körning.

**119. Ett index som kompilatorn känner till — en literal eller en `const` — på en fast array kontrolleras inte mot längden vid kompilering; det är samma tysta död 103 som ett index ur data (Dunder 0.13.1, Storm 2026-11-28).** Symptom: `the_frame_count_is_spelled_by_its_constant` avslutades med `assert(usize(state.FRAME_COUNT * 8 * 3) <= size_of(state.Renderer))` under kommentaren *"the three arrays are as long as the constant says, measured, not counted"* — ett påstående om tre `[ptr; FRAME_COUNT]`-arrayer som är `48 <= 5880` och inte kan falla så länge renderaren är större än tre pekare. Varför stod det där? Därför att det som *skulle* mäta längden — att indexera `r.commands[FRAME_COUNT - 1]` och låta `r.commands[FRAME_COUNT]` vägras — inte går: båda kompilerar grönt. Minimal repro:

```dunder
capability stdio, unsafe
import sys

pub const FRAME_COUNT: i32 = 2

@c_layout
pub struct Renderer { commands: [ptr; FRAME_COUNT] }

unsafe fn main() {
    mut r: Renderer = zeroed()
    r.commands[FRAME_COUNT] = ptr(9)
    _ := sys.eprint("wrote past the array")
}
```

`dunder check` → `checked min.ddr (9 modules)`, utgång 0. `dunder run` → **utgång 103, ingenting skrivet** — `eprint`-raden efter skrivningen kommer inte ut. Kontroll med literalen `r.commands[2]`: också `checked`, utgång 0. Så fynd 101:s text ("E3007 kontrollerar literals, inte värden") gäller inte fast array-index: här kontrolleras varken literal eller `const`, trots att kompilatorn har båda talen i handen när den känner till typen — `[ptr; 2]` med index `2` är ett fel den kan se utan att köra något. Skillen säger att ett index "past a short array" accepteras i tysthet (hänvisning till 101); det som är nytt här är att det gäller även när indexet är en namngiven konstant med känd längd på typen — den form en ring-buffer med `[ptr; FRAME_COUNT]` och `r.current % FRAME_COUNT` skriver varje frame, och den form en array-pin naturligt tar. Workaround här: assertionen raderades (`f4a1ec1`), och vakten är källgransen i samma test — ingen literal `[ptr; N]`, `..N`, `% N` eller allokeringsantal `N` bredvid ett ringnamn, med `FRAME_COUNT` som den enda stavningen — som *är* testad röd. En längd som skall hålla mäts med `size_of` på posten (`owned_records_keep_their_size`), aldrig genom att indexera. Rekommendation: E3007 skall kontrollera ett array-index mot längden när båda är kända vid typning — literal, `const` eller `const`-uttryck mot `[T; N]` med `N` känd — med diagnostikens form `index 2 is past [ptr; 2]` och caret på indexet. Det är samma kontroll som redan vägrar `i32(1).shl(32)` (E3007), och den tar bort en hel klass av tysta döder i ring-buffertar och tabeller. Mätt: 0.13.1, `~/tmp-emis/framesize/{min,lit}.ddr`, `check` och `run` för varje.

**120. En varning är ett fel för hand, inte för verktyget: `dunder check` avslutas med 0 även när den skrivit en varning, och `--unused-functions` är opt-in — så en grind som ärver kompilatorns stdio kan inte se den döda funktionen den precis fick (Dunder 0.13.1, Storm 2026-11-28).** Symptom: `packages/storm-ui/tests/layout.ddr` bar `fn near(a: f32, b: f32) -> bool { (a - b).abs() < 0.0001 }` från `200c330` utan en enda anropare — testerna jämför med exakta `==` på värden som `0.5` och `36.0`, alla exakt representerbara i `f32` — genom **8 committer** där var och en rapporterade `storm: check 29 roots, 0 failed, …, ok`. Det var sant: grinden körde `check` utan `--unused-functions` (fynd 64: W1003 rapporteras bara om man ber om den) och räknade kompilatorns *utgångskod*, som är 0 med en varning. Mätt på en prob med en död privat fn och en oanvänd import: `check --unused-functions` → utgång **0**, en `warning[W1003]`-rad på **stderr** och `checked …` på stdout; `check --help` → `unknown option: --help`; `dunder --help` listar ingen flagga som förvandlar varningar till fel. AGENTS.md:s "en varning är ett fel här" var alltså en regel som den som läste den gröna raden måste tillämpa med ögat, och det är samma form som fynd 64, 86 och 94: det gröna är sant om *det den frågade*, inte om trädet. Minimal repro: `fn dead() -> i32 { 1 }` i en testmodul, sedan `~/.dunder/bin/dunder check --tests --unused-functions; echo $?` → `0`. Workaround här: `tools/check.ddr` äger regeln en gång — varje rot kontrolleras med `--unused-functions`, kompilatorns båda strömmar läses (`Command::spawn` + `take_stdout`/`take_stderr` + `io.read_to_end` till dess slut, sedan `wait`, så en lång diagnostik aldrig blockerar kompilatorn på en full pipe — `inherit_stdio` gav inget att läsa), skrivs hela ut, och en rad med `warning[` räknas som en fallen rot tillsammans med utgångskoden; roten namnges en gång med sina orsaker (`packages/storm-core --tests: 1 warning(s) — does not check`). Kontraktet bevisat i full trädkopia, båda vägar: orörd → 0; en död privat fn i `storm-core/tests/suite.ddr` → 1 med funktionens namn från kompilatorn; `E2002` i `tools/build-time.ddr` → 1 med `1 warning(s), errors` (den trasiga funktionen är samtidigt oanvänd, så båda orsakerna är äkta); en oregistrerad testmodul → 1 med filnamnet; ett argument → 2. `near` raderades. Rekommendation: kompilatorn ska få en flagga (`--deny-warnings`) som ger utgång 1 när en varning skrevs, så en grind inte behöver läsa sin egen diagnostik för att veta att den fallerade — och som `cargo rustc -- -D warnings` gör den regeln till verktygets, inte läsarens.
**121. `dunder check` i ett paket kontrollerar rotmodulens importgraf — en publik syskonmodul i `src/` som roten inte importerar är osynlig för den, och en trasig sådan ger `checked … `, utgång 0 (Dunder 0.13.1, Storm 2026-11-28).** Symptom: `packages/storm-core/src/` är `core.ddr` + `quat.ddr`; `core.ddr` importerar bara `std.math`, och `quat.ddr` nås som `core.quat` av konsumenten (`import core.quat as quat`). En kapslad `fn bilinear(…) { … }` inuti en metod i `quat.ddr` (som inte får finnas: `error[E1002]: expected expression`, markören på namnet) gick **grönt** genom `~/.dunder/bin/dunder check src/core.ddr --unused-functions` → `checked src/core.ddr (2 modules)`, utgång 0 — `(2 modules)` är sanningen och hela sanningen: `quat.ddr` var inte bland dem, och raden lät som paketets. Mätt igen med syntaktiskt trasig kod (`fn broken_probe( { this is not dunder` sist i `quat.ddr`): `dunder check` i paketkatalogen → `checked src/core.ddr (2 modules)`, utgång **0**; `dunder check --tests` i samma katalog → en `error[`-rad (test_roten importerar `quat.ddr`). Det är samma hål som fynd 2b/94 (ett program under `tools/` nås av ingen form) men ett snäpp närmare: *inne i ett pakets `src/`*, och det träffar exakt den modul som är publik och exporteras som `paket.syskon` — den roten har minst skäl att importera. En ny publik syskonmodul kan alltså landa på `main` syntaktiskt trasig med paketets egen `check` grön, och det är test_roten som räddar den, inte `check`. Workaround här: `tools/check.ddr` (fynd 120) kontrollerar varje paket med `--tests` *från insidan*, och det är den som såg `E1002` direkt när testet kördes — men det tog en `dunder test`-runda (20 s) i stället för en `check` (2 s), och den gröna `check`-raden förstörde inte misstanken: jag läste `(2 modules)` som "två källfiler" och gick vidare till testerna. Rekommendation: (a) `dunder check` i ett paket utan argument ska kontrollera *paketets* rötter, inte *rotmodulens* importgraf — varje `.ddr` under paketets `src/` är en rot att nå och namnge i raden (`checked src/core.ddr, src/quat.ddr`); (b) tills dess ska raden säga vad den frågade: `(2 modules)` bredvid en katalog med tre filer är den enda ledtråden, och den räckte inte — fynd 120:s form igen, den gröna raden sann om det den frågade. Själva kapslade fn-en är inte ett eget fynd: `E1002 expected expression` på namnet är rätt diagnos, och en lokal funktion inuti en metod är rimligt att vägra — den kom bara först när test_roten nådde modulen.
**122. Ett kodblock i en `.md` har ingen kompilator: README:s "Fönstret"-block bar `window.sky(&ivp, &sun, &zenith, &horizon)` och `mesh(…, &sky, …)` i sju och en halv timme efter att `f6c663a` (2026-11-28 17:25) gjort ramens ljus till en hook (`set_sky` en gång per ram, `sky(&ivp)` med ett argument, `mesh` utan `&sky`) — och den commit som ändrade traiten rörde varken README eller något program som bar anropen (Dunder 0.13.1, Storm 2026-11-29).** Symptom: blocket underhölls *samma dag* (`10a5482`, 09:51, lade occlusion-styrkan på `mesh`-raden — rätt mot kontraktet då), och vid 17:25 bytte kontraktet form utan att README följde med; design.md och next-steps.md gjorde det. Mätt i en prob mot en konkret backend (`fn probe(window: &mut vulkan.Window)` nått från `main`, alla blockets lokaler givna): `sky`-radan är `error[E3003]: too many arguments: expected 1 arguments, got 4` (kompilatorn stannar där), och med den borttagen är `mesh`-radan `21:82: error[E3001]: type mismatch: expected &__dunder_module_144, got &__dunder_module_135` med markören på `&textures` — fynd 84:s namnlösa modulnummer och fynd 110:s form: ett argument för mycket mitt i listan läses som fel typ på *nästa* argument, så en läsare som provade blocket hade fått ett typfel på rätt rad men med fel orsak. Varför såg inget verktyg det? Blocket är inget program: `tools/check.ddr` kontrollerar 29 rötter (8 program + 21 sviter) och inget av dem är en markdown-fil; `examples/scene.ddr` är en rot och grön, men den ritar en quad utan ljus och har aldrig innehållit `&sky` (mätt: `git show f6c663a:examples/scene.ddr | grep -c '&sky'` → 0), och det finns en enda anropare genom kontraktet — `window.set_sky(&view.sky)?` på `storm-render/src/frame.ddr:193`, exekutorn; de övriga träffarna är traiten, de två implementationerna och `tests/executor.ddr` — alltså bars README:s anrop av *inget* exempelprogram, och det gröna exemplet bevisade inget om blocket bredvid. Det är fynd 94/97/120:s form en nivå upp: ett utdrag som inte är en rot är inte kontrollerat, och en grön grind säger inget om text den aldrig läste. Minimal repro: ett README-block med ett trait-anrop, en commit som ändrar traitens aritet, `dunder run tools/check.ddr` → 0 failed. Workaround här: proben ovan — README-blockets tvivelaktiga rader ordagrant mot en konkret backend, en prob per påstående feltyp (fynd 110:s recept), och det var den som gav båda diagnostikerna; sedan skrevs blocket om till kontraktets form med prob B (samma anrop med hooken: grön, 34 moduler). Rekommendation: (a) för Dunder — ett kodblock i dokumentation ska kunna *vara* en rot: en `@doc_example`-markering eller ett `dunder check --doc README.md` som lyfter varje ```dunder-block till en namnlös modul och typkontrollerar den (Rusts `mdbook test`/`doctest` form), så ett block som tappar kontakten med kontraktet faller i samma grind som koden; (b) tills dess bör ett block som visar kontraktets anrop inte vara den enda bäraren av dem — i Storm borde `examples/` ha ett program som kör *hela* ramformen (set_sky, sky, mesh) och README-blocket vara ett utdrag ur det, så exekvering av exemplet är kontrollen av blocket. Att `check` inte når `.md` är inte en Dunder-brist i sig (kompilatorn läser `.ddr`); bristen är att språket inte har något sätt att markera att *det här* blocket är kod och ska hållas grönt, och att det inte finns något verktyg som gör det åt hand.

**123. En `i32` som är "VkResult eller en påhittad sentinel" kan inte skiljas i typen, och `-1` är ett riktigt VkResult-namn: `texture.ddr` returnerade `-1` för "Storms eget tak" på fyra ställen och varje `result_name` på vägen upp skrev `VK_ERROR_OUT_OF_HOST_MEMORY` — en full texturetabell, en fallen sampler och en frame utan descriptor-pooler rapporterades alla som minnesbrist hos värden (Dunder 0.13.1, Storm 2026-11-29, `89e590c`).** Symptom: `make_sampler` var `Result<ptr, string>` med *rätt* namn (`enums.result_name(code)`) och anroparen `if made.is_err() { return -1 }` — kastade texten och ersatte den med ett tal som råkar vara `VK_ERROR_OUT_OF_HOST_MEMORY` (`enums.ddr`: `ErrorOutOfHostMemory = -1`). `setup` gjorde `device.fail(&mut r, -1, .Texture)` när `allocate` gav 0 (ingen Vulkan alls), `make_pool` gav `-1` när `poolCount >= POOLS` (inget anrop), och `vulkan.ddr` skrev `"the material descriptor pool could not be made (" + enums.result_name(pooled) + ")"` — en text som *såg ut* som att den namnger vad som föll, och ljög på tre av fyra vägar. Fynd 73 (en `-> ()`-prototyp osynlig vid `_ :=`) och fynd 76 (en ut-parameter läst som handtag) är samma familj: ett tal som är sant för *något* och inte för det stället. Det som gjorde det omöjligt att se: `Result<T, string>` fanns redan på helpern, och det var *anroparen* som översatte den till `i32` för att en annan anropare (`setup`) vill ha en `SetupStep` med en kod — två konsumenter som vill ha två saker, och den ena vann över den andra med en sentinel. Minimal repro: `fn f() -> Result<i32, string> { .Err("-device lost-") }`, `fn g() -> i32 { if f().is_err() { return -1 } 0 }`, `print(enums.result_name(g()))` → `VK_ERROR_OUT_OF_HOST_MEMORY`. Workaround här: helpern returnerar det den vet — `make_sampler` är `i32` VkResult med handtaget genom en ut-parameter (som `staging_buffer`/`begin`/`finish` redan var), `make_pool` returnerar *endast* drivrutinens kod (pool-taket kollas i `bind`, den enda plats det kan nås), `begin_frame` är `Result<(), string>` med drivrutinens namn, och `allocate` = 0 blir `fail(0, .Texture)` — formen `device.ddr` redan använder vid `count == 0`, där `describe` utelämnar parentesen för att 0 betyder "Vulkan sade ingenting". Pinnat i ett test (`a_texture_table_that_is_not_there_begins_and_binds_nothing`: en nollställd `Renderer` går genom `begin_frame` → `.Ok`, `bind` → `ptr(0)`, och `result_name(-1) == "VK_ERROR_OUT_OF_HOST_MEMORY"` står där som *beviset på lögnen*), rött bevisat med `begin_frame` → `.Err` (exit 104). Tre captures byte-identiska mot `5df3839` (spel, Fox, DamagedHelmet: 0 av 1 024 000 pixlar). Rekommendation: (a) för Dunder — detta är argumentet för en `i32`-typ som *inte* är `i32`: en `enum VkResult` (negativa varianter; registriet äger talen) som returtyp gör `-1` till `ErrorOutOfHostMemory` och "påhittat" oskrivbart; att `enums.ddr` genererar `-> i32` för `VkResult` är generatorens val (fynd 6c: negativa block läses som `i32`), och nästa `tools/vk.ddr`-steg är en `Result`-form vid gränsen så att en helper varken kan kasta namnet eller hitta på ett tal. (b) En tumregel för hand tills dess, i skillen: **en funktion som returnerar `i32` som felkod ska ha *en* källa till tal — drivrutinens eller Storms egen, aldrig båda — och om båda behövs är det en `Result` med text eller en `bool` plus koden i ett fält.** En `grep -n 'return -1'` i en Vulkan-backend är en lukt, inte ett fel: `-1` i `enums.ddr` är namngivet.

**124. En genomsökning som räknar `warning[W1003]`-rader och stöter på kompilatorns `expected a single source file` skriver `0` — fynd 120:s form igen, den gröna raden sann om det den frågade, men nu i *min* handskrivna skalloop (Dunder 0.13.1, Storm 2026-11-29).** Symptom: `for f in packages/*/src/*.ddr; do dunder check --unused-functions $f ... | grep -c W1003; done` gav 0 för vartenda paket, och en planterad `fn dead_probe` i en kopia av `storm-core` sågs inte. Orsaken var inte grinden: `check --unused-functions src/core.ddr src/quat.ddr` → `expected a single source file` på **stderr, utgång 2** (mätt), `grep -c` räknade 0 varningar på *felraden* — alltså "0 träffar". Med *en* fil såg samma kommando `dead_probe` direkt (`warning[W1003]: private function 'dead_probe' has no references outside its own definition`), och `tools/check.ddr` (29 rötter, `--unused-functions` på varje, 0 failed) var grönt hela tiden. Det är fynd 120 med ombytta roller: där var det verktyget som ärvt kompilatorns stdio och läste utgångskoden; här läste skalet *fromvarningar* och tolkade en vägran som ett svar. Minimal repro: `dunder check a.ddr b.ddr 2>&1 | grep -c W1003` → `0`; utan röret: utgång 2 och texten på stderr. Workaround: en räknare som "hittade inget" ska bevisa att den frågade — räkna först rötterna som faktiskt *kontrollerades* (utgång 0 eller en `error[`-rad, aldrig `expected a single`) och skriv det talet bredvid nollan; i denna timme blev det `tools/check.ddr` som fick vara sanningen och skal-loopen som togs bort. Kompilatorn gör redan det rätta: utgång 2 är verktygens kontrakt för "kunde inte köras" (samma tal som `tools/vk.ddr --check` och `tools/check.ddr` använder), och texten står på stderr. Rekommendation: (a) för Dunder — inget i `check`; däremot vore "en rot per fil" för flera argument den naturliga betydelsen (`fmt` tar flera filer, `check` tar en — samma verbolik, olika aritet, och det är asymmetrin som lockade fram `src/*.ddr`). (b) För varje script som räknar diagnostiker: läs utgångskoden innan du räknar rader, och skriv *antalet rötter som faktiskt kontrollerades* bredvid nollan — en räknare som inte gör det har aldrig varit röd; här var det `tools/check.ddr` (29 rötter, 0 failed) som var sanningen, och skal-loopen som togs bort.

**125. En `size_of`-pin på en post som allokeras med samma `size_of` kan inte falla rätt — och slutfyllningen får den att tiga om ett nytt fält (Dunder 0.13.1, Storm 2026-11-29, `2ad4f0f`).** Symptom: `owned_records_keep_their_size` i `storm-vulkan/tests/suite.ddr` bar `assert(size_of(state.Renderer) == 5880)`, och `vulkan.ddr:107` allokerar registret med `allocate(1, size_of(state.Renderer))` — samma uttryck på båda sidor av `==`. Pinnen är den största enskilda churn-källan i repot: **11 av 48 committer** till sviten (den svit med flest committer av alla 46) var bara denna siffra (`f6c663a`, `09f37a2`, `aa275d0`, `b6adb9b`, `93baa0a`, …), varje "1 insertion, 1 deletion". Och mätt i en kopia av paketet: ett nytt `u32`-fält i `Renderer` (`probe_field: u32` efter `family`) ger `size_of` **5880 oförändrad** — det landar i postens slutfyllning (align 8, sista fältet 4 byte brett) — och **hela sviten är grön, 31 av 31, med ett fält till**. Först `ptr` + `u32` ger 5896 och pinnen faller. Så pinnen rapporterar "något flyttade" när ett 8-byte-fält tillkommer, och *ingenting* när ett 4-byte-fält tillkommer: den kan inte skilja rätt från fel, och det den ser är inte det som är fel. Det är fynd 119:s familj (en vakt vars kommentar säger "mätt" men som aldrig var röd), med en vinkel till: 119:s vakt kunde aldrig falla, denna kan falla — men bara på en storlek, aldrig på ett fel. Samma form hittades i `storm-metal/tests/suite.ddr`:114: `assert(size_of(objc.Runtime) <= 2048)` på en post som är en lokal `zeroed()` i `objc.load`, aldrig allokerad med `size_of` och aldrig skickad hel över FFI — ett tak med 27 ord + två poster mot 2048 och inget som läser gränsen. Minimal repro:
```dunder
capability stdio, unsafe
import sys
@c_layout pub struct Big { a: [u64; 7], tail: u32 }
@test fn pin() { unsafe { assert(size_of(Big) == 64) } }   // grönt — men lägg till `more: u32` och det är fortfarande 64
pub unsafe fn main() { _ := sys.eprint(usize(size_of(Big)).str()) }   // 64 med och utan `more: u32`
```
Vad som är rätt och ska behållas: de sju klusterpins i samma test (`Depth` 24, `Material` 152, `Atlas` 136, `Environment` 960, `Shadow` 120, `Stage` 96, `Capture` 56) och `texture.Slot` 48 / `Table` 3072. De har en *extern domare* — `Table` allokeras med `size_of(Table)` och indexeras som C med `stride = size_of(Slot)`, så en Slot-post som växer utan att `Table` (fast `[Slot; 64]`) är ett fel pinnen ser — och de tio C-posterna i Metal-sviten (`Size` 16 = `CGSize` osv.) döms av SDK:s compiler. Workaround här: Renderer-pinnen raderades med en kommentar som säger varför den inte finns (`2ad4f0f`), Metal-taket på samma sätt (`f26cfbd`); design.md §3b och next-steps §7 sade "pinnad" och rättades. Regel i skillen: **en `size_of`-pin ska ha en domare som inte är `size_of`** — en C-ABI mot gcc/SDK, en fast array som indexeras med en främmande stride, eller en drivrutin som läser posten hel. En post som bara nås som `&mut T` genom `ref_at` och allokeras med `size_of(T)` behöver ingen pin: typen håller varje skrivning inom den, och det är kompilatorns eget påstående att den jämförs med. Rekommendation: (a) för Dunder — inget i kompilatorn; men `@c_layout`-postens *padding* är inte observerbar från språket (`align_of` finns, en fältoffsett genom `addr(&r.field)` är det enda måttet), så en pin som vill se ett nytt fält kan inte skrivas utan att räkna fält för hand — och det är inte en pin värd. (b) För den som skriver en pin: skriv i kommentaren *vad* som faller när den är röd och namnge domaren; kan svaret inte sägas utan att nämna `size_of` på andra sidan är det inte en pin utan en rad churn. Uppmätt med `git log -G'size_of\(state.Renderer\) =='` (11 committer) och churn-skriptet över 307 committer (fynd 64:s form: `--format=%H`, 40-hex-markörer, `assert commits == rev-list --count HEAD`).

**126. `Option<T>` har `Eq` bara när `T` är inbyggt — en enum som är jämförbar direkt slutar vara det inuti `Option`, och `Result` likaså (Dunder 0.13.1, Storm 2026-11-29, `5b3a44a`).** Symptom: testet av `enums.result_of` — `pub fn result_of(code: i32) -> Option<VkResult>` — skrevs som `assert(enums.result_of(-1) == .Some(enums.VkResult.ErrorOutOfHostMemory))` och föll med `error[E3004]: type 'Option<VkResult>' does not implement Eq`, caret på `==`. Det som misstror: *samma* enum jämförs grönt utan `Option` (`v == want` inuti en `match`), `Option<i32>` jämförs grönt med `==`, och `Option<string>` likaså — så läsningen vid första ögonkastet är att enumen saknar `Eq`, eller att `Option` saknar den, och båda är falska. Mätt med en probe per rad: `Code == Code` grönt; `Option<Code> == Option<Code>` E3004; `Option<i32> == Option<i32>` grönt; `Option<P>` för `struct P { x: i32 }` E3004 (men `P == P` direkt är *också* E3004 — en struct har ingen `Eq` alls, så där är den konsekvent); `Result<i32, Code> == Result<i32, Code>` E3004. Asymmetrin som är fyndet: **en `i32`-backad enum har `Eq`, och `Option<enum>` har den inte** — `Option` får sin `Eq` från de inbyggda typerna, inte från `T`. Minimal repro:
```dunder
capability stdio
import sys
pub enum Code { Ok = 0, Fell = -1 }
pub fn main() {
    a := Code.Ok
    if a == Code.Ok { _ := sys.eprint("enum: Eq") }            // grönt
    b: Option<Code> = .Some(.Ok)
    if b == .Some(.Ok) { _ := sys.eprint("unreachable") }     // E3004 type 'Option<Code>' does not implement Eq
}
```
(En probe till för den som läser fort: `if .Some(1) == .None` med obundna literaler på båda sidor är inte detta fynd utan `E3099 enum variant needs a type` — skillens kända regel; bind ena sidan.) Workaround här: `fn is(r: Option<enums.VkResult>, want: enums.VkResult) -> bool { match r { .Some(v) => v == want, .None => false } }` plus `.is_none()` för de negativa fallen — samma form som fynd 91 (`[i64; 5] == [i64; 5]`), och den håller; men varje `Option<Enum>`-jämförelse i repot kostar nu en hjälpfunktion, och `assert(x == .None)` är inte skrivbart för någon användartyp. Rekommendation: (a) för Dunder — `Option<T>` och `Result<T, E>` ska ha `Eq` precis när `T`/`E` har den (en enum utan payload är en `i32` med namn; dess `Eq` är cheap att flytta in i `Option`), och E3004 ska *säga* vad som saknas: `type 'Option<Code>' does not implement Eq` låter som att `Option` är problemet, när det är `Code`:s saknade `Eq` inuti den — texten `because 'Code' does not implement Eq` hade besparat de fyra proberna. (b) För den som skriver ett test mot `Option<Enum>`: `match` med en `is`-hjälpare från början; `==` mot `.Some(.X)` är en form kompilatorn tar emot för `i32`/`string` och vägrar för allt användardefinierat, så den ser ut att fungera tills typen är din egen.

**127. `:=` på ett namn som redan är deklarerat i ett yttre block deklarerar tyst en ny lokal per iteration, och varningen W1001 kallar den "unused" — när den läses, skrivs och är anledningen till att den yttre aldrig ändras (Dunder 0.13.1, Storm 2026-11-29).** Symptom: `chain_matrix` gick uppåt genom en föräldrakedja och skrev `out := core.multiply(matrix_for(...), out)` inuti `while`-kroppen, med `mut out := core.identity()` utanför. Efter loopen var `out` identiteten och funktionen returnerade `L(top)` i stället för `L(top)·L(group)` — lövet som `destroy` lossade stod på (1, 1, 0) i stället för (3, 1, 0), och ingenting sade varken varför eller var. Kompilatorn varnade, men med fel orsak: `warning[W1001]: unused variable 'out'; prefix with '_' if intentional` med markören på `:=`-namnet. Variabeln är inte oanvänd — den initieras från den yttre och `return out` två rader senare läser den — det som händer är att den *skuggar* den yttre, och det är den yttre som är avsedd att ändras. `dunder check` avslutas med 0 (fynd 120), och i `tools/check.ddr` hade raden fallerat roten som "1 warning" med en text som pekar på fel tingest. Minimal repro:
```dunder
capability stdio
import sys

pub fn main() {
    mut total: i32 = 0
    mut i := 0
    while i < 3 {
        total := total + 1
        i = i + 1
    }
    _ := sys.eprint("total after loop: " + total.str())   // 0
}
```
`dunder check` → `warning[W1001]: unused variable 'total'` på raden i loopen, utgång 0; `dunder run` → `total after loop: 0`. Att det är en skuggning och inte en omtilldelning syns i att den yttre `total` läses på `eprint`-raden med sitt startvärde; att `i = i + 1` på raden under fungerar visar att `=` är tilldelningen och `:=` deklarationen — två tecken, samma namn, två betydelser, och skillnaden syns först i ett värde som är fel tre nivåer upp. Jämför Rust: samma program är `error[E0306]`/shadowing *med* den avsiktliga betydelsen att den inre är en ny binding — men där varnar inget, och här varnar kompilatorn för något annat. Det som gör fyndet till ett fynd är texten: en varning som säger "unused" om en variabel som är initierad från och senare lästs genom den yttre ledde till att den lästes som en kvarlämnad rest (och kunnat raderas med `_`), när det rätta var att byta `:=` mot `=`. Workaround här: `=` i loopen (och kommentaren på raden namnger fyndet). Regel i skillen: **ett namn som ska ändras över en blockgräns tar `=` — aldrig `:=`, och en `W1001` inne i en loop på ett namn som finns utanför är en skuggning att läsa, inte en död variabel att radera.** Rekommendation: (a) för Dunder — `:=` på ett namn som redan lever i ett yttre block ska vara antingen ett fel (`E2005 duplicate declaration` gäller idag bara inom samma block) eller en varning med rätt text: `'out' shadows an outer local; use '=' to assign it` — kompilatorn har båda namnen i handen när den bygger den inre bindingen, och det är exakt den information W1001 saknar. (b) `W1001` ska inte säga "unused" om en variabel som läses innan blocket tar slut; den kan inte veta att den yttre var den avsedda, men den kan säga att den inre *används* och ändå skuggar. Mätt: 0.13.1, `~/tmp-emis/decompose/shadow.ddr`, `check` och `run`; och i `storm-scene` genom att `detaching_from_a_rotated_grandparent_bakes_the_whole_chain` var röd med (1, 1, 0) och grön med `=`.

**128. En enum-variant som betyder "föll här" kan återanvändas som "har redan gjorts" — samma tal, två betydelser, och ingenting i typen kan skilja dem (Dunder 0.13.1 och 1.0.0, Storm 2026-11-29, `e161670`).** Symptom: `ibl.setup` började med `if r.environment.iblPass != ptr(0) { _ := sys.eprint("ibl: the environment maps are already built"); return .Environment }` — och `build_environment` översatte varje steg utom `.Ready` till `.Err("could not build the environment maps at environment maps")`. Ett andra anrop rapporterade alltså ett färdigt arbete som ett misslyckat, med en text på stderr som *sade* att det var klart, bredvid en som sa att det inte gick. Mätt med en prob mot `open_preview` (offscreen, ingen olåst session behövs): tre `build_environment` i rad → `Ok`, `Err(could not build the environment maps at environment maps)`, och proben avslutades; efter ändringen → `Ok`, `Ok`, `Ok`. Varför stod det så? `SetupStep` har arton varianter och exakt en som betyder "ingenting föll" (`.Ready`, pinnad i `every_setup_step_is_named_and_ready_is_the_sentinel`). Ett tredje utfall — "klart, och det var klart sedan förut" — finns inte i enumen, och hjälparen valde den enda variant som nämnde miljön. Samma form i samma commit: `ui.setup` tog `create_atlas`:s och `create_pipeline`:s steg och skrev om båda till `.Ui` med texten `"ui: no atlas"`, så en `pipelines.build` som föll lästes som en atlas som inte fanns; `ibl.create_cube`/`stage_lut` och `texture.staging_buffer` (tre kopior, var och en) returnerade en nollbild eller en `Staging { buffer: ptr(0), … }` vid fel och kastade VkResult, så `setup` skrev `.Environment` utan `device.fail` och `describe` bar *föregående* stegs kod eller 0. Allt är fynd 123:s familj — ett tal som är sant för *något* och inte för det stället — med en vinkel: 123 handlade om en `i32` (`-1` = `VK_ERROR_OUT_OF_HOST_MEMORY` = "påhittad"), och här är talet en namngiven variant som *är* rätt namn för klustret och fel namn för händelsen. Minimal repro:
```dunder
capability stdio
import sys

pub enum Outcome { Done, AlreadyDone, Fell }

pub fn step(built: bool) -> Outcome { if built { return .AlreadyDone }; .Done }
pub fn report(o: Outcome) -> string { match o { .Done => "built", _ => "could not build" } }

pub fn main() {
    _ := sys.eprint(report(step(true)))    // "could not build" — för något som stod färdigt
}
```
En enum med en `AlreadyDone` är inte heller svaret: `report` vill behandla den som `Done`, och en `match` som skriver `.Done, .AlreadyDone => "built"` har flyttat ihop dem för hand — det är vad Metal gör i praktiken (`ibl.destroy` + `ibl.build`, "built again means built anew") och vad Vulkan nu gör: frågan "är det byggt?" besvaras inte av returtypen alls utan av `r.environment.iblPass != ptr(0)`, som `destroy` håller sann genom att skriva hela posten till `nothing()` (förra lämnade den döda handtagen kvar, så frågan log efter `destroy`). Workaround här: (a) `ibl.setup` bygger om och `destroy` nollställer posten; (b) `ui.setup` vidarebefordrar steget (`mut step := …; if step != .Ready { return step }`) och texten ägs av `describe`; (c) `upload_atlas` är `Result<(), string>` som sin syster `ui.draw` — Storms egna vägranar (mått, pixellängd) är text med talen i, drivrutinens är `"at " + device.describe(&r, .Ui)`, och `describe` flyttade till `device.ddr` bredvid `fail` (den enda skrivaren av `lastResult`); (d) `create_cube`/`stage_lut` är `-> i32` med handtagen genom ut-parametrar och staging-bufferen är *en* fabrik, `device.staging_buffer`, med en städning per väg — de tre kopiorna läckte var och en på sitt eget fel. Tre captures (spel, Fox, DamagedHelmet) byte-identiska mot basen — mätt två gånger, mot `9ddea9e` med 0.13.1 och mot `d00a16e` (Dunder 1.0.0) med 1.0.0, efter en rebase som löste fyra konflikter i `vulkan.ddr`/`ui.ddr` (`ref_at(address)` → `ffi.from_ptr_mut<state.Renderer>(address).as_mut(&mut r_owner).unwrap()`), i att ingen regel i texten ändrades. Rekommendation: (a) för Dunder — inget i kompilatorn; `SetupStep` är en korrekt enum för *var* det föll och kan inte bära "och det behövdes inte", precis som fynd 105:s "`?` på en enum vars ena variant betyder 'ingenting föll'". Det som skulle ha sett detta är ett verktyg, inte en regel: en genomsökning av `SetupStep`-returnerande funktioner efter `return .<Variant>` utan `device.fail(` på samma rad (mätt på `9ddea9e`: 25 `return .<Variant>` utan `fail(` i `storm-vulkan/src`; 6 av dem sväljde en VkResult eller en händelse — `ui.ddr` 148/150, `ibl.ddr` 295/323/328/523 — och 19 var vägranar utan någon kod att sätta: SDL, presentation, tomma mått, argument) är samma form som `tools/check.ddr`:s `warning[`-räkning — det gröna är sant om det den frågade, och här frågade ingenting. (b) Regel i skillen: **en enum-variant med ett klusternamn är inte ett namn för en händelse; ett tredje utfall ("redan gjort") är inte en variant av "föll" utan frågan ett fält eller en separat `bool` — och den som skriver `return .X` utan `fail(` ska kunna säga varför `lastResult` inte ska sättas.**

**129. `dunder test` visar aldrig assertionens text — varken `left`/`right` eller ett handskrivet meddelande — bara `FAIL tests/suite.ddr::name (exit 104)`, så ett fallande test i en svit är ett namn utan ett värde (Dunder 1.0.0, Storm 2026-11-29).** Symptom: sju tester i `storm-play`, ett nytt rött, och körningen skrev exakt `FAIL tests/suite.ddr::a_fall_off_the_world_restarts_the_playtest_and_a_won_game_is_never_a_fall (exit 104)` och ingenting mer — fyra assertioner i rad att gissa mellan, var och en med ett flyttal eller ett heltal som testet var skrivet för att mäta. Fynd 118 visar att runtime *har* värdena (`bare_falls` → `left = 3`, `right = 0`) — men det var testfilen körd som program, och det är inte vad `dunder test` gör. Mätt på en minimal svit (`~/tmp-emis/probe_assert`, tre `@test`, `dunder test` med stdout och stderr i samma rör): `assert(1 == 2)` → `FAIL … (exit 104)`, `assert(1 == 2 && 3 == 4)` → samma rad, `assert(1 == 2, "one is not two")` → samma rad. Barnprocessens assertionstext (`…:2: assertion failed: … left = 1, right = 2`) skrivs aldrig av köraren; `dunder build --tests` finns inte (`unknown option`, exit 2) så det finns heller inget sätt att bygga testbinären och köra den för hand. Tre prob-varv denna timme gick till att skriva ut värden ett test redan hade beräknat (golvet var −3.5 och inte −3.75: plattformens `size` är full höjd; omstarten vid tick 79 och 673 och inte 672), varav ett åt att upptäcka att en egen `grep -E 'FAIL|passed'` ändå hade filtrerat bort en rad som aldrig kom. Workaround här: en prob-fil bredvid switen (`capability stdio`, `import ..src.x as x`, `sys.eprint` per steg, `dunder run tests/probe.ddr`), raderad före commit — och `_ :=` i en match-arm är förbjudet (fynd 117), så probens grenar tar `{ }`. Rekommendation: `dunder test` ska låta barnets stderr passera för ett test som faller (efter `FAIL`-raden, indraget, som `cargo test` och `go test` gör), och assertionens text ska alltid skrivas — ett handskrivet meddelande som aldrig når skärmen är fynd 108:s `unwrap()` utan nyttolast i en andra kostym. För fynd 118 innebär det att dess rekommendation (`left`/`right` för kedjans falska led) måste gälla körarens utdata, inte bara en direkt körning, annars hjälper den inte där tester faktiskt körs.

**130. En post klonad ur en `map` med `get().unwrap()`, som lever medan samma map söks igen, kan göra att en annan post försvinner eller att processen dör med SIGSEGV — utan diagnostic, och beroende på allokeringsmönstret (Dunder 1.0.0, Storm 2026-11-29).** Symptom: `tools/vk.ddr --check` var rött på `main` sedan 1.0-flytten (`76ee3a2`) med `vk: VkRect2D.offset has a type this tool does not translate: VkOffset2D` — trots att `VkOffset2D` står i verktygets egen `STRUCTS`-tabell och i registret. Nålat med en sond per steg: i `registry()` finns posten vid slutet (1773 poster), i `main` direkt efter `return r` finns den, och i `STRUCTS`-loopen försvinner den **mellan två rader av samma iteration** — efter att `ComponentMapping` lästs ut med `for um in &r.records.get(m.type_name).unwrap().members` och klonen droppats, var `r.records.contains("VkOffset2D")` falskt, medan `r.records.len()` fortfarande var 1773. Poster som aldrig söktes igen (`VkExtent3D`) försvann aldrig; sex poster (`ComponentMapping`, `ImageSubresourceRange`, `Offset2D`, `Extent2D`, `ClearColorValue`, `ClearDepthStencilValue`) gjorde det, och vilka berodde på vilka sonder som fanns kvar i koden — en `sys.eprint` emellan flyttade felet. Mapen är frisk i sig (`put` på samma nyckel ersätter, `contains`/`get`/`at` överensstämmer, hash för två likalydande strängar lika); det som skiljer friskt från sönder är **om klonens hanterade fält (`members`) läses före nästa lookup** — och med fem poster och en medlem var alla varianter gröna. Minimal repro, deterministiskt SIGSEGV tre av tre utan en rad utdata:

```dunder
capability stdio
import std.map as map
import sys

struct M { type_name: string, name: string }
struct R { name: string, members: []M }

fn step_b(m: &map.Map<string, R>) -> i32 {
    mut total := 0
    for i in 0..5 {
        rec := m.get("VkR" + i.str()).unwrap()
        for mem in &rec.members {
            if m.contains(mem.type_name.clone()) {
                nested := m.get(mem.type_name.clone()).unwrap()
                total += nested.members.len
            }
        }
        total += rec.members.len
    }
    total
}

fn main() -> i32 {
    mut m := map.Map<string, R>::new()
    for i in 0..5 {
        m.put("VkR" + i.str(), R { name: "VkR" + i.str(), members: [M { type_name: "VkR1".clone(), name: "a".clone() }, M { type_name: "uint32_t".clone(), name: "b".clone() }] })
    }
    _ := sys.eprint("step_b=" + step_b(&m).str())   // exit 139, ingenting skrivet
    0
}
```
`dunder run` → utgång 139 tre gånger av tre. Med **en** medlem i `members` grönt; med `rec := m.at("VkR" + i.str())` (ett lån, ingen klon) grönt med två medlemmar och `get()` kvar på den inre lookupen. Med en medlem och tre funktioner i rad var `m.len()` dessutom 6, 5 och 1 i två körningar av samma program — en map som aldrig fått en post borttagen. Vad som händer är inte en map som glömmer: `get` klonar posten (`self.entries[index].value.clone()`), klonen delar bufferten med originalet, och när klonen droppas medan loopen fortfarande har `&rec.members` och originalets medlemmar i spel frigörs minne som ännu läses — heap-skada, och nästa hash-lookup läser en sönderhamnad `slots`- eller `entries`-äge. Workaround här: tolv `X.get(k).unwrap()` i `tools/vk.ddr` blev `X.at(k)` (ett lån, ingen klon, panics på saknad nyckel som `unwrap` gjorde), tre rader `contains` + `get` + `push` + `put` blev `r.blocks.entry_or_default(k).push(…)`, och `variant_number` beräknas en gång per variant i `main` (`numbers: []i64`) i stället för en gång till i skrivaren — vare sig ett bandaid, det är det dubbla arbetet som exponerade buggen, och `--check` är grönt för alla tre filer för första gången. Rekommendation: antingen är `get` på en post med hanterade fält en move ur mapen (då ska typen säga det), eller så är klonen oberoende (då ska dropen inte röra originalet) — i båda fallen är det kompilatorns fel, inte läsarens; och en `map` som tappar poster utan diagnostic är fynd 101:s familj (tyst död) med en heap-skada i stället för en indexkontroll. En grep efter `.get(.*).unwrap()` på en map med hanterade poster är den billiga vakten tills dess.

**131. Ett `i32`-värde i en structs `i64`-fält ger inte E3001 utan kompilatorns interna `E9001 mir_verify: Aggregate field 1 type mismatch` (Dunder 1.0.0, Storm 2026-11-29).** Symptom: en prob med `struct C { block: string, value: i64 }` och `C { block: "B".clone(), value: i }` där `i` är loopvariabeln (`i32`) föll med `error[E9001]: mir_verify(main): Aggregate field 1 type mismatch`, caret på hela literalen — en kod i 9000-serien som är MIR-verifierarens, inte typkontrollens, och en text som inte namnger vare sig fältet (`value`), typerna (`i32` mot `i64`) eller konverteringen. Varje annan typmiss i språket är E3001 med båda typerna namngivna, så denna läser som en kompilatorbugg (det är den också: E9001 är en invariant som verifieraren ska hålla, inte ett meddelande till användaren) och kostar en omväg innan man ser att det är ett heltal av fel bredd. Minimal repro:

```dunder
capability stdio
import sys

struct C { block: string, value: i64 }

pub fn main() -> i32 {
    for i in 0..2 {
        c := C { block: "B".clone(), value: i }
        _ := sys.eprint(c.block + c.value.str())
    }
    0
}
```
`dunder run` → `e9001.ddr:8:14: error[E9001]: mir_verify(main): Aggregate field 1 type mismatch`, utgång 1. Med `value: i64(i)` grönt (`B0`, `B1`). Workaround: en explicit konvertering (`i64(i)`) — som här, i `tools/vk.ddr`-prober. Rekommendation: typkontrollen ska ge E3001 (`expected i64, got i32`) på fältet, och E9001 ska aldrig nå en användare — en verifierare som faller är ett kompilatorfel med en ticket, inte en diagnostic.

**132. En genererad fil som committats formaterad kan aldrig återges av sin generator — och `--check` som jämför oformaterad utdata mot den är röd för alltid, utan att säga varför (Storm 2026-11-29, verktyg `tools/vk.ddr`).** Symptom: med fynd 130 botat gick `--check api` grönt, men `layout` och `enums` rapporterade `differs from what the registry generates` — och diffen var **en tom rad på slutet** av varje fil, ingenting annat (`git diff | grep '^[-+]' | grep -v '^[-+][-+]' | grep -v '^[-+]$'` → 0 rader). Mätt: generatorn avslutar varje post med `\n\n` (även den sista), `dunder fmt` tar bort den sista tomma raden (en femradig prob bekräftar: `}\n\n` → `}\n`), och HEAD:s `layout.ddr`/`enums.ddr` är `fmt --check`-rena medan `api.ddr` — den enda av de tre som *matchade* — inte är det (`internal formatter verification failed`). Så två av tre genererade filer committades fmtade (1.0-flytten `76ee3a2` rörde dem), och sedan dess har `--check` inte kunnat bli grönt mot trädet: det sågs inte, för api-kraschen (fynd 130) kom först i varje körning. Minimal repro: skriv `layout.ddr` med generatorn, kör `dunder fmt` på den, kör `--check` → `differs`, fast innehållet är detsamma. Workaround här: de två filerna omskrivna från generatorn (diff mot HEAD: två tomma rader), och regeln i `AGENTS.md` — `dunder fmt` bara på filer du rört — gäller *inte* genererade filer: de rörs av generatorn, och generatorns utdata är det som commit:as. Rekommendation: `--check` ska säga *vad* som skiljer (första avvikande raden, som `diff` gör) i stället för bara "differs", så en tom rad på slutet inte ser ut som ett registerfel; och `tools/check.ddr` ska köra `vk.ddr --check` för alla tre delar i porten, så ett rött `--check` inte kan stå en hel kompilatorversion.

**133. Ordningsföljden i `[dependencies]` kan avgöra om en uttryckligen beviljad capability fungerar (Dunder 1.0.0, macOS arm64).** Under paketsammanslagningen föll `dunder check` med `error[E5002]: dependency 'skrift' requests capability 'filesystem', which is not granted in dunder.toml` trots uttryckliga filsystemsgrants längs den direkta vägen till Skrift.

Minimal repro med fyra paket och lokala sökvägar. Varje manifest har ett vanligt `name`, `version` och `root`. Rotkällan för `narrow` kan vara tom.

```toml
# app/dunder.toml
[dependencies]
narrow = { path = "narrow" }
engine = { path = "engine", capabilities = ["filesystem"] }

# app/narrow/dunder.toml
[dependencies]
engine = { path = "../engine" }

# app/engine/dunder.toml
[dependencies]
leaf = { path = "../leaf", capabilities = ["filesystem"] }
```

```dunder
// app/src/main.ddr
import engine
fn main() -> i32 { engine.value() }

// app/engine/src/engine.ddr
import leaf
pub fn value() -> i32 { leaf.value() }

// app/leaf/src/leaf.ddr
capability filesystem
pub fn value() -> i32 { 0 }
```

`dunder check` ger `leaf/src/leaf.ddr:1:12: error[E5002]: dependency 'leaf' requests capability 'filesystem', which is not granted in dunder.toml` och utgång 1. Byt plats på de två beroenderaderna i appens manifest. Då går både `dunder check` och `dunder run` grönt med samma grants och källfiler. Den tillfälliga lösningen var att deklarera den direkt beviljade vägen före den indirekta. Dunder bör lösa effektiva grants för hela beroendegrafen före modulvalidering. Ett direkt grant som ersätter ett tidigare indirekt grant måste slå igenom även hos transitiva beroenden, oberoende av manifestets radordning.

**134. Ett `for` med tuppelmönster över `json.Doc.members(node)` kan hoppa över alla objektfält eller ge SIGSEGV (Dunder 1.0.0, arm64-macOS).** Symptom: MCP accepterade ett argumentvärde under schemats miniminivå när objektets fält validerades med `for (key, value) in doc.members(node)`. Objektets `count` var korrekt, men ingen iteration kördes. Den här mindre proben skriver `1` och avslutar testet med `exit 139` tre gånger av tre:

```dunder
capability stdio
import std.json as json

fn inspect(doc: &json.Doc, node: i32) {
    print(doc.count(node))
    for (key, value) in doc.members(node) {
        print(key + "=" + value.str())
    }
}

@test fn object_members() {
    doc := json.Doc::parse_text("{\"a\":1}")
    inspect(&doc, doc.root)
}
```

Workaround: spara `doc.members(node)` i en mutabel lokal och använd `while` med `match members.next()` för att hämta nästa par. Samma prob skriver då `1` och `a=1`; MCP-sviten verifierar att ogiltiga indata avvisas innan verktyget körs. Rekommendation: jämför kompileringen av `for` över den lånade iteratorn med det explicita `next()`-anropet och lås båda formerna med ett exekveringstest som kontrollerar nyckel och nodindex.

**135. `dunder test` hoppar över alla barn i `for child in doc.children(array)` (Dunder 1.0.0, arm64 macOS).** Symptom i scenens rundresetest var `camera refers to an invalid index`. `doc.count(nodes)` gav 6, men loopen lade inte till någon nod. Samma sak går att reproducera utan Storm.

```dunder
import std.json as json

@test fn children_should_visit_both() {
    doc := json.Doc::parse_text("[1,2]")
    assert(doc.count(doc.root) == 2)
    mut count := 0
    for child in doc.children(doc.root) {
        count += i32(doc.as_i64(child).unwrap())
    }
    assert(count == 3)
}
```

`dunder check --tests` godkänner filen och `dunder test` ger `FAIL …::children_should_visit_both (exit 104)` tre av tre gånger. Om funktionen körs som `main` och returnerar summan ger `dunder run` utgång 3. Ett explicit `next()`-anrop på en separat iterator före testets loop gör även den ursprungliga `for`-loopen grön. Storm går över samma barn med en muterbar iterator och `next()` direkt. Lägg reprotestet i Dunders testkörning och kontrollera att den implicita `Iterator::next` följer med vid kodgenerering även när modulen saknar explicita anrop. Se även fynd 134 om `Doc.members`.

Nattposts sparfil återgav samma fel med en array av två booleska värden.
Dunders testbyggare följde explicita funktionsanrop men missade det
implicita anropet till en importerad iterators `next`. Felet är rättat på
Dunders `main`. Den självbyggda kompilatorn besökte båda barnen med både
`run` och `test` på macOS och Linux. [Kompilatorändring och regressionstest](https://github.com/Mik-pe/dunder/commit/a58a6e311868a0aac24599c028297e64b1925de7)

**136. `print` accepterar `f32` och `f64` utan att skriva dem (Dunder 1.0.0, macOS arm64).** Storms README-exempel anropade `print` med resultatet av skalärprodukten. Typkontrollen gav utgång 0 utan varningar. Programmet gav utgång 0 med tom stdout mellan två markörrader. Samma beteende är reproducerat för `f64`.

```dunder
capability stdio

fn main() -> i32 {
    single: f32 = 5.0
    double: f64 = 6.0
    print("before")
    print(single)
    print(double)
    print("after")
    print(single.str())
    print(double.str())
    0
}
```

`dunder check --unused-functions` passerar och `dunder run` skriver `before`, `after`, `5.0` och `6.0`. **Workaround.** Anropa `.str()` på flyttalet före `print`. **Rekommendation.** Låt `print` skriva flyttal med samma representation som `.str()`, eller rapportera ett typfel för ett argument som utskriften saknar stöd för.

**137. Typinferensen för `if` med `.None` och `.Some(f()?)` når MIR med fel nyttolast (Dunder 1.0.0, arm64 macOS).** Scenläsarens valfria ljusdata gav `error[E9001]: mir_verify(decode): Enum Aggregate payload type mismatch` på `.Some` och `Aggregate field 0 type mismatch` på dokumentets konstruktor i denna minimering.

```dunder
struct Lighting { fill: f32 }
struct Document { sky: Option<Lighting> }

fn reader() -> Result<Lighting, string> { .Ok(Lighting { fill: 0.25 }) }

fn decode(flag: bool) -> Result<Document, string> {
    sky := if flag { .None } else { .Some(reader()?) }
    .Ok(Document { sky: sky })
}

fn main() -> i32 {
    if decode(false).unwrap().sky.unwrap().fill == 0.25 { 0 } else { 1 }
}
```

Storm anger `sky: Option<Lighting>` och binder `value := reader()?` före `.Some(value)`. Inferensen bör förena grenarnas typer innan konstruktorernas nyttolaster sänks till MIR och ge en typdiagnos om nyttolastens typ inte kan bestämmas.

**138. En generisk traitmetod försvinner i releasebygget.** Dunder 1.0.0 för arm64-macOS typkontrollerar provet nedan. `dunder run repro.ddr` skriver 0 och avslutas med status 1. `dunder run -g repro.ddr` skriver 2 och avslutas med status 0. En metod utan eget typparameter skriver 2 även i release. I Storm gjorde felet att initiering och frigöring av enhetens resurser uteblev. En generisk retur av `Result<(), string>` gav dessutom bland annat `called Result::unwrap_err() on Ok` och utgång 105 i provbyggen. Att skriva resultatet genom en utparameter återställde inte anropet.

```dunder
capability stdio

trait Device {}
struct FakeDevice {}
impl Device for FakeDevice {}

trait Project {
    fn setup<B: Device>(&mut self, device: &mut B) -> i32 { 1 }
}

struct Game {}
impl Project for Game {
    fn setup<B: Device>(&mut self, device: &mut B) -> i32 { 2 }
}

fn initialize<P: Project, B: Device>(project: &mut P, device: &mut B) -> i32 {
    project.setup(&mut device)
}

fn main() -> i32 {
    mut game := Game {}
    mut device := FakeDevice {}
    observed := initialize(&mut game, &mut device)
    print(observed.str())
    if observed == 2 { 0 } else { 1 }
}
```

Storm skickar vanliga typade funktionspekare för initiering, scenbyten och frigöring. Rekommendation för Dunder är att specialisera anropet mot den konkreta implementationen och testa returvärde och sidoeffekter i både release och debug.

**139. Upprepningssyntax tappar värdet eller längden när en slice skapas.**

**Symptom.** Dunder 1.0.0 på arm64-macOS bygger och kör utan diagnostik (exit 0), men skriver `3.0`, `0.0`, `1.0` för programmet nedan. Det andra talet ska vara `1.0`.

```dunder
capability stdio

fn first(a: []f32) -> f32 { a[0] }

fn main() -> i32 {
    direct: [f32; 2] = [3.0; 2]
    print(direct[0].str())
    print(first([1.0; 2]).str())
    print(first([1.0, 1.0]).str())
    0
}
```

En uppföljning med samma kompilatorversion ger längd 1 både med ett
literalt och med ett beräknat antal i en lokal `[]u8`. Programmet går
igenom `dunder check` och skriver `1/1/4` med utgång 1 vid `dunder run`.

```dunder
capability stdio

fn main() -> i32 {
    n := 4
    literal: []u8 = [0; 4]
    dynamic: []u8 = [0; n]
    fixed: [u8; 4] = [0; 4]
    print(literal.len.str() + "/" + dynamic.len.str() + "/" + fixed.len.str())
    if literal.len == 4 && dynamic.len == n { 0 } else { 1 }
}
```

**Workaround.** Skriv elementen som en explicit slice-literal när funktionsparametern är `[]f32`. För en dynamisk längd kan en loop fylla slicen med `push`. `std.bytes.zeroed(n)` ger en nollfylld `[]u8`.

**Rekommendation.** Bevara både upprepningsvärdet och längden vid sänkningen till en slice, eller ge en diagnostik om formen inte stöds. Testa körning med ett värde skilt från noll och ett antal större än ett.

**140. En `for`-loop över ett anrop som returnerar en lånad array kan skada arrayen (Dunder 1.0.0, macOS arm64).** I testet för First Lights 128 sfärer räknade `for mesh in world.graph.static_meshes()` upp exakt en lagrad geometri. Nästa läsning av geometrin dödade testprocessen med utgång 139. Ändringen till indexerad läsning gav grönt.

```dunder
struct Mesh { vertices: []f32 }

fn rows(meshes: &[]Mesh) -> &[]Mesh from meshes { meshes }

fn main() -> i32 {
    meshes := [Mesh { vertices: [1.0] }]
    for mesh in rows(&meshes) { assert(mesh.vertices.len == 1) }
    assert(meshes[0].vertices[0] == 1.0)
    0
}
```

`dunder check minimal.ddr` går grönt. `dunder run minimal.ddr` avslutas med 139. `for mesh in &rows(&meshes)` kraschar också. `borrowed := rows(&meshes)` före `for mesh in borrowed` går grönt, liksom indexerad läsning från det namngivna lånet. Dunder bör bevara det returnerade lånets livstid och undvika att flytta eller frigöra element som ägs av den lånade arrayen när källan till loopen är ett anrop.

Samma fel återkom i Jonstorm med två nivåer av arrayer. Första bilden med
`for coil in show.ribbons()` ritades. Vid nästa simuleringstick läste
`wind_coil` den frigjorda inre arrayens längd och processen avslutades med
139. Provet som nu växlar mellan ritning och simulering täcker båda stegen.

**141. Literalargument typas fel i ett generiskt trait-anrop.** Dunder 1.0.0 på arm64-macOS ger `error[E9001]: mir_verify(generic<30=24>): Call arg 1 type mismatch (instantiated at call site)` och samma diagnostik för argument 3.

```dunder
trait Sample {
    fn take(&self, pixels: []u8, color: &[f32; 4], weight: f32) -> i32
}
struct Reader {}
impl Sample for Reader {
    fn take(&self, pixels: []u8, color: &[f32; 4], weight: f32) -> i32 {
        pixels.len + i32(color[0] + weight)
    }
}
fn generic<R: Sample>(reader: &R) -> i32 {
    color: [f32; 4] = [1.0, 0.0, 0.0, 1.0]
    reader.take([0, 255], &color, 1.0)
}
fn main() -> i32 { generic(&Reader {}) - 4 }
```

Samma anrop genom `reader: &Reader` ger utgång 0. Workaround för `R: Sample` är en lokal `pixels: []u8 = [0, 255]` och `f32(1.0)`. Dunder bör använda trait-signaturens förväntade argumenttyper när literaluttrycken sänks och testa att generiska och konkreta anrop ger samma värde.

**142. Ett instansierat generiskt anrop till en obefintlig metod kompilerar.** Dunder 1.0.0 på arm64-macOS ger ingen diagnostik. `dunder check` är grön och `dunder run` skriver `preview` med utgång 0. Byts parametern mot `device: &mut Preview` får den felaktiga raden `error[E2003]: unknown method 'cancel_frame' on type 'Preview'`. I fynd 97 fångade instansieringen det obefintliga metodnamnet. Här missar även instansieringen det.

```dunder
capability stdio

trait Drawing { fn name(&self) -> string }
struct Preview {}
impl Drawing for Preview {
    fn name(&self) -> string { "preview" }
}

fn act<B: Drawing>(device: &mut B) {
    _ := device.cancel_frame()
    print(device.name())
}

fn main() {
    mut device := Preview {}
    act(&mut device)
}
```

Även en variant där `act` returnerar `i32` direkt från `device.cancel_frame()` och `main` skriver det returnerade värdet passerar `check`. Den saknade metoden ger där ett odefinierat värde vid körning. Workaround är att kontrollera anropet mot en konkret typ och sedan använda ett metodnamn som deklarerats på traiten. Dunder bör stoppa sänkningen när metoduppslagningen på en instansierad typ misslyckas och testa både ett ignorerat och ett använt returvärde.

**143. Lokal adressutläsning tolkas som att ett lån exponeras.** Dunder 1.0.0 på arm64-macOS ger `error[E4005]: scoped borrow reaches a raw address (cannot pass scoped or temporary borrow to function or closure that exposes its raw address)` vid `teardown(&mut state)`. Diagnosen pekar på `addr(&handle)` i `flush`.

```dunder
capability unsafe
import std.ffi as ffi

@repr(C)
struct State { loader: ptr }

unsafe fn flush(state: &mut State) {
    handle := state.loader
    _ := load_i64(addr(&handle))
}

unsafe fn teardown(state: &mut State) -> ptr {
    flush(&mut state)
    state.loader
}

fn main() -> i32 {
    unsafe {
        mut raw := State { loader: ptr(0) }
        mut owner: u8 = 0
        state := ffi.from_ptr_mut<State>(addr(&mut raw)).as_mut(&mut owner).unwrap()
        _ := teardown(&mut state)
    }
    0
}
```

Workaround är att läsa `state.loader` före `teardown` och låta funktionen returnera `()`. Den varianten går grönt med `dunder run`. Låneanalysen bör spåra vilken pekare som härleds från lånet. `flush` läser adressen till en lokal kopia inom anropet, medan `teardown` returnerar pekarvärdet som redan fanns i fältet.

**144. Returanalysen antar att `while true` kan falla igenom.** Dunder 1.0.0 på arm64-macOS ger `error[E3002]: function can finish without returning a value` vid `value`, trots att loopkroppen alltid returnerar.

```dunder
fn value() -> i32 {
    while true { return 7 }
}

fn main() -> i32 { value() - 7 }
```

Ett avslutande `7` efter loopen ger utgång 0. Storms glyfpackning har ett explicit stoppvillkor och returnerar basstorlekens atlas efter loopen. Dunder bör använda det konstanta villkoret och loopens möjliga `break`-vägar när den bedömer om en returtyp kan falla igenom.

**145. En nåbar arm med ett nästlat enummönster underkänns när det första nyttolastfältet är en struct.** Dunder 1.0.0 på arm64-macOS ger `error[E3005]: unreachable match pattern: already covered by earlier patterns` vid `.Slider(_, .Edit)`. Den enda föregående armen matchar `Control.Text`.

```dunder
struct Value { n: i32 }
enum Mode { Plain, Edit }
enum Control { Slider(Value, Mode), Text(string, i32) }
fn ready(c: Control) -> bool {
    match c {
        .Text(_, _) => true,
        .Slider(_, .Edit) => true,
        _ => false,
    }
}
fn main() { assert(ready(.Slider(Value { n: 0 }, .Edit))) }
```

Programmet körs med utgång 0 när de två sista armarna ersätts med
`.Slider(_, mode) => match mode { .Edit => true, .Plain => false },`.
Storm prövar på motsvarande sätt reglagets presentationsläge efter den
yttre matchningen. Kompilatorn bör först kontrollera den yttre varianten
och därefter beräkna mönstertäckningen för dess egna fält.

**146. Två flyttar ur lånade strängar markeras som samma hela arrayliteral.** I mätprogrammet för Nattpost byggdes argumentlistor från lånade strängparametrar. Dunder 1.0.0 på macOS arm64 och Linux x86-64 gav två identiska `error[E4003]: cannot move out of a borrowed value` på rad 1, kolumn 60. Båda markeringarna täcker hela `[compiler, "-o", output]`, så utvecklaren får gissa vilka av de tre elementen diagnostiken gäller. Minimal reproduktion med `dunder check`:

```ddr
fn options(compiler: string, output: string) -> []string { [compiler, "-o", output] }
fn main() { _ := options("dunder", "app") }
```

Byt till `[compiler.clone(), "-o", output.clone()]` när hjälpfunktionen ska låna parametrarna och ändå returnera en ägd lista. Det kontrollerades på båda plattformarna. Markera den enskilda operanden och namnge värdet i respektive E4003.

Dunder pekar nu ut uttrycken `compiler` och `output` var för sig och behåller råden om ägarskap. Regressionstestet kontrollerar även markeringen av ett flyttat indexerat element. [Kompilatorändring och regressionstest](https://github.com/Mik-pe/dunder/commit/75d862ab213fc693dbe68fa05885f906204eb654)

**147. Uppslag med en lånad sträng i en strängtabell behåller en temporär allokering per anrop.** Följande program slår upp samma nyckel genom en vy i en längre sträng. Vid en miljon lyckade uppslag med Dunder från `24d93e2` ökade processens minnesanvändning trots att såväl tabellen som resultatet var oförändrade.

```dunder
import std.map

fn main() {
    mut routes := map.Map<string, i32>::new()
    routes.put("kaj", 1)
    text := "en kaj här"
    key := &text[3..6]
    mut sum := 0
    for _ in 0..1000000 { sum += routes.get(key).unwrap() }
    assert(sum == 1000000)
}
```

I provet med Nattposts 55 scen-id:n gav båda varianterna kontrollsumman 26 999 940. På x86-64 Linux var högsta resident minne enligt processens `VmHWM` 62 844 KiB med vyer och 348 KiB med ägda nycklar. Ett sätt att undvika läckan med den äldre kompilatorn är att skapa en ägd nyckel en gång före loopen med `key.clone()` och använda den för uppslagen.

Dunders typade mellanrepresentation gör nu strängkonverteringen synlig för ägarskapshanteringen. Den tillfälliga nyckeln frigörs efter uppslaget. Med samma indata gav båda körningarna 348 KiB på Linux och omkring 1,8 MiB på macOS. Uppslag med en vy gör fortfarande en konvertering. [Kompilatorändring och regressionstest](https://github.com/Mik-pe/dunder/commit/e59b57aa4a14e9e665f39eed583ec107c66a7b7a)

**148. Ett indexerat tabellvärde gick inte att låna med den livslängd som standardbiblioteket utlovar.** En hjälpfunktion för att läsa en post ur en tabell underkändes med E4003, `temporary value does not live long enough; still borrowed when exiting scope` och `cannot return borrow of local value`, med Dunder från `75d862a`.

```dunder
struct Entry { label: string, ordinal: i64 }

fn selected(table: &Map<i32, Entry>, index: i32) -> &Entry from table {
    table.value_at(index)
}
```

Med en känd nyckel kan en äldre kompilator använda `table.at(key)`. Standardbiblioteket anger `&V from self` även för uppslag med index. Kompilatorn använder nu det befintliga läslånet från tabellen på alla mål. Ett positivt test returnerar både en post och ett heltal genom en generisk hjälpfunktion. Ett diagnostiktest kontrollerar att tabellen inte får ändras så länge lånet används.

Samma fel påverkade kompilatorns egen läsning av paketinnehåll. Vid verifieringen på x86-64 Linux avbröts ett normalt manifestbygge i sviten `test-strings-and-embed`. Med rättningen gick hela den självbyggda kompilatorns svit igenom på både Mikparchy och M5, inklusive manifestbygget och provkörningen av den färdiga binären. [Kompilatorändring och regressionstest](https://github.com/Mik-pe/dunder/commit/4c219c231e671237982a7010f94b30d582ac69fc)

**149. En muterbar callback med två oberoende lån rapporterar att den ändrar sin lästa mottagare.** Dunder 1.0.0 ger E4003, `cannot mutate the source of a stored borrow ('self') while it is borrowed`, vid callbacken nedan. Både metoden och callbacken läser scenen. Det enda skrivlånet gäller den lokala variabeln `result`. Samma diagnos uppstår för arm64-macos och x86_64-linux.

```dunder
struct Indices { first: i32 }

impl Indices {
    fn visit(&self, f: &mut FnMut(i32) -> i32) -> i32 { f(self.first) }
}

struct Scene { indices: Indices, ids: []i32 }

impl Scene {
    fn pick(&self) -> i32 {
        mut result := 0
        self.indices.visit(fn[&self, &mut result](i: i32) -> i32 {
            result = self.ids[i]
            result
        })
    }
}
```

I Storm tar strålfrågans hjälpfunktion emot trädet och kropparnas tabeller genom separata läslån. Med den uppdelningen accepterar kompilatorn callbacken på båda målen. Kontrollera varje infångat värdes lånetyp när ett `FnMut` anropas så att en skrivning till ett lokalt resultat kan kombineras med samtidiga läsningar av mottagaren.

**150. En härledd enumjämförelse i en generisk funktion kan rapportera lika varianter under `dunder test`.** Dunder 1.0.0 på arm64-macos skriver `true` och `FAIL main.ddr::distinct_action (exit 104)` för modulerna nedan. `dunder check` går igenom, och `dunder run` skriver `false` och avslutas med status 0.

`controls.ddr`

```dunder
@derive(Eq)
pub enum Action { Forward = 0, Left = 1 }

fn same<T: Eq>(left: T, right: T) -> bool { left == right }

pub fn compares_equal() -> bool { same(Action.Forward, Action.Left) }
```

`main.ddr`

```dunder
capability stdio
import .controls

@test fn distinct_action() {
    equal := controls.compares_equal()
    print(equal.str())
    assert(!equal)
}

fn main() -> i32 { distinct_action(); 0 }
```

Storm indexerar bindningar med spelhandlingens enumvärde. Den tidigare tabellen slog ihop olika handlingars knappmasker när den använde generisk jämförelse. Lägg till ett kompilatortest med en separat modul vars härledda `Eq` endast används genom en generisk funktion, och kontrollera att testbinären jämför diskriminanterna.

**151. Fasta index i en lånad array blir separata adressberäkningar.**
Dunder 1.0.0 gav åtta teckenutvidgningar med `movslq` och åtta skalade
`lea` för de åtta läsningarna i den här skalärprodukten på x86-64.
Indexen är kända vid kompilering. Kör ett vanligt `dunder build` med
rader hämtade från körningens indata så att anropet behövs.

```dunder
fn project(a: &[f64; 4], b: &[f64; 4], start: f64) -> f64 {
    start + a[0] * b[0] + a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
}
```

Med fyra namngivna fält krympte funktionen från 380 till 297 byte på
x86-64 och från 236 till 204 byte på ARM64. Arrayens matematiska form
passar kontaktlösaren. Låt kodgeneratorn vika de kända förskjutningarna
i minnesinstruktionerna och bevara gränskontroller för dynamiska index. Den
ändringen landade i [Dunders adressvikning](https://github.com/Mik-pe/dunder/commit/8594673).

**152. Skalär flyttalsaritmetik tar en omväg via två tillfälliga XMM-register.**
Samma funktion på x86-64 gav 24 registerflyttar kring fyra multiplikationer
och fyra additioner i standardbygget. Även varianten med namngivna fält
gav flyttarna. I ARM64-bygget arbetade aritmetiken direkt i de tilldelade
registren. En omskrivning av uttrycket i Storm löser bara adressdelen i
fynd 151. Låt x86-backenden använda den högra operanden på plats och skriva
direkt till resultatregistret när operandernas livslängd medger det.

Med båda rättningarna minskade arrayversionen från 96 till 42 maskininstruktioner
på x86-64 och från 59 till 47 på ARM64. På x86-64 försvann samtliga 24
registerflyttar kring aritmetiken. Jämförelsen gäller hela funktionen,
inklusive prolog och retur, i ordinarie optimerade byggen.
[Dunders registerval och bitprov](https://github.com/Mik-pe/dunder/commit/380f5f1)

**153. En explicit generisk funktionsreferens kan få adress noll.**
Med Dunder 1.0.0 på arm64-macOS går typkontrollen igenom, men det
indirekta anropet avslutar processen med SIGSEGV. På Android drabbades
callbacken som skulle frigöra spelet när operativsystemet stängde ytan.

```dunder
struct Hooks { call: fn() -> i32 }
fn width<T>() -> i32 { i32(size_of(T)) }
fn run<T>() -> i32 {
    hooks := Hooks { call: width<T> }
    hooks.call()
}
fn main() -> i32 { assert(run<i64>() == 8); 0 }
```

En konkret wrapper för varje typ går runt felet. Kompilatorn behöver
behålla de uttryckliga typargumenten genom specialiseringen även när
parametrarna saknas i funktionspekarens signatur.
[Rättningen i Dunder](https://github.com/Mik-pe/dunder/commit/ef522ba)

**154. Skrivning genom en typad pekare kan tappa andra elementet i en array.**
På ARM64 tog plattformsbiblioteket emot en nollpekare i andra fältet av
Storms array med två namn. Samma skrivning på macOS går att prova utan GPU.

```dunder
capability unsafe
import std.ffi
fn main() -> i32 {
    unsafe {
        mut names: [ptr; 2] = [ptr(0), ptr(0)]
        ffi.from_ptr_mut<[ptr; 2]>(addr(&mut names[0])).write([ptr(1), ptr(2)])
        assert(names[0] == ptr(1) && names[1] == ptr(2))
    }
    0
}
```

Två separata skalära skrivningar ger rätt värden. En typad
aggregatskrivning måste överföra hela värdet enligt måltypens layout.
[Rättningen i Dunder](https://github.com/Mik-pe/dunder/commit/e627043)

**155. Formateraren faller på en C-strängliteral.** Dunder 1.0.0 godkänner
filen nedan med `dunder check`, medan `dunder fmt --check` avslutas med
`internal formatter verification failed on repro.ddr`.

```dunder
fn main() -> i32 {
    _ := c"test"
    0
}
```

UIKit-bindningarna formaterades för hand. Formaterarens lexer behöver
behandla prefixet och strängen i `c"…"` som en token.

**156. En tilldelning mellan heltalsarrayer når verifieraren med olika elementtyper.**
När solmasken för ljusprober byggdes underkände `dunder check main.ddr`
filen nedan på arm64-macOS med Dunder 1.0.0. Diagnosen vid `mask.words = visible`
var `error[E9001]: mir_verify(refresh): Assign type mismatch: place 27 != rvalue 126`.

```dunder
const WORDS: i32 = 8
struct Mask { words: [u32; WORDS] }

fn refresh(mask: &mut Mask) {
    mut visible := [0; WORDS]
    visible[0] = visible[0].bit_or(u32(1))
    mask.words = visible
}

fn main() -> i32 {
    mut mask := Mask { words: [0; WORDS] }
    refresh(&mut mask)
    i32(mask.words[0])
}
```

`mut visible: [u32; WORDS] = [0; WORDS]` gör att samma fil passerar
typkontrollen. Kontrollera elementtyperna vid arraytilldelningen före
kodgenerering så att en kvarstående typmismatch ger E3001 vid tilldelningen.

**157. Skilda muterbara fält i en lånad enumvariant får samma låneplats.**
Dunder 1.0.0 ger `E4003: mutable arguments must not alias another borrow
in the same call` för raden med `.Some(p)` i detta minimala exempel.

```dunder
struct Counter { value: i32 }
impl Counter { fn add(&mut self, other: &mut i32) { self.value += other; other = 0 } }
struct Pair { counter: Counter, pending: i32 }
pub fn flush(pair: &mut Option<Pair>) {
    match &mut pair { .Some(p) => p.counter.add(&mut p.pending), .None => {} }
}
```

En metod på `Pair` kan göra samma anrop med `self.counter` och `self.pending`.
Signal Leap använder en sådan metod för ljudbanken och enheten.
Lånekontrollen bör bevara projektionen till respektive fält även när ägaren
kommer från mönsterbindningen.

**158. `Map.insert(nyckel, värde)` accepteras men lagrar inte värdet för uppslag.**
Med Dunder 1.0.0 på arm64-macOS skrev följande program `1` följt av `0`.
Vid kontroll av Signal Leaps partitur fick därför alla tre fotsteg variant 1.

```dunder
import std.map
fn main() -> i32 {
    mut m := map.Map<string, i32>::new()
    m.insert("step", 8)
    print(m.len().str())
    print(m.get("step").unwrap_or(0).str())
    0
}
```

`m.put("step", 8)` ger det väntade uppslaget. Storm tilldelar nu varje
ljud sitt variantnummer när partituret läses, så att JSON och uppspelning
använder samma nummer. Typkontrollen bör avvisa `insert` med två argument
på en map eller ge metoden dokumenterad betydelse med uppslag av värdet.

**159. En repetitionsliteral som argument till en dynamisk array får längden ett.**
I Dunder 1.1.0 på arm64-macOS skriver följande program `1`. I Studios
test av ett skinnat objekt fick scenen en enda ledvikt för fyra hörn.

```dunder
capability stdio
struct Item { x: i32 }
fn report(values: []Item) { print(values.len.str()) }
fn main() -> i32 { item := Item { x: 7 }; report([item; 4]); 0 }
```

Fyra uttryckliga element, `[item, item, item, item]`, ger rätt längd.
Kompilatorn bör bevara repetitionsantalet vid konverteringen eller ge
ett typfel om den fasta arrayen behöver konverteras uttryckligen.
