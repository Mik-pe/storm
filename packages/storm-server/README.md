# Storm Server

Fleragents- och realtidsserver för Storm, byggd ovanpå `storm`, `storm-model`,
`storm-mcp` och `storm-gfx` utan direkta backend-beroenden. Servern håller en
gemensam arbetsyta i minnet med flera scendokument, 3D-modeller, kooperativa
TTL-lås, optimistisk samtidighetskontroll med trefaldig fältsammanslagning,
rumsliga förfrågningar, isolerade 60 Hz-fysiksandlådor och varm
offscreen-rendering — allt nåbart över lokal loopback-TCP NDJSON med
bearer-token-autentisering, CLI (`--serve` / `--ctl`), MCP (`--server-mcp`) och
livesynkroniserad Studio (`--server`).

## Arkitektur och transport

`storm-server` körs som en egen process (`./build/storm --serve`) som lyssnar på
`127.0.0.1` (efemär port eller `--port N`). Vid start:

1. Reserverar servern ett rådgivande POSIX `flock`-lås (`LOCK_EX | LOCK_NB`) på
   `<endpoint>.lock` så att två instanser inte kan krocka på samma slutpunkt.
2. Genererar den en 64-teckens hex-token från `std.random.bytes(32)` och
   skriver slutpunktsfilen (`format: "storm-server-1"`) atomärt med privata
   filrättigheter (`0600`).
3. Accepterar NDJSON-anrop per rad där varje begäran kontrolleras mot token med
   konstanttidsjämförelse innan arbetsytan anropas.

Standardplats för slutpunkten är `<projektrot>/.storm/server.json` (hittas
automatiskt uppåt från arbetskatalogen via `storm.toml`, `.storm/server.json`
eller `dunder.toml`), alternativt `STORM_SERVER`, `$XDG_RUNTIME_DIR/storm-server.json`,
`$TMPDIR/storm-server.json` eller valfri fil med `--endpoint FIL`.

## Projektmanifest (`storm.toml`)

Lägg ett `storm.toml` i projektroten så laddar `--serve` automatiskt scener,
modeller och spelkontrakt vid start (utan extra JSON):

```toml
name = "mitt-spel"
default_doc = "main"

[scenes]
main = "scenes/main.storm.json"

[models]
hero = "assets/hero.glb"

[contract]
name = "mitt-spel"
allow_unknown_roles = false
require_valid_colliders = true

[roles.spawn]
description = "Spelarens startpunkt"
min_count = 1
max_count = 1

[roles.goal]
description = "Målzon med kollisionsform"
min_count = 1
require_collider = true
allowed_shapes = ["box", "sphere"]
```

## Snabbstart: CLI och MCP

Bygg programmet och starta servern i projektroten:

```sh
dunder build -o build/storm
./build/storm --serve
```

### Direkt styrning via CLI (`--ctl` och `--ctl-json`)

I en annan terminal kan agenter och skript sätta `STORM_ACTOR` och köra rena
`nyckel=värde`-argument utan onödig JSON:

```sh
export STORM_ACTOR=level-agent

# Kompakt lägesöversikt i klartext (projekt, scener, kontrakt, lås, senaste händelser)
./build/storm --ctl brief

# Lista kommandon och exempel i klartext (eller JSON-katalog med --ctl-json '{"method":"describe"}')
./build/storm --ctl describe

# Ta lås, fråga scenen och rendera översiktsbild med nyckel=värde
./build/storm --ctl lease.acquire scope=domain:geometry ttlMs=60000
./build/storm --ctl spatial.query role=goal hasCollider=true
./build/storm --ctl scene.render view=overview_2x2 debugColliders=true savePath=/tmp/vy.png

# Atomära flerstegsbatchar (JSON när nästlade listor behövs)
./build/storm --ctl scene.batch '{"operations":[{"op":"create","name":"Ny kub","shape":"cube","position":[0,1,0]}]}'

# Fullständig kuvert-JSON in och ut (för skript)
./build/storm --ctl-json '{"method":"events.poll","params":{"since":0}}'
```

Alla krock- och låsfel returnerar även en handlingsbar `hint` i `details` (samt
tillåtna roller vid okända roller i `contract.validate`). Skapa ett nytt
agentredo spelprojekt direkt med `dunder run tools/new-game.ddr -- <namn> <katalog>`.

### Som MCP-server (`storm-server`)

[`.mcp.json`](../../.mcp.json) registrerar `"storm-server"` med
`./build/storm --server-mcp`. MCP-bryggan översätter JSON-RPC över stdio till
TCP-anrop mot den körande servern och returnerar `scene_render` och
`sandbox_render` direkt som både JSON-metadata och PNG-bild.

## Fleragentsflödet

Flera specialiserade aktörer och människan kan arbeta parallellt mot samma
`storm-server`:

1. **Banbyggare (`level-agent`)** — tar ett delträdslås
   (`lease.acquire` med `subtree:<id>` eller `domain:geometry`), lägger ut
   geometri och plattformar med `scene.batch` (`ifRevision` + automatisk
   fältsammanslagning) och placerar `.glb`-tillgångar med `import_glb`.
