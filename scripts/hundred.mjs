// The game's own 100% checklist: Pause, Progress, Stats, 100% Completion. Sources and what's a guess: docs/research/hundred-percent.md.
// [id, name, needed, out of, share of the save in %, what fills it in, what to open on the map]
// `fill`: "missions", a category ("cat:robbery"), or collectible sets ("items:…"). Without one, the player counts it.
// Never rename an id: counts are stored by it, as "hp:<id>".
export const GROUPS_100 = [
  { id: "tasks", name: "Story & tasks", rows: [
    ["story", "Finish the story", 91, 91, 50, "missions"],
    ["optional", "Optional tasks", 100, 0, 6],
    ["gang-ops", "Gang operations", 39, 39, 3, "", "layer/hideout"],
    ["bank-jobs", "Bank jobs", 22, 22, 2, "", "layer/bank"],
    ["payday", "Payday loan jobs", 7, 7, 2],
    ["smash", "Smash 'n' grabs", 34, 35, 2, "cat:robbery"],
    ["stick-ups", "Stick ups", 50, 91, 2],
    ["narcotics", "Fence $100,000 of narcotics", 1, 1, 2],
    ["jewelry", "Fence $100,000 of jewelry", 1, 1, 2],
    ["marked-bills", "Fence $250,000 in marked bills", 1, 1, 2],
    ["vaults", "Vaults", 8, 8, 2],
    ["fence-cars", "Fence $200,000 of vehicles", 1, 1, 2],
  ] },
  { id: "explore", name: "Exploration", rows: [
    ["kenton", "Kenton sets", 5, 7, 1],
    ["cards", "Card sets", 15, 18, 1, "items:collectible-cards"],
    ["waink", "WAiNK scans", 100, 108, 1, "items:waink-scans"],
    ["underwater", "Underwater discoveries", 33, 33, 1, "items:shipwrecks"],
    ["reading", "Magazines, books and comics", 30, 34, 1, "", "layer/mag"],
    ["meditation", "Meditation spots", 15, 18, 1, "items:meditation-spots"],
    ["flamingos", "Cocaine flamingos", 100, 125, 1, "items:cocaine-flamingos"],
    ["playlists", "Unique playlists", 2, 2, 1],
    ["styles", "Styles", 70, 79, 1, "", "layer/hair"],
    ["races", "Unique races", 30, 40, 1, "", "layer/race"],
    ["race-golds", "Race challenge golds", 10, 13, 1, "", "layer/race"],
    ["range", "Shooting range golds", 42, 42, 1, "", "layer/range"],
    ["arcade", "Video games", 4, 4, 1],
    ["pool", "Pool opponents", 5, 7, 1],
    ["minigolf", "Mini golf courses", 2, 3, 1, "", "layer/golf"],
    ["hoops", "Basketball hoops", 90, 100, 1, "items:basketball-hoops"],
    ["drones", "Drone time trials", 42, 42, 1, "", "layer/drone"],
    ["stunts", "Stunts", 300, 397, 1, "items:ramp-jumps,bridge-flights,knife-flights,base-jumps"],
    ["challenges", "Challenges", 70, 80, 1],
    ["targets", "Bret's target decks", 15, 15, 1],
  ] },
  { id: "discover", name: "Discovery", rows: [
    ["vehicles", "Vehicles driven", 200, 277, 1],
    ["weapons", "Weapons", 50, 66, 1],
    ["animals", "Animals", 100, 255, 1],
  ] },
]
export const hundred = GROUPS_100.map(g => ({ ...g, rows: g.rows.map(([id, name, need, of, pct, fill, see]) => ({ id, name, need, of, pct, ...(fill ? { fill } : {}), ...(see ? { see } : {}) })) }))
