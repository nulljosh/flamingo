# What launch data exists (researched 2026-12-15)

## Sources we can use
- **GTADB** (CC BY 4.0, already credited): https://raw.githubusercontent.com/rolux/gtadb.org/main/map/data/6/landmarks.json. 6,441 landmarks with positions on 2026-12-13. Has 18 of 35 robbery shops, 12 gun shops, 4 race tracks, 13 garages. No flamingos, jumps, hoops, watches or cards.
- **GTAVIMap** (https://jeanropke.github.io/GTAVIMap/): same game coordinates as GTADB, so our `transform` works. Terms: "You may reuse the data collected by GTAVIMap, subject to the rights of the game's owners." Permission, not a standard licence, and some of it was read from the game files. **Joshua chose to use it on 2026-12-15 (5.0), with credit; it comes out if the owners or Apple object.** Has all 35 robbery shops, 125 flamingos, 202 under-bridge flights, 40 knife flights, 33 underwater, 108 WAiNK; through the GTA6Help snapshot (github.com/clientswebynite-blip/gta6-leonida-data) also 130 stunt jumps, 25 base jumps, 100 hoops, 11 meditation markers.

Cross-check only: PowerPyx, github.com/fbritoferreira/gta6 (licence doubtful). Don't use: GTA Boss (terms forbid copying), MapGenie.

## Errors in our data
- Totals: WAiNK is 108, not 5. Meditation is 18, not 2. Cards are 18 sets (480 cards). The 397 is every stunt: 130 jumps, 202 bridges, 40 knife flights, 25 base jumps. (https://www.powerpyx.com/gta-6-100-completion-checklist/)
- Blank mission names: m1-18 Don Gone, m4-25 Starting From Zero, m5-07 The End of the Road.
- Sinfrontera National Bank is the scouting mission, not the heist.
- Leads: Jason only for Coming Home, Buck Me, Down to Earth, Recalibration. Lucia only for Breakfast Run. Both for Crosstown Traffic and Safe Word. Power Play is disputed.
- Pins far off: 247 Gas West Kalaga (2 km), Rodgers Ranch (1.3 km), Paradise Garage (590 m), Shore Court Garage (310 m), Spanish Ruins (260 m). Leaf Links can be pinned at (789, 499).
- Found 2026-12-22 against the GTAVIMap positions we already ship: the Final Chapter clubhouse was a pre-launch guess, and is now on the "Biker Hideout" in that club's operation (612, 401.6). Leaf Links is a full course; the three mini golf courses are Dino Golf, King Gator and Frontier.
- Found 2026-12-24 the same way: our Venetian Islands pin (797, 630) is on Starfish Island, between two safes and an encounter GTAVIMap puts there. The old mining depot (697, 194) shared its spot with the hunting pin; the only mine in the data is the MacAlister Gold Mine, so it is now on that stunt jump (487.1, 127.5), beside the "Abandoned Mine" (482.2, 132.2). Still to check: Bocamar Bridge matches no name in the data.
- Found 2026-12-28 the same way: the Mount Kalaga rail bridge (594, 243) was a guess. The only rail bridge the data names on the Kalaga River is "Kalaga River Railroad" (572.9, 305.7), just south of the park in the Ambrosia region, so the pin is there now. The Mount Kalaga canyon (418, 213) was a guess too: nothing in the data names a canyon there. The data has two, Manifest and Providence, side by side about 100 units further south in the Port Gellhorn region. The pin is now Manifest Canyon, on the stunt jump of that name (388.8, 315.2), because two more jumps are named after its trails. Whether it is the canyon in the trailers is not confirmed.
- `robberies.md` puts Joyeria Empeños in Rockridge; both newer sources say Southside.

## Rockstar since launch
Four patches by Dec 8. No official GTA VI Online date, no story DLC announced.

Not checked in the game itself. Nobody knows yet why Joshua's list shows 28 shops and the guides 35.
