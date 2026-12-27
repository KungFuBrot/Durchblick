# Working on Durchblick

Static website (`public/`, plain JavaScript, no build step) and a Flutter app (`app/`) that show the same JSON files. Python scripts collect the data (`scripts/`, standard library only).

## Read first, only what you need

- [docs/SPEC.md](docs/SPEC.md): what it is for, and decisions that stand
- [docs/technical.md](docs/technical.md): data sources, calculations, how votes are read, benefit rules, yearly maintenance, releases

## Commands

| Command | Purpose |
| --- | --- |
| `python scripts/update.py` | Fetch the data |
| `python -m http.server 8000 --directory public` | Show the website |
| `node --test "tests/*.test.mjs"` | Benefit rules, pages, privacy |
| `python -m unittest discover tests` | Data |
| `cp public/data/*.json app/assets/data/ && cd app && flutter test` | App |

## Rules

- Neutral wording. Describe what the source says and judge nothing. Opinion pieces only as an attributed summary next to an opposing view, with figures from official sources.
- Never loosen the rules for flipped votes (`inverted`): a wrong flip turns a party's position into its opposite.
- The benefits check must not send or store anything. A test guards that.
- `public/js/rules.js` is the original, `app/lib/rules.dart` a port. After every change run `node scripts/export_rules.mjs`.
- Every chart has a short visible explanation, on the website and in the app.
- Check figures against a second source before publishing them.
- App texts exist in German and English, the website is German.
- If the data format changes, raise `schema_version`.
- A push to `main` publishes the website, the app needs a release by hand. Push and release only after the owner has said yes.
- Signing keys stay outside the repository. Never print or commit them. Without the same key no installed app can be updated.
- No private data in tracked files or packages: no folder paths of a computer, names, addresses or mail. Commit with a GitHub noreply address. Flutter and other build tools write the build folder into the app, so releases are built in a neutral folder and checked with `scripts/check_release.py` of ActivityFinder.
- Docs are English and short. When behaviour changes, update `docs/SPEC.md` in the same change.
