# Technical notes

Static site in `public/`, no build step, no packages. `scripts/update.py` (standard library only) writes `public/data/*.json`; the pages read only these files.

## Data sources

| Area | Source | Notes |
|---|---|---|
| Votes | `api.abgeordnetenwatch.de/api/v2` | Legislature 161 (Bundestag 2025–2029). CC0. Answers 429 when asked quickly, so the script waits between requests. Only new votes and those of the last 14 days are loaded. |
| News, sessions | Bundestag RSS `hib.rss`, `tagesordnungen.rss` | Latest 15 entries each, title and short text with link |
| GDP, wages, profits, employees | Eurostat `namq_10_gdp`, `namq_10_pe` | Wages and profits exist only unadjusted, hence four-quarter sums |
| Yearly wages, net profits, GDP per person | Eurostat `nama_10_gdp`, `nama_10_pe`, `nama_10_pc`, `nasa_10_nf_tr`, `prc_hicp_aind` | For the comparison after inflation |
| Turnover and costs of corporations | Eurostat `nasa_10_nf_tr`: P1, D1, P51C, S11 + S12 | Shows that profits are what is left after all costs. P1 counts traders with their margin only |
| Costs of companies | Eurostat `nasa_10_nf_tr`, S11 (without banks and insurers): P1, P2, D1, P51C, B2A3N, D41, D51, D42 | Since 1995; there are no earlier figures for companies alone |
| Dividends and board pay of the DAX companies | `data/konzerne.json` | By hand once a year: dividends in April (FOM and DSW), board pay in July or August (DSW and TU Munich). Sources are in the file |
| Pensions paid | Eurostat `gov_10a_exp`, D62, GF1002 + GF1003 | A year later than wages and profits |
| Rich and poor | World Inequality Database (`shweal992j`, `scainc992j`), ECB Distributional Wealth Accounts, Eurostat `ilc_di01`, Federal Statistical Office (corporate income tax statistics) | By hand once a year with `scripts/import_inequality.py` |
| Profits of subsidiaries abroad | Eurostat `bop_c6_a`, item `D4S__D__F5`, credits | Balance of payments: income on equity from direct investment, dividends plus earnings kept abroad. The reinvested part equals D43 of the national accounts |
| Profits by company size | Bundesbank, extrapolated annual accounts, sheets GK1 and GK2 | By hand once a year with `scripts/import_profits.py`; the address of the file changes with every edition |
| State budget | Eurostat `gov_10a_exp` (purposes), `gov_10a_taxag` (taxes), `gov_10a_main` (totals, investment) | Purposes are published a year later than totals |
| Tax burden by income | DIW Berlin, Politikberatung kompakt 114, table 4-11 | Typed in, figures for 2015; no newer study publishes this table |
| All vacancies | Eurostat `jvs_q_nace2` | Survey, so including those not reported to the employment agency |
| Prices | Eurostat `prc_hicp_minr` | `coicop18=TOTAL` |
| Shares and profits | OECD `DF_FINMARK` (German share prices, yearly average, without dividends), Eurostat `nasa_10_nf_tr` | Explains why the DAX rises far more than profits |
| Population by age | Eurostat `demo_pjan`, `DE_TOT` | With East Germany from 1960 on; 1 January counts as the end of the year before |
| Population projection | Federal Statistical Office, 16th coordinated projection, variant 2 | By hand every three to four years with `scripts/import_projection.py`, stored in `data/bevoelkerung.json` |
| Output, wages, pensions since 1970 | `data/langzeit.json` until 1991 (sources inside), then Eurostat and Bundesbank `BBDP1` (consumer prices) | |
| Pension value | `data/rentenwert.json` | New years are read from `gesetze-im-internet.de/rwbestv_YEAR` |
| Unemployed, registered vacancies, insured employees | Federal Employment Agency, `EckwerteZeitreihe` tables `ALOD`, `STEAD`, `BSTD` | CSV per month since 2007, unadjusted |
| Unemployed and vacancies per quarter | Bundesbank `BBDL1` (`UNE.UBA000`, `VAC.VBA000`) | Seasonally adjusted; vacancies start in 2000 |
| People at work | Eurostat `namq_10_pe`, `EMP_DC` | With civil servants, small jobs and the self-employed |
| Hours a year | OECD `DF_AVG_ANN_HRS_WKD` until 1990 (in `data/langzeit.json`), then Eurostat `nama_10_a10_e`, `THS_HW` by `THS_PER` | West Germany until 1990 |
| Hours a week, part-time | Eurostat `lfsa_ewhuna` until 2007, `lfsa_ewhun2`, `lfsa_eppga` | EU labour force survey |
| Occupations | Eurostat `lfsa_egai2d` (ISCO-08, two digits) | Groups of our own in `OCCUPATION_GROUPS`, names on the pages |
| Share of tasks that could be automated | IAB-Kurzbericht 5/2024, figure A2, in `data/automatisierbar.json` | By hand; earlier editions: 2013, 2016, 2019, 2022. Look for a new one every December |
| Population for the estimate | Eurostat `proj_25np` (EUROPOP2025), variants `NMIGR`, `BSL`, `HMIGR`; employment rates `lfsa_ergan` | A new edition gets a new name, about every three years |
| Software development | Federal Employment Agency, Excel table "Arbeitsmarkt nach Berufen (KldB 2010)", sheet 1.1, group 434 | One file of 5 MB per month, address in `OCCUPATIONS` |
| Job postings | [Indeed Hiring Lab](https://github.com/hiring-lab/job_postings_tracker), CC BY 4.0 | Daily index, averaged per complete month; the credit has to stay on the page |
| Performance of AI | Epoch AI, `benchmark_data.zip` (GPQA Diamond, FrontierMath tiers 1 to 3), CC BY 4.0; METR, Time Horizon 1.1 in `data/ki_aufgaben.json`, CC BY 4.0 | METR ended its series in September 2026, so that file stays as it is unless a successor fits |
| Jobs at AI companies | `api.ashbyhq.com` (OpenAI), `boards-api.greenhouse.io` (Anthropic) | The public lists behind the career pages. They only show what is open today |
| Layoffs attributed to AI | Challenger, Gray & Christmas, monthly reports: table "Job cuts by reason" in the PDF files until November 2026 (`data/ki_entlassungen.json`), then the articles via `www.challengergray.com/wp-json` | Articles come in the first days of the next month |
| Jobs and AI | IAB (October 2026 and research report 25/2025), ifo (June 2025), Challenger (November 2026), federal government (printed paper 21/7620), Federal Statistical Office (use of AI in companies) | Fixed texts in `arbeit.html` and `work_page.dart`. Check once a year, best in December, when all of them have new figures |
| Government debt | IMF World Economic Outlook, `api.imf.org` (SDMX) | 27 EU countries, USA, Japan, China, one definition for all: general government gross debt. New edition every April and October. Forecast years are left out. The older DataMapper address refuses scripts. |

Checked on 27 December 2026 against a second source: budget totals, investment, GDP, deflator, population, wages, profits and the labour share against AMECO (European Commission), growth against the Bundesbank, inflation against the ECB, unemployment against the Federal Statistical Office, debt of 28 countries against AMECO, the tax burden against the table in the study.

Each source group has its own file. If a request fails, the old file stays online and the run shows a warning; only after 5 days without success, or when a format changes, the workflow fails. `checked` in the files is the date of the last success, renewed at most every 3 days.

## Calculations

- **Income chart (`income_years`):** index, 2015 = 100, whole years, divided by consumer prices on the pages. Wages = gross wages and salaries (D11) per employee. `profits_world` = **net** operating surplus (B2A3N) of corporations (S11 + S12) plus the profits of subsidiaries abroad, per employee in Germany; this is the line in the chart. `profits` = the part earned in Germany, named in the text and drawn by app 1.2.0 to 1.3.0. `turnover` = output (P1) of the same corporations per employee. Pensions = pension value in force, West until 2022.
  - Why net and per employee: until 1.1.0 the chart showed the gross surplus of the whole economy (B2A3G). That contains depreciation, which rose by 68 % from 2015 to 2025, and the rent that home owners save, and it grows with every new job. It showed +39 % where the comparable figure is +5 %, before inflation.
- **Indexes and percent:** the files hold indexes (first year = 100), the pages show the change in percent, starting at zero. Lines that all start at 100 were read as "wages are larger than profits".
- **In euros (`income_billion`):** sums in current prices; the pages convert them with consumer prices. `turnover_split` = where 100 euros of turnover of corporations in Germany go; purchases are the rest and include taxes on production less subsidies.
- **Companies (`unternehmen.json`):** all amounts at the prices of the last year. Purchases on the pages are the rest of the turnover, so they include taxes on production less subsidies. `payouts` (D42) are no cost: they come out of the profit and also contain withdrawals from partnerships and payments between companies, so they are larger than what is left of the turnover. `shares` = share prices and all profits of the economy since 1970, after inflation. Board pay joins two studies with slightly different methods; the DAX had 30 companies until 2021 and has 40 since.
- **Euros a month (`wage_month`, `pension_month` in `rente.json`):** as paid at the time, at today's prices: West Germany until 1990, then all of Germany. So wages fall in 1991, unlike in the percent series, which are joined without a jump.
- **Only for apps up to 1.4.0:** `income_years`, `income_billion` and `turnover_split` in `wirtschaft.json`, and `boerse.json`. Remove them when those apps are gone.
- **Rich and poor (`verteilung.json`):** adults, couples split equally, ranked by wealth for wealth and by income for income. Income is after taxes and cash benefits and includes profits kept in companies. The ECB arrives at 60 % for the richest 10 % and 2.2 % for the poorer half (mid-2026), close to the 59 % and 3.4 % used here. DIW Berlin estimated 35 % for the richest 1 % in 2017 (here 28 %). In the EU survey the poorer half has 30 % of income and the richest 1 % has 5 %, because it misses very high incomes and profits kept in companies. The page names these differences.
- **Companies in `verteilung.json`:** corporations with unlimited tax liability and a positive total of income. Groups with a joint tax return count once. The size classes are fixed by the statistics: below 15,000 euros is almost half, from 5 million euros almost 1 % of all with a profit. Share of the large ones: 62 % in 2019, 60 % in 2020, 65 % in 2021.
- **`income`** (four-quarter sums, gross surplus) only feeds the real wages tile and apps up to 1.1.0. Remove its profits when those apps are gone.
- **Shares and profits (`boerse.json`):** index, 2015 = 100, totals and not per employee. `home` = net operating surplus of corporations, `world` = the same plus the profits of subsidiaries abroad, `home_billion` and `abroad_billion` = both parts in billions of euros.
  - Until 1.3.0 `world` was entrepreneurial income (B4N). That also contains interest and dividends between German companies, so it was not simply Germany plus abroad. From 2015 to 2025 it rose by 38 %, the sum used now by 31 %, both before inflation.
  - Profits abroad are after the taxes of the country concerned, those in Germany before interest and taxes. Income from abroad covers all German investors, so also the few private owners of foreign companies.
- **Generations (`rente.json`):** `people` = young (under 20) and old (from the age limit) per 100 of working age. `long` = index, 1970 = 100, after inflation; West Germany and Germany are joined in 1991, so the union makes no jump. `profit` = net operating surplus of the whole economy without the pay of the self-employed, plus net income from abroad, per employee. It is wider than the profits since 2015, because there are no figures for corporations alone in 1970; from 2015 to 2025 both fall by a similar amount (7 % and 9 %). `labour_share` = pay per employee times all people at work, divided by GDP at factor cost, the same as AMECO's adjusted wage share.
  - National accounts before 1999 have to be read in `CP_MNAC`. In `CP_MEUR` Eurostat converts marks at the exchange rate of each year, which made wages look 5 % higher.
  - The pages describe these series in fixed words ("close together", "about the same purchasing power as in 1990"). `test_generations_and_the_sentences_about_them` fails when new data no longer fit them.
- **State budget:** all amounts in `haushalt.json` are in current prices. The pages convert them with the GDP deflator (last year = 100), population or GDP. The groups are in `SPENDING` and `REVENUE` in `update.py`, their names and explanations in `public/js/staat.js` and `app/lib/budget_texts.dart`; tests check that none is missing.
- **Tax burden:** layers in the order of the original chart ("Wal in der Badewanne", Stefan Bach). A test checks that the parts add up to the published totals.
- **Debt:** percentages and national currency come from the IMF, as does the GDP deflator for the view after inflation. Per person and total amounts are the ratio times GDP in US dollars. The EU figure is the average weighted by GDP in US dollars (2025: 82.6 %, Eurostat 81.5 %).
- **People at work in the future (`outlook` in `arbeit.json`):** for every age group from 15 to 74, the projected population times the share at work in the last year. The result moves the actual number of that year (national accounts), so the line starts at the real figure. Net migration averages 0, 246,000 and 398,000 a year until 2050; the pages say 250,000 and 400,000.
  - Employment rates stay as they are. `later` is what would be added after ten years if the rise among people aged 60 to 69 went on half as fast as in the last ten years.
  - Checked on 28 December 2026 with the 16th projection of the Federal Statistical Office: 41.1 million without migration and 43.0 million with 250,000 a year in 2035 (here 41.5 and 43.1), 36.3 and 41.2 million in 2050 (here 36.2 and 41.3). A study by the IAB and Coburg University (2024) expects 10 % fewer workers by 2040 without migration, here it is 13 %, with unchanged employment rates.
- **Working hours:** OECD and Eurostat differ by less than 1 % for the years both have.
- **Occupations:** the survey counts 42.3 million people, the national accounts 45.9 million. Many occupations were classified differently from 2020 on (childcare workers count as teaching since then), so the pages show no comparison with earlier years.
- **Automatable share (`automatable`):** IAB publishes 14 segments of KldB 2010, the pages use groups of ISCO-08. Each two-digit occupation gets the segment that fits best (`occupations` in the file), two segments count half each, and a group is the average weighted by people at work. Law is counted with social work and culture, although IAB puts it among business services (66.5 %), because ISCO does not separate them at two digits.
- **Software development (`software.json`):** published months are kept and never dropped; a run only loads the next one. It stops when a column has moved, the month is wrong, the total differs from the monthly series by more than 0.5 %, or the latest table is more than three months old. The server answers 429 to quick requests, so keep the pause.
- **Performance of AI (`ki.json`):** the best result of all systems released until each month, so the lines never fall. Epoch AI ran the tests. The 69.7 % of the experts is OpenAI's own measurement, as reported by Epoch AI; the people who wrote and checked the questions reached 81 %, but their answers were used to choose the questions. Lengths of tasks are METR's 50 % time horizons.
- **Jobs at AI companies (`ki_stellen.json`):** counted on the first run of a month that reaches both lists, then not again until the next month. Months are never dropped, because they cannot be loaded again. Software development is told by the title (`DEVELOPERS` in `update.py`). Changing this pattern breaks the series. The same job advertised for several places counts several times. Departments are no use for this, they differ between the companies.
- **Layoffs attributed to AI (`ki_entlassungen.json`):** the wording of the articles changes every month, so a number only counts if it fits a second one in the same article: the running total of the year, the one since 2023, or the rounded share of all layoffs. Otherwise the run fails and the month has to be entered in `data/ki_entlassungen.json` from the PDF report. Entries there always take precedence, also to correct a month. Tried on the articles from September 2025 to November 2026: all 15 months were read correctly. Older articles were refused, not misread. "Technological update (possibly AI)" is not included (20,219 in 2025).
- **Real wages tile:** wage index divided by price index, compared with one year earlier.

## Charts

- Every chart has a short explanation below it ("Kurz erklärt", "In short"). Tests in `site.test.mjs` and `app_test.dart` fail when one is missing.
- Axis labels get as many decimals as their steps need, and year labels stand at round years (`decimals`, `labelledYears` in `chart.js`; `decimalsOf`, `labelledYears` in `charts.dart`).
- The area below a line is filled only if the axis starts at zero and there are at most two lines.
- Dashed lines mark events: `EVENTS` in `chart.js` and `charts.dart` holds their dates (March 2003, September 2008, March 2020 to December 2022, November 2022 for ChatGPT, which only shows where a chart asks for it). Every chart with calendar periods shows those within its range; `events` limits them or switches them off. Names stand above the plot, in a second row if they would touch.
- Values after the last known year are dotted (`projected`, `lastKnown`). A line without later values ends there.

## How votes are read

Committees often recommend *rejecting* a motion. A "yes" is then a "no" to the motion. `reading` in `politik.json`:

| Value | Meaning | Shown as |
|---|---|---|
| `direct` | vote on the bill or motion itself | as recorded |
| `inverted` | vote on a rejection | flipped, with an explanation |
| `recommendation` | other committee recommendation | as recorded, with a note |
| `unclear` | rejection without a motion text, or not certain | as recorded, with a note |

The source sometimes marks a vote as accepted although more members voted no (poll 6724). The script corrects this and logs a warning.

`inverted` needs three things: the wording, that the group that tabled the motion voted against the rejection, and a text in `data/poll_texts.json` that says neutrally what the motion demanded. The source names such votes after the rejection ("Keine Abschaffung ..."); under that title, flipped votes would be misread. Without a text the vote is shown as `unclear` and the run logs a warning. Do not loosen this: a wrong flip would turn a party's position into its opposite.

`data/poll_texts.json` also holds, per vote:

- the English title for the app: `"title_en"`, or `"motion"` and `"motion_en"` for rejected motions
- `"affects"`: whom it may concern in daily life, from `GROUPS` in `scripts/update.py`
- `"effect"` and `"effect_en"`: one to three neutral sentences on what the result means for these people. They begin with the result (tests check that), describe only what the source says, and judge nothing.

New votes appear with their German title and without an effect until someone adds an entry. Until then `"affects"` is guessed from the topics.

## Parties

`public/data/parteien.json` is written by hand from the programmes for the 2025 federal election, which are linked there. Rules: the same eight topics for every party, similar length, the parties' own demands without comment, order by election result. After an election or a new programme, replace the texts in both languages and `generated_at`.

At the next election, change `PARLIAMENT_PERIOD` and, if necessary, `PARTIES` and `PROPOSERS`.

## Benefit rules

All amounts are in `PARAMS` in `public/js/rules.js`, with the legal basis next to each. A test fails when `asOf` is older than a year.

**Check every December and June:** standard rates (SGB XII, annex to § 28), child benefit, child supplement, advance maintenance (minimum maintenance minus child benefit), care allowance, housing benefit (annexes 1–3 WoGG, § 12), mini-job limit.

**Open as of 25 December 2026:**

- Child benefit: 267 € planned for 2027, not passed; 259 € applies. A change also affects child supplement and advance maintenance.
- Housing benefit: the reform passed the Bundesrat on 18 December 2026 and applies from January 2027. Changed rules used here (minimum 15 €, asset limits 60,000/30,000/120,000 €) come from press reports, not yet from the published law. Rent levels of some towns change as well.
- Parental allowance: a reform is in parliament and not included.

**People who already get basic income support** (`recipient`) see "already received" instead of an estimate, plus four entries only for them: extra needs (§ 21 SGB II), one-off help (§ 24 (3)), the lower limit for co-payments (§ 62 (2) SGB V) and local discount cards. Checked against the law on 26 December 2026.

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
- **Languages:** texts stand as pairs in the code, `t('Suche', 'Search')`. Names from the data are translated in `lib/texts.dart`; tests fail when one is missing.
- **Personal data:** the benefits check never saves anything. The groups under "For me" are kept in `settings.json` in the app's folder only if the user turns that on.
- **Changed data format:** raise `schema_version`. Older apps then keep their last data.
- **Release:** raise the version in `app/pubspec.yaml`, `appVersion` in `app/lib/settings_page.dart` and the download link in `README.md`; `flutter test` fails when they differ. Build, copy `app-release.apk` to `Durchblick-<version>.apk`, and attach it to the release `v<version>`. Publish the release before pushing the README, so that the link always works.
- **Where to build:** Flutter writes the folder it builds in into the app. So build a release from a fresh clone in a neutral folder such as `C:/src/Durchblick`, and check the result with `scripts/check_release.py` of [ActivityFinder](https://github.com/KungFuBrot/ActivityFinder).
- **Signing:** the key is outside the repository in `~/keys/durchblick/`. Android accepts updates only with the same key. Without it, a build uses the debug key.
- **Browser preview:** `flutter build web`, then serve `app/build/web`.

## Privacy

`leistungen.html` has `connect-src 'none'` and `form-action 'none'`. A test checks this and that the scripts contain no network or storage calls. The form is emptied when the page is left or restored.
