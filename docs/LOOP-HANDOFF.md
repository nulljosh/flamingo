# Flamingo handoff (2026-12-16)

## Where things stand
- 10.1.0 is live at flamingo.jaybulb.com and on GitHub: our own icons everywhere, drawn in `scripts/icons.mjs`, and colours that read at 4.5:1.
- `main` also has an iPhone Home Screen widget (`apple/Widget`, `Little*.swift`): a small map with your progress and the closest place left. It isn't in any release yet. The app and widget share progress through a keychain group, not an app group.
- Mac App Store: 10.0.0 is waiting for review. iPhone: 2.0.0 is waiting for review. Once Apple decides, a fresh build of `main` goes in, with a new version and build number.
- Product Hunt: scheduled for 2026-12-16 (`launch/producthunt.md`).

## Shipping a version
1. Bump VERSION, every `?v=`, the footer version and `apple/project.yml`; run `build-data.mjs` and `pictures.mjs`.
2. Run the tests in the README, and the Mac debug build with `-qaDrive`.
3. Open a pull request; main only takes commits whose web tests passed.
4. `scripts/release-mac.sh` makes the signed download. Tag, release, then `npx wrangler deploy`.
5. `scripts/appstore-mac.sh` makes the Mac store package. For iPhone, run `gh workflow run apps.yml -f part=all` and sign its `ios-store` file with `scripts/appstore-ios.sh`. Upload both with `asc builds upload`.

## Next
See `docs/roadmap.md`. Before the next iPhone upload, change the "map drawn by hand" line in the review notes. The landing page's `ios-*` pictures still show the old icons. Open: the iPhone App Store update, opening mission and run links in the apps, and `tests/account.mjs` against a local jaybulb-api.