2. **Spelregelsagent (`logic-agent`)** — tar ett domänlås
   (`domain:roles` / `domain:colliders`), sätter roller och lokala
   kollisionsformer, definierar scenens regler med `contract.set` och verifierar
   att alla obligatoriska roller och kollisionskroppar stämmer med
   `contract.validate`.
3. **3D-modellagent (`model-agent`)** — arbetar med värdägda `.glb`-modeller
   direkt i samma server (`model.open`, `model.use`, `model.call` med alla
   `storm-model`-verktyg) och importerar färdiga modeller i scenen.
4. **QA-agent (`qa-agent`)** — använder rumsliga förfrågningar
   (`spatial.raycast`, `spatial.sightline`, `spatial.overlaps`,
   `spatial.query`), kör fysikprov i isolerade 60 Hz-sandlådor (`sandbox.create`,
   `sandbox.step`, `sandbox.assert`) och granskar visuellt med `scene.render`
   och `sandbox.render` (inklusive `overview_2x2`, `debugColliders`,
   `debugAxes` och `highlightIds`).
5. **Människan i Storm Studio (`--server`)** — ansluter GUI:t direkt till
   servern:

   ```sh
   ./build/storm --server /tmp/storm.json --server-doc default
   ```

   Studio hämtar scenen via `scene.export_json`, hydrerar texturer och geometri
   utan att tappa kameravinkel, paneler, sökfråga eller urval (matchat på
   stabilt nod-ID eller namn), och skickar lokala ändringar tillbaka via
   `scene.import_json` som aktör `"studio"` när dragning eller reglage avslutats.

## Samtidighetskontroll, lås och historik

- **Optimistisk samtidighetskontroll (`ifRevision`)**: Om två aktörer redigerar
  olika fält eller olika noder sedan `ifRevision` slås ändringarna samman
  automatiskt på fältnivå och svaret anger `mergedFromRevision`. Vid verklig
  krock på samma fält eller en raderad nod avbryts batchen atomärt med
  `code: "conflict"` och fältspecifika `details`.
- **Kooperativa TTL-lås (`lease.*`)**: Stöder omfången `*`, `node:<id>`,
  `subtree:<id>` och `domain:geometry|material|roles|colliders`. Försök att
  mutera ett låst omfång utan rätt aktör avvisas före ändring med
  `code: "lease_held"`. Lås förnyas med `lease.renew` och löper automatiskt ut
  efter `ttlMs`.
- **Aktörsspecifik ångring/omgörning**: `scene.undo` och `scene.redo` rullar
  bara tillbaka den egna aktörens senaste batch så länge inga senare ändringar
  av andra aktörer överlappar (kan överstyras med `force: true`).
- **Namngivna ögonblicksbilder**: `snapshot.create`, `snapshot.list` och
  `snapshot.restore` sparar och återställer namngivna scenlägen.
- **Händelselogg**: En monoton ringbuffert (2 048 poster) nås via
  `events.poll` med `since`, `doc`, `excludeActor` och `limit`.

## Rumsliga förfrågningar, kontrakt, sandlådor och rendering

- **Kontrakt (`contract.*`)**: Definierar `requireValidColliders`,
  `allowUnknownRoles`, `allowedRoles` samt `minCount`, `maxCount`,
  `requireCollider` och `allowedShapes` per roll. `contract.validate` provar
  även faktiska världstransformer genom `storm.scene.collision.static_body`
  (t.ex. upptäcks skjuvade eller olikformigt skalade sfärer).
- **Rumsliga förfrågningar (`spatial.*`)**:
  - `spatial.bounds`: världslåda (AABB) för en nod (med barn) eller hela scenen.
  - `spatial.query`: filtrera på delsträng i namn, roll, kollisionsform,
    primitiv form, förälder, omslutande låda (`inBox`) eller närhet (`near`).
  - `spatial.raycast` & `spatial.sightline`: strålträffar mot triangelgeometri
    (Möller–Trumbore med världsmatriser), kollisionsformer eller bådadera.
  - `spatial.overlaps`: överlappningsprov mot sfär-/lådsond, befintlig nod
    eller alla kolliderande par i scenen (`allPairs: true`).
- **Fysiksandlådor (`sandbox.*`)**: Klonar en scen till en isolerad
  `storm.physics.world.World` i 60 Hz med dynamiska aktörer (`box` / `sphere`),
  styrinput (`move`, `impulse`, `jumpSpeed`), periodisk spårning (`traceEvery`)
  och deklarativa påståenden (`actorNear`, `actorAboveY`, `actorBelowY`,
  `touchedRole`, `neverTouchedRole`, `actorResting`, `actorCount`).
- **Offscreen-rendering (`scene.render`, `sandbox.render`)**: Återanvänder en
  varm `gfx.Backend`-enhet (`SceneRenderer<B>`), stöder vyerna `three_quarter`,
  `front`, `back`, `left`, `right`, `top`, `custom` (`eye`/`at`/`fov`),
  `authored` och `overview_2x2`, samt `debugColliders`, `debugAxes`,
  `highlightIds` och valfri `savePath`.

## Lokal Studio-session (`--editor-session`)

När Studio körs fristående med `--editor-session FIL` binder editorn samma
loopback-TCP-transport (`transport.ServerSocket`) utan mellanliggande
filbrevlåda. `--editor-mcp` och `--editor-command` ansluter direkt över TCP till
den öppna Studio-instansen.
