# Architecture

Flamingo is an unofficial map for GTA VI: places, shops, robberies, missions and collectibles, with progress tracking. The web app is plain JavaScript with no framework, and the iPhone, iPad and Mac apps are SwiftUI. All of them read the same data files, built by one script.

## How it runs

- Web: `web/index.html` is the landing page and `web/app/` is the map. The map is drawn as SVG with the pins as HTML, so pins stay one size at any zoom. A service worker keeps it working offline.
- iPhone and iPad: tabs, a sheet for search and details, and a Home Screen widget.
- Mac: a sidebar, the map and a panel of cards, sharing most of the iPhone code.

## Data

`scripts/build-data.mjs` builds `web/data/leonida.json` from the research sources and the positions under `scripts/geo/`. The apps bundle the same JSON files. Ids that have shipped are never renamed, because saved progress refers to them, and a test enforces it.

Positions and shapes come from GTADB map tiles and GTAVIMap, credited in the README.

## Files

| File | What it does |
|---|---|
| `web/app/app.js` | The web map, pins, search sheet and settings |
| `web/app/search.js`, `route.js`, `hundred.js`, `story.js` | Search ranking, route order, completion list and story place |
| `web/app/share.js` | Links that carry a mission or a run |
| `web/app/sync.js`, `spark.js` | Merging progress and the account client |
| `apple/Flamingo/Model.swift`, `Store.swift` | Map data and saved progress |
| `apple/Flamingo/MapView.swift`, `Sheets.swift` | The map and its cards |
| `apple/Flamingo/Search.swift`, `Route.swift`, `Hundred.swift`, `Share.swift` | Swift ports of the web logic |
| `apple/Mac/`, `apple/Widget/` | The Mac layout and the widget |
| `scripts/import-items.mjs`, `import-spots.mjs`, `trace-coast.py`, `trace-streets.py` | Gather positions and draw the coast and streets |
| `scripts/icons.mjs`, `es.mjs` | The icons and the Spanish words |
| `tests/` | Data, logic and browser tests |

## Where data lives

Progress stays on the device. If you sign in, it is also kept as one row per account through api.jaybulb.com, and the first link merges both sides so nothing is lost. A shared mission or run lives entirely in its link.

## Build and test

Serve `web/` with any static server, and run `xcodegen` in `apple/` for the apps. `tests.yml` runs the unit tests, checks that the data and icons match their scripts, and drives the app in Chrome. `apps.yml` builds and walks the iPhone and Mac apps.

## Deploy

`wrangler.toml` publishes `web/` as static assets on Cloudflare for flamingo.jaybulb.com. `scripts/release-mac.sh` makes the signed Mac download, and `appstore-ios.sh` and `appstore-mac.sh` prepare the store uploads.
