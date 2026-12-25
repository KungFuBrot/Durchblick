# Technical notes

Static site in `public/`, no build step, no packages. `scripts/update.py` (standard library only) writes `public/data/*.json`; the pages read only these files.

## Data sources

| Area | Source | Notes |
|---|---|---|
| Votes | `api.abgeordnetenwatch.de/api/v2` | Legislature 161 (Bundestag 2025–2029). CC0. Answers 429 when asked quickly, so the script waits between requests. Only new votes and those of the last 14 days are loaded. |
| News, sessions | Bundestag RSS `hib.rss`, `tagesordnungen.rss` | Latest 15 entries each, title and short text with link |
| GDP, wages, profits, employees | Eurostat `namq_10_gdp`, `namq_10_pe` | Wages and profits exist only unadjusted, hence four-quarter sums |
| Prices | Eurostat `prc_hicp_minr` | `coicop18=TOTAL` |
| Pension value | `data/rentenwert.json` | New years are read from `gesetze-im-internet.de/rwbestv_YEAR` |
| Labour market | `data.json` of the Jobmarkt site | |
| Government debt | IMF World Economic Outlook, `api.imf.org` (SDMX) | 27 EU countries, USA, Japan, China, one definition for all: general government gross debt. New edition every April and October. Forecast years are left out. The older DataMapper address refuses scripts. |

Each source group has its own file. If a request fails, the old file stays online and the run shows a warning; only after 5 days without success, or when a format changes, the workflow fails. `checked` in the files is the date of the last success, renewed at most every 3 days.

## Calculations

- **Income chart:** index, 2015 = 100, sum of four quarters. Wages = gross wages and salaries (D11) per employee (domestic concept). Profits = gross operating surplus and mixed income (B2A3G), so it includes the self-employed and is before depreciation and tax. Pensions = pension value in force in each quarter, West until 2022.
- **Debt:** percentages and national currency come from the IMF. Per person and total amounts are the ratio times GDP in US dollars. The EU figure is the average weighted by GDP in US dollars (2025: 82.6 %, Eurostat 81.5 %).
- **Real wages tile:** wage index divided by price index, compared with one year earlier.

## How votes are read

Committees often recommend *rejecting* a motion. A "yes" is then a "no" to the motion. `reading` in `politik.json`:

| Value | Meaning | Shown as |
|---|---|---|
| `direct` | vote on the bill or motion itself | as recorded |
| `inverted` | vote on a rejection | flipped, with an explanation |
| `recommendation` | other committee recommendation | as recorded, with a note |
| `unclear` | probably a rejection, but not certain | as recorded, with a note |

The source sometimes marks a vote as accepted although more members voted no (poll 6724). The script corrects this and logs a warning.

`inverted` needs two things: the wording, and that the group that tabled the motion voted against the rejection. Do not loosen this check: a wrong flip would turn a party's position into its opposite.

At the next election, change `PARLIAMENT_PERIOD` and, if necessary, `PARTIES` and `PROPOSERS`.

## Benefit rules

All amounts are in `PARAMS` in `public/js/rules.js`, with the legal basis next to each. A test fails when `asOf` is older than a year.

**Check every December and June:** standard rates (SGB XII, annex to § 28), child benefit, child supplement, advance maintenance (minimum maintenance minus child benefit), care allowance, housing benefit (annexes 1–3 WoGG, § 12), mini-job limit.

**Open as of 25 December 2026:**

- Child benefit: 267 € planned for 2027, not passed; 259 € applies. A change also affects child supplement and advance maintenance.
- Housing benefit: the reform passed the Bundesrat on 18 December 2026 and applies from January 2027. Changed rules used here (minimum 15 €, asset limits 60,000/30,000/120,000 €) come from press reports, not yet from the published law. Rent levels of some towns change as well.
- Parental allowance: a reform is in parliament and not included.

**Deliberate simplifications:** full rent is accepted; tax and contributions for housing benefit are estimated from gross pay; children's own income is ignored; parents' share of rent for the child supplement uses rounded percentages; retirement age is 67 for everyone, with a note from 65. When in doubt the result is "worth checking".

## Android app

Flutter project in `app/`, tested with Flutter 3.50. It shows the same JSON files as the website: copies come with the app, newer ones are downloaded from the site and kept in the app's folder.

```sh
cp public/data/*.json app/assets/data/      # needed once, and before every release
cd app
flutter test
flutter build apk --release
```

- **Rules:** `public/js/rules.js` is the original, `app/lib/rules.dart` a port. After a change run `node scripts/export_rules.mjs`. It writes the amounts to `public/data/leistungen.json`, which installed apps load by themselves, and 600 test households to `app/test/rules_vectors.json`. `flutter test` then compares app and website word for word. New amounts need no app update, new logic does.
- **Changed data format:** raise `schema_version`. Older apps then keep their last data.
- **Release:** raise the version in `app/pubspec.yaml` and `appVersion` in `app/lib/main.dart`, build, and attach the file as `Durchblick.apk`, because the README and the website link to that name.
- **Signing:** the key is outside the repository in `~/keys/durchblick/`. Android accepts updates only with the same key. Without it, a build uses the debug key.
- **Browser preview:** `flutter build web`, then serve `app/build/web`.

## Privacy

`leistungen.html` has `connect-src 'none'` and `form-action 'none'`. A test checks this and that the scripts contain no network or storage calls. The form is emptied when the page is left or restored.
