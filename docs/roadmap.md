# Roadmap

Older finished work: [roadmap-done.md](roadmap-done.md)

## Gap matrix (from /mobbin, 2026-11-24)
Compared against App Store screens of MapGenie (Crimson Desert, Elden Ring), Interactive Map for GTA 5, Companion for Fortnite, Apple Maps, Google Maps, AllTrails, Citymapper and Mapstr. Ordered by what players touch every session. Each row is one minor version, on web and iOS together.

| # | Gap | Who has it | Size | Version | Status |
|---|-----|------------|------|---------|--------|
| G1 | Layers panel on the map: every category with its count, a found bar, Show all / Hide all | MapGenie, GTA 5 map | M | 1.2.0 | done |
| G2 | Search results on the map: matches stay as lettered pins, "Show on map" folds the sheet down | GTA 5 map, Apple Maps, Google Maps | M | 1.3.0 | done |
| G3 | My pins: long-press to drop your own pin with a note; star places as favourites | MapGenie notes, Mapstr, GTA 5 map favourites | M | 1.4.0 | done |
| G4 | Recents: last searches and places you opened, on the empty search | Apple Maps, Google Maps | S | 1.5.0 | done |
| G5 | Progress per category in the Story tab, beside missions and collectibles | Elden Ring map tracker, GTA 5 map | S | 1.6.0 | done |
| G6 | First-run hints: tap a region, long-press to pin, where Story lives | Mapstr, Apple Maps | S | 1.7.0 | done |

