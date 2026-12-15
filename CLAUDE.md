# Flamingo

Unofficial GTA VI map. `web/` is the site and app (flamingo.jaybulb.com); `apple/` is the iPhone and iPad app (SwiftUI, xcodegen). Plan and feature grades: `roadmap.md`. Sources: `docs/research/`.

## Rules
- Data comes from `scripts/build-data.mjs`. Never hand-edit `web/data/leonida.json`.
- Never remove or rename an id that has shipped: players' ticks are stored by id (`tests/ids.json`).
- Only use positions we're allowed to use, and credit them. No invented pins.
- No "GTA" in the app name or icon, no Rockstar art, and keep the not-affiliated line. Mission names stay behind the spoiler switch.
- No beige, purple or emojis. Screenshots come from the QA run, never mock-ups.
- This repo is public. `metadata/review-information.json` has contact details and stays untracked.

## Ship
1. Web and iPhone together. Bump `VERSION` in `app.js` and every `?v=` (`app/index.html`, `app.js`, `sw.js`); a test checks they match.
2. Serve `web/` on :8790, then run `node --test tests/*.test.mjs`, `node tests/qa.mjs` and `node tests/landing.mjs`. Look at the screenshots.
3. Push, wait for green CI, then deploy: `env -u CLOUDFLARE_API_TOKEN npx wrangler deploy`.

After a sync change, also run `node tests/account.mjs` against a local `../jaybulb-api`.
