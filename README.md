<p align="center"><img src="web/icon.svg" width="96" alt="Flamingo icon"></p>
<h1 align="center">Flamingo</h1>
<p align="center"><b>The unofficial map for GTA VI.</b><br>Every place, robbery, mission and collectible set in Leonida, searchable.</p>
<p align="center">
<a href="https://github.com/nulljosh/flamingo/actions/workflows/tests.yml"><img src="https://github.com/nulljosh/flamingo/actions/workflows/tests.yml/badge.svg?branch=main" alt="Tests"></a>
<a href="https://flamingo.jaybulb.com"><img src="https://img.shields.io/badge/open-the%20map-ff2d55?style=flat-square" alt="Open the map"></a>
<a href="https://github.com/nulljosh/flamingo/releases/latest"><img src="https://img.shields.io/github/v/release/nulljosh/flamingo?style=flat-square&logo=github&label=release&color=0a84ff" alt="Latest release"></a>
</p>

<p align="center"><img src="web/img/phone-vicecity-light.png" width="220" alt="Vice City, zoomed in"> <img src="web/img/phone-hundred-light.png" width="220" alt="Your 100%, with a plan for the time you have"> <img src="web/img/phone-mission-light.png" width="220" alt="A mission sent by a friend"></p>

- **Map.** Six regions and 118 pins, from the Keys to Mount Kalaga.
- **Shops.** 1,139 of them in 22 kinds, and the closest gas, guns, spray and cash from any pin.
- **Things to do.** 1,564 of them: races, hideouts, fishing, sunken treasure, safes, rare cars and random encounters.
- **Robberies.** All 35 shops, with ticks, tips and safe codes.
- **Progress.** Tick off places, missions and 763 collectibles on the map, plan a route. It stays on your device unless you sign in to sync.
- **Your 100%.** The game's own checklist filled in from your ticks, and a plan for the hour you've got.
- **Together.** Send a friend a mission or a whole run as a link. Nothing is stored on a server.
- **In Spanish too.** The whole map, following your device or switched in Settings.
- **For everyone.** Works from a keyboard and a screen reader, with black and white pins if colours are hard to tell apart.
- **No spoilers.** Mission names and easter eggs stay hidden until you turn them on.

It runs in the browser on any phone or computer. The [Mac app](https://github.com/nulljosh/flamingo/releases/latest/download/Flamingo.dmg) is a free download (macOS 13 or later). The iPhone and iPad app is free on the [App Store](https://apps.apple.com/app/id6839451677), with a Home Screen widget. Both are built from `apple/`.

<p align="center"><img src="docs/architecture.svg" width="400" alt="How Flamingo is built: open map data goes through one script into the data files every app uses"> <img src="docs/timeline.svg" width="400" alt="Every big release so far, from 1.0 to 10.0"></p>

## Develop
```
python3 -m http.server 8790 -d web    # then open localhost:8790/app/
node scripts/build-data.mjs           # rebuild the map data
node scripts/pictures.mjs              # redraw the two pictures above
node --test tests/*.test.mjs          # unit and data tests
node tests/qa.mjs                     # the app in headless Chrome
node tests/missions.mjs               # sending missions and runs
node tests/planner.mjs                # the 100% checklist and planner
scripts/mac-shots.sh <app> <folder>   # pictures of every Mac screen
scripts/release-mac.sh                # a signed, notarized Flamingo.dmg
```

What's next is in [the roadmap](docs/roadmap.md). Found a wrong pin? Email [info@jaybulb.com](mailto:info@jaybulb.com?subject=Flamingo).

## Credits
Map shapes and many pin positions: GTA VI Map Tiles and Landmarks Data (CC BY 4.0), [map.gtadb.org](https://map.gtadb.org), traced, simplified and regrouped into six regions. Pins are approximate.

Collectible, shop and activity positions: [GTAVIMap](https://jeanropke.github.io/GTAVIMap/), reused under its terms, subject to the rights of the game's owners.

Not affiliated with or endorsed by Rockstar Games or Take-Two Interactive. Grand Theft Auto is a trademark of Take-Two Interactive.

Apache 2.0. The Inter font is under the OFL.
