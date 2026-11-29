# storm-mcp

Paketet kör MCP över stdio och har inga motorberoenden. Värden äger
verktygskatalog, tillstånd och anrop. Hantera resultatet från
`mcp.new(name, catalog, instructions)` innan du startar servern.
Katalogfel ger `.Err` med felplats eller sökväg till fältet.

Katalogen är ett JSON-objekt med en `tools`-array och valfri `_meta`.
Varje verktyg ska ha ett unikt, skiftlägeskänsligt `name` och ett
`inputSchema` med `"type": "object"`. Namn får innehålla 1–128 ASCII-tecken
från bokstäver, siffror, understreck, bindestreck och punkt. Verktyg kan även
ha `title`, `description`, `annotations` och `_meta`.
[MCP:s verktygsspecifikation](https://modelcontextprotocol.io/specification/2025-11-25/server/tools)

Argumentvalideringen stöder följande delmängd av JSON Schema 2020-12.

| Gäller | Nycklar |
| --- | --- |
| Alla värden | `type` med ett typnamn, `enum`, `not` |
| Objekt | `properties`, `required`, `additionalProperties` |
| Arrayer | `items`, `minItems`, `maxItems` |
| Strängar | `minLength`, `maxLength` |
| Tal | `minimum`, `maximum`, `exclusiveMinimum`, `exclusiveMaximum` |

Delscheman kan vara objektscheman eller booleanska scheman. Objekt
tillåter ytterligare fält som standard. Stränglängd räknas i Unicode-kodpunkter.
Heltal måste kunna läsas med Dunders signerade eller osignerade 64-bitars
JSON-heltalsläsare. Numeriska gränser använder ändliga `f64`-värden.

Scheman får även innehålla `$schema` för 2020-12 samt metadatafälten
`title`, `description`, `$comment`, `default`, `examples`, `deprecated`,
`readOnly` och `writeOnly`. Metadata vidarebefordras utan att påverka
argumentvalideringen. Kataloger med andra schemanycklar, till exempel
`pattern`, `anyOf` eller `$ref`, avvisas vid start.
