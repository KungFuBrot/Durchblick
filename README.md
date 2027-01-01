# Durchblick 👁️

**What does the Bundestag decide, how is the economy doing, and which benefits am I entitled to?** A website that makes German politics easier to follow. The site itself is in German.

### ➜ [kungfubrot.github.io/Durchblick](https://kungfubrot.github.io/Durchblick/)

[![Screenshot of the site: votes in the Bundestag, filtered by what concerns you](docs/screenshot.jpg)](https://kungfubrot.github.io/Durchblick/)

## What the site shows

- **Politics:** what the Bundestag is debating and how each parliamentary group voted. You can show only votes that probably concern you, each with a short neutral note
- **Parties:** the main points of seven party programmes, by party or by topic
- **Economy:** growth and prices, and how wages and pensions have changed since 1970
- **Work:** people at work, unemployed and vacancies side by side, working hours since 1970, what people do for a living, an estimate until 2050 with and without immigration, the job market for software developers compared with the USA, open software jobs at OpenAI and Anthropic, layoffs in the USA attributed to AI, and how fast AI systems improve
- **Companies:** what they spend their money on and how that has changed since 1995, dividends, the pay of DAX board members, and why the DAX rises faster than profits
- **Rich and poor:** what the richest 1 % and the poorer half own and earn, and how much of all profits goes to the largest companies
- **Pensions:** how many children and older people there are for everyone of working age, now and until 2070, what became of output, wages and pensions since 1970, and two opposing views of it
- **State and taxes:** what the state takes in and spends since 2000, what belongs to each group, who bears which tax, and government debt compared with the EU, USA, Japan and China
- **Benefits:** a quick check of twelve social benefits you may be entitled to, with extra hints for people who already get basic income support

Every chart comes with a short explanation. Dashed lines mark the Agenda 2010 reforms, the financial crisis, Corona and the release of ChatGPT. Votes, news and figures update automatically every day.

## Android app

The same areas as a native app, in **German and English**. It works offline with the last data and needs no permission except internet access.

<img src="docs/app-politics.jpg" alt="App: votes that concern you, each with a short note" width="240"> <img src="docs/app-economy.jpg" alt="App: debt and GDP of Germany since 2000" width="240">

1. On the phone, download [Durchblick-1.6.0.apk](https://github.com/KungFuBrot/Durchblick/releases/download/v1.6.0/Durchblick-1.6.0.apk) (Android 8 or newer).
2. Open the file. Android asks once whether your browser may install apps: allow it.
3. If Play Protect warns about an unknown developer, choose **More details → Install anyway**. The app is not in the Play Store, so Google does not know it.

**Update:** install the newer file from the [releases](https://github.com/KungFuBrot/Durchblick/releases) over the old one. New data arrives by itself.

## Your data stays with you

The benefits check runs entirely in your browser or on your phone. It sends nothing and stores nothing. What you choose under "For me" never leaves your device either. On the website, a Content Security Policy also blocks all connections. No cookies, tracking or sign-up.

## Good to know

- Only **roll-call votes** are included. Most Bundestag votes are by show of hands and are not recorded per person.
- When parliament votes on *rejecting* a motion, the site shows who was for and against the motion itself, and says so.
- The benefits check gives orientation and is not legal advice.

## Run it yourself

```sh
python scripts/update.py                            # fetch data, no packages needed
python -m http.server 8000 --directory public
node --test "tests/*.test.mjs"                      # benefit rules
python -m unittest discover tests                   # data
```

Building the app, data sources, calculations and yearly maintenance: [docs/technical.md](docs/technical.md). What it is meant to be: [docs/SPEC.md](docs/SPEC.md)

## Sources

[abgeordnetenwatch.de](https://www.abgeordnetenwatch.de) (CC0), [German Bundestag](https://www.bundestag.de), [Eurostat](https://ec.europa.eu/eurostat), [Federal Statistical Office](https://www.destatis.de), [Deutsche Bundesbank](https://www.bundesbank.de), [European Commission](https://economy-finance.ec.europa.eu/economic-research-and-databases/economic-databases/ameco-database_en), [OECD](https://www.oecd.org), [International Monetary Fund](https://data.imf.org), [Federal Employment Agency statistics](https://statistik.arbeitsagentur.de), [Indeed Hiring Lab](https://github.com/hiring-lab/job_postings_tracker) (CC BY 4.0), [Epoch AI](https://epoch.ai/benchmarks) (CC BY 4.0), [METR](https://metr.org/time-horizons/) (CC BY 4.0), [gesetze-im-internet.de](https://www.gesetze-im-internet.de)

A private project with no ties to any party or authority.