Skipped on purpose: photos and quest walkthroughs (no rights to the art, no verified step data), satellite tiles (Rockstar's imagery), accounts, social and paywalls.

Also fixed in 1.3.0: hidden pins were still drawn on the web, because `.pin { display: grid }` overrode the `hidden` attribute. QA now checks what is drawn, not the attribute.

## 1.4.0 (2026-11-24)
- Accounts on the web: email sign-up, sign in, reset, sign out and delete, from Settings. Progress (visited, missions, collectibles, save %) syncs through api.jaybulb.com's `flamingo_progress` table, which is owner-only. The first link merges, and after that the newer side wins (`web/app/sync.js`, tested). Checked end to end against a local API by `tests/account.mjs`.
- GTA VI colours: Vice pink `#ff3d8b`, sunset `#ff8a3d → #ff3d8b`, sea teal `#14b8c4`, and teal-tinted water. No violet.
- New icon: a white pin over a striped sunset and teal water.
- Next: accounts in the iOS app (same table, URLSession), then G3 to G6.

## 1.5.0 and 1.6.0 (2026-11-24)
- iOS accounts: the same email sign-in and `flamingo_progress` sync as the web, with the session in the Keychain. Checked against a local API: the phone's visits reached the account row.
- G4: recents, the last 6 searches and places, on the empty search.
- G5: progress for each category in the Story tab.
- G6: a first-run card with three hints.
- G3: long-press the map to drop your own pin (name and note), and save places with a star. Both sync (new `fav` and `pins` columns).
- The iOS dock stays centred on every tab.

## 2.0.0 (2026-11-24)
- Gap matrix done (G1 to G6). An Apple pass over every screen: every control is 48 pt and a capsule, one set of radii (cards 28, lists 20, controls round), rows padded 12 by 16, thinner glass (blur 30), a 4 pt focus ring in the accent at 30%, a 34/40 large title at −2.2%.
- iPad checked in the simulator (inspector column).

## 2.0.x (2026-11-24 to 27)
- 14 more sourced pins: Key Lento (the Rusty Anchor, Wonder Whale, police), Port Gellhorn station and trailer signage, Grassrivers airboats and the Hamlet water tower. 104 places, 101 pinned.
- App Store listing drafted in `metadata/` (Flamingo Map, ASC 6839451677). Landing FAQ.
- iPad: the dock centres in the map column while the inspector is open.

## 3.0.0 (2026-11-27): the real map
- The coastline, islands, lakes and region borders are now traced from the GTADB map tiles (CC BY 4.0) by `scripts/trace-coast.py`, replacing the hand-drawn shapes. The Keys are real islands now, not ellipses.
- Pins: 41 placed from GTADB landmark positions (33 by name, 8 by town), 53 moved by a local warp from those anchors and kept on land inside their region. The interstate lines are gone until roads are traced.
- Towns (built-up areas and street grids) come from the data, not the renderers. Credits in Settings, on the landing page and in the README.

## 3.1.0 and 3.2.0 (2026-11-27)
- 3.1: 21 more pins matched to GTADB positions (neighbourhoods such as Downtown, Southside and Washington Beach by the middle of their landmarks; Brian's marina, the state prison, Allied Crystal, NINE1NINE and others by name). 62 of 94 pins are now sourced positions; 32 are still estimated. A data test checks unique ids and that every pin is on land and inside its region.
- 3.2: real streets. 1,585 street lines traced from the GTADB tiles replace the drawn street grids; they fade in once you zoom past the overview, on web and iOS.

## 4.0.0 (2026-11-27): plan your run
- "Plan a route" on every region card: the shortest open path through the unvisited places you can see (nearest neighbour from every start, then 2-opt; `web/app/route.js`, tested, with a Swift twin in `Route.swift`). Numbered pins joined by a dotted line, the stops listed in order, and the length in km from the map scale (`metresPerUnit`, about 14.7 m per map unit).

## 4.1.0 (2026-12-15): robberies
- All 35 smash-and-grab shops in a tracker by region with "Hit" ticks, tips and safe codes. 16 have pins at GTADB positions, each within 18 m of a second community map; 19 wait for a position we can use.
- Launch corrections: collectible totals (108 WAiNK scans, 18 meditation spots, 18 card sets, stunts split into four kinds), how many a 100% save needs, three missing mission names, seven wrong leads, and four pins moved or added.
- Tests now run on GitHub. They also check that no id ever disappears and that the app, its offline cache and the data are one version.

## 4.2.0 (2026-12-15): left to do nearby
- A dropped pin lists the five closest things you haven't done, with distances; a place card lists three.
- Fixes from a full code review: sync no longer overwrites an account it hasn't merged with, and retries after a failure; going offline doesn't sign you out; typing a save % keeps its digits in order; notes don't trigger map shortcuts; groups fan out at full zoom; "jeweler" and "jeweller" both work in search.

## 4.3.0 (2026-12-15): what's left (web)
- "What's left" in Story and Browse: the next missions, the collectible sets still short, and every unfinished place by region.
- Sync merges item by item against the last synced copy, so ticks made on two devices at once both survive, and an untick carries over.
- Export includes saved places, your own pins and the save %.
- iPhone code for 4.1 to 4.3 is on the `iphone-4.3` branch until it builds and has had a simulator pass on GitHub's Macs (this iMac's simulators don't work).

## 4.3.1 (2026-12-15): polish from a QA pass
- Cards start at the top: the close button sits beside the title. Buttons on a card stay on one line. Story's cards no longer touch.
- Search forgives a typo when nothing else matches ("vise city", "flamigos").
- The site sends security headers. QA screenshots live with each GitHub run instead of in git.

## 4.3.2 (2026-12-15): real streets and highways (web)
- Streets are retraced from closer GTADB tiles by `scripts/trace-streets.py`: 591 highway lines and 3,824 street lines that join up, bridges included. Highways show from the overview; streets appear and widen as you zoom in.
- They load after the map, in their own file (`web/data/streets.json`), so the map itself opens faster.
- Fixed: a group of ten or more pins was drawn as a large blank circle, and cards on a wide screen had no space above the title.
- The iPhone map needs the new file before it can take this data.

## 4.3.3 (2026-12-15): small web fixes
- If the streets fail to download, the map tries again instead of staying without them.
- The FAQ says what's really out: the web now, iPhone and iPad waiting for Apple, a Mac app being built. The site has a tab icon in older browsers.

## 4.4.0 (2026-12-15): the Mac app
- A Mac app from the same code as the iPhone's: a sidebar for regions and categories, the map, one panel of cards, menus with shortcuts, trackpad and wheel zoom, right-click to drop a pin. macOS 13 or later, Intel and Apple silicon, signed and notarized.
- `Flamingo -qaDrive` (debug builds) clicks, drags, scrolls and types through the Mac app and checks the result.
- iPhone catches up to the web: robberies, nearby, what's left, item-by-item sync, typo search and the real streets.
- iPhone fixes from its first pass on GitHub: tiles in Browse opened the wrong list, cards had a gap at the top and were white on white, "Mark visited" wrapped.

## 5.0.0 (2026-12-15): find everything
- 763 collectibles as pins you can tick, on web, iPhone and Mac: flamingos, stunt jumps, bridges, knife flights, base jumps, hoops, shipwrecks and WAiNK scans. Each set lists them by region, and each one shows the next nearest.
- Positions come from GTAVIMap, with credit. Joshua chose to use them on 2026-12-15. If the game's owners or Apple object, they come out.
- Watches, cards and meditation spots are still counts: the source's numbers don't match the game's.
- A count typed by hand still stands; the higher of that and the ticks shows.
- Only pins on screen are drawn, and the web app says so when a save fails.
- Four older WAiNK pins moved to their real spots.

## 5.1.0 (2026-12-15): a new front page
- The landing page is rebuilt: a sunset with the map lying in it, every region and category, a wall of real screenshots, the story tracker, the apps and the numbers.
- It fits phones better, and the test now catches sideways scroll, pieces covering each other, dead links and an old version in the footer.
- Web only. The Mac app is still 5.0.0.

## 6.0.0 (2026-12-15): the whole state
- 1,139 shops and services in 22 kinds, from GTAVIMap: gas, Pay 'n' Spray, mod shops, garages, chargers, ATMs, banks, guns, clothes, food, bars, trains and more. They stay off the map until you pick a kind, and any kind can be kept on with everything else from Layers.
- "Handy nearby" on every place and every pin of your own: the closest gas, Pay 'n' Spray, gun store, ATM and mod shop, with distances.
- Search finds kinds by what people call them ("petrol", "haircut") and single shops by name.
- A shop we already had as a place is the same pin and the same card, not a second one.
- ATMs and chargers have no name in the source, so they take their neighbourhood's from GTADB.
- From a code review and a filmed QA of the Mac app: typing in the Mac search always goes to the search box, not the sidebar; search letters the places before the shops; Back from a shop's card goes where you were; a deleted pin closes its card; shops that load late no longer open over Story; two gas and gun store pins moved to their real spots.
- `scripts/pictures.mjs` draws the README's architecture and timeline pictures from the map data.

## 7.0.0 (2026-12-15, in 10.0.0): things to do
- 1,564 things to do in 16 kinds: races and time trials, drone races, gang hideouts, fishing spots, nine rare animals, golf, random encounters, safes, relics, doubloons, rare vehicles, car parts, magazines, street art, book swaps and secrets.
- Everything you can finish has a tick that says what you did ("Cleared", "Won", "Caught"), kept and synced like every other tick.
- "To do nearby" on every place and pin: the closest unfinished thing of four different kinds.
- Secrets and easter eggs are behind the spoiler switch, on the map and in search.
- What's left counts them.

## 8.0.0 (2026-12-15, in 10.0.0): everyone
- Spanish on the web, iPhone, iPad and Mac, from one file (`scripts/es.mjs`). Shops, activities and collectibles use the game's own Spanish names; place names stay as they are on the signs. Search finds both. The site follows the browser, with a switch in Settings; the apps follow the system.
- Keyboard and screen readers on the web: a card opens at its name, Esc returns to the pin you came from, ticking something keeps your place, pins say when they're done, and search reads out how many it found. A focus ring you can see.
- Black and white pins: black is left to do, white is done, and the shape says what it is. On by itself when the system asks for more contrast (web) or for shapes instead of colours (apps).
- A failed download of the map is tried again, then explained, instead of leaving an empty page.
- `tests/words.test.mjs` fails when any phrase on the site, in the apps or in the data has no Spanish.

## 9.0.0 (2026-12-15, in 10.0.0): together
- Send a mission: one of your pins, with a name, a line from you and your first name, as a link. Your friend accepts it and ticks it off. The idea comes from itsjessyin on X.
- Your run: up to 60 stops in your order, with the shortest order one tap away. Share it as a link; a region's route can become your run.
- Links are untrusted: capped, checked, shown as plain text, and nothing is saved until you tap Keep. Nothing is stored on a server.
- Report a wrong pin from its card: move a cross to the right spot and it writes the email.
- The apps can send missions and runs. They open in the browser until links can open the app.

## 10.0.0 (2026-12-15): your 100%
7.0, 8.0 and 9.0 were finished one after the other and ship together in this release.
- The game's own 100% checklist: 35 lines, nine of them filled in from your ticks, the rest counted by hand, with one number for the save. The lines and counts agree across three guides; what each is worth comes from one of them, and the app says so (`docs/research/hundred-percent.md`).
- A planner: pick 30 minutes, an hour or two, and it lines up the closest things that still count as a run you can keep or send.
- "Closest to done" shows the three lines that pay the most for what's left.
- The save % guess uses the story's share in GTA VI (50%) instead of GTA V's (60%).

## 10.1.0 (2026-12-16): new icons
- One set of 78 solid drawings for the web, iPhone and Mac, easy to tell apart at 14 px without their colour: a ski mask for robberies, a palm for nature, a flamingo for collectibles.
- Each collectible set has an icon of its own.
- Icons and numbers on a colour are white or near-black, whichever reads better. Eleven colours were under 3:1 before; now all are at least 4.5:1.
- The chips and the Mac sidebar show the same round icons as the pins.
- GitHub's checks run in parallel parts.

## 10.2.0 (2026-12-18): hide found
- From a fresh /mobbin pass against Map for GTA 6, MapGenie and the GTA 5 map: they keep "Hide found" on the map. Flamingo had it only in Settings. Now a "Hide found" chip sits next to "All" on the web and iPhone; one tap takes every place and collectible you have ticked off the map, another brings them back. It is the same setting as Settings' "Hide visited places".

## Road to 100
How versions work here: a major is a theme that ships on web and iOS together, a minor is one row below, a patch is a fix. A version number is only spent on something a player can see, with tests and QA screenshots in light and dark, then commit, tag, push and deploy. Numbers are given out when a version ships: if a theme is blocked (on the game, Apple or Joshua), the next unblocked theme takes its number and the blocked one moves down. Replanned twice on 2026-12-15: after launch, and again for v6 to v10 once the shop and activity data turned out to be usable and GTA Online had no date.

### v4 and v5 (done)
Robberies, what's near, what's left, sync that merges, the Mac app, and collectibles as pins.

### v6 The whole state (done)
Shops and services as layers, and the closest of each from any pin.

### v7 Things to do (done)
Races, gang hideouts, fishing, sunken treasure, safes, cars worth finding and random encounters, with ticks where the game has an end to them. Easter eggs stay behind the spoiler switch.

### v8 Everyone (done)
Spanish, on the web, iPhone and Mac. The map works from a keyboard and VoiceOver, pins don't rely on colour alone, and there's a high-contrast mode.

### v9 Together (done)
Share a run, a list or your pins as a link. Links are untrusted input: capped, checked, and nothing saves until the player taps Keep. Report a wrong pin from its card, with everything needed to fix it filled in.
- Send a mission: share a pin as a mission for a friend, with a title, a line from you and your first name. Their map opens on it with a "New mission" card: Accept keeps the pin, and ticking it off finishes the mission. It all travels in the link, so no account and nothing stored on a server. Leonida only, not real streets. Idea: itsjessyin on X, 2026-12-07; our own look and words, not theirs.

### v10 Your 100% (done)
What a 100% save really needs and how far along you are, and a planner: say how long you've got and it lines up what to do next.

### Waiting
- **GTA Online.** No official date as of 2026-12-15. It was v10; it takes the next number after Rockstar ships it.
- **Story in order** (mission starts on the map). Needs start positions from a source we can use.
- **The App Store.** 10.1.0 is live on iPhone and on Mac (App Store Connect, 2026-12-22). The next build's notes must cover the GTADB and GTAVIMap data.
- **The Home Screen widget.** Built and on `main`; it ships with the next iPhone version.
- **Web links that open the app, Spotlight.** Need the store release and a newer Xcode than the iMac has.

### v100
About 90 more themes players noticed. At six a year that's 15 years, so it's a record of upkeep, not a target. Before it means anything: every pin has a source, date, licence and permanent id; an approved fix ships with one command and can be rolled back; reports are answered within a week; old app versions still read new data; and it takes Joshua under an hour a week.

### v1000
Not honest as a major version: at one a week it takes 19 years. Data revisions get their own number, shown in Settings, and 1,000 reviewed revisions is the real milestone. It needs a second maintainer and an app that still works offline if the API ever ends.

## Feature grades (2026-12-15)
Graded by eye from the QA screenshots, web on a phone and desktop. A+ means nothing left to fix that a player would notice.

| Feature | Grade | Why | Fixed in |
|---|---|---|---|
| Region overview | A- | Clear. The card's count didn't match the region's own list (27 and 29) | 4.0.1 |
| Pins and labels | B | Labels cut off at the screen edge; region names under pins | 4.0.1 |
| Streets | A- | They join up at every zoom and highways stand out. No street names | 4.3.2, iPhone next |
| Place card | B- | On a phone the card covered its own pin | 4.0.1 |
| Region list | C | Stray numbers beside the names | 4.0.1 |
| Route | C+ | 24 stops piled on top of each other | 4.0.1 |
| Search and browse | A | Fast, clear and forgives typos; one long category name crowds its neighbour | 4.3.1 |
| Story | A- | Good. The save-% guess still uses GTA V's weights | open: needs real weights |
| Collectibles | A- | 763 pins to tick, by region. Watches, cards and meditation spots are still counts | 5.0, rest open |
| Data | C+ | Mostly from before launch | 4.1 to 5.x |
| Sync | A | Merges item by item; tested with two offline devices on the web. iPhone still to come | 4.3 |
| iPhone app | A- | Every screen checked in light and dark on GitHub's simulators, not on a real phone yet | open: a real phone |
| Mac app | A- | Its self-test clicks, drags, scrolls and types through it. No trackpad pass by hand yet | open |

## Ingested 2026-12-13
- [ ] (Note "Flamingo") Refresh it. The game has been out for a month and Joshua is almost done with it: check places, missions and collectibles against what is known now.
  - Done: places checked by name against the GTAVIMap data already in the repo (fetched 2026-12-15). Added Ambrosia Raceway, moved the Final Chapter clubhouse to its hideout, and corrected the Leaf Links note: the three mini golf courses are elsewhere. A second pass, with the collectibles too, corrected two names (NINE1NINE, Crossroads Park Minimall) and put Vinewood Beach in the Ambrosia region, where everything else named after it sits. Its exact spot is still unknown. A third pass renamed the Venetian Islands pin, a fan's guess from before launch: it sits on Starfish Island. The Wonder Whale's note now says what it is, a shop and a WAiNK scan. A fourth pass moved the Old mining depot to the MacAlister Gold Mine, the only mine in the data. A fifth pass moved the rail bridge to the Kalaga River Railroad, just south of the park, and renamed it to match. A sixth pass moved the canyon pin to Manifest Canyon, north-east of Port Gellhorn, and renamed it to match.
  - Left: fetch the sources again (`import-items.mjs`, `import-spots.mjs`), pin the 19 robberies without a spot, and check the missions against a current guide.

## Ingested 2026-12-19
- [x] (Note "Flamingo") More testing and QA. "Hide found" did nothing while a category chip was on; fixed on the web, iPhone and Mac. The QA run now covers it on a visited place, and Settings' export and reset.
- [ ] (Note "Flamingo") More Liquid Glass.
