# Flamingo

Unofficial GTA VI map. `web/` is the site and app (flamingo.jaybulb.com); `apple/` is the iPhone, iPad and Mac apps (SwiftUI, xcodegen; `apple/Mac` is Mac only, the rest is shared). Plan and feature grades: `docs/roadmap.md`. Sources: `docs/research/`.

## Rules
- Data comes from `scripts/build-data.mjs`. Never hand-edit `web/data/leonida.json`.
- Never remove or rename an id that has shipped: players' ticks are stored by id (`tests/ids.json`).
- Only use positions we're allowed to use, and credit them. No invented pins.
- No "GTA" in the app name or icon, no Rockstar art, and keep the not-affiliated line. Mission names stay behind the spoiler switch.
- Icons are our own drawings, made in `scripts/icons.mjs` (run it after a change); never trace the game's. Tests hold every colour to 4.5:1.
- No beige, purple or emojis. Screenshots come from the QA run, never mock-ups.
- This repo is public. `metadata/review-information.json` has contact details and stays untracked.

## Ship
1. Web, iPhone and Mac together. Bump `VERSION` in `app.js` and every `?v=` (`app/index.html`, `app.js`, `sw.js`); a test checks they match. Add the release to `scripts/pictures.mjs` and run it: it draws the README's `docs/architecture.svg` and `docs/timeline.svg`.
2. Serve `web/` on :8790, then run `node --test tests/*.test.mjs`, `node tests/qa.mjs`, `node tests/missions.mjs`, `node tests/planner.mjs` and `node tests/landing.mjs`. Look at the screenshots.
3. Apps: a debug Mac build run with `-qaDrive` must print `QA ALL PASS`, and the `ios-shots-*` and `mac-shots-*` pictures from GitHub get a look. A push runs only part of the iPhone tour, so before a release run it all: `gh workflow run apps.yml -f part=all`. This iMac's iPhone simulators don't work.
4. Push, wait for green CI, then deploy: `env -u CLOUDFLARE_API_TOKEN npx wrangler deploy`.

After a sync change, also run `node tests/account.mjs` against a local `../jaybulb-api`.
