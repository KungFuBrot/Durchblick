# Durchblick 👁️

**What does the Bundestag decide, how is the economy doing, and which benefits am I entitled to?** A website that makes German politics easier to follow. The site itself is in German.

### ➜ [kungfubrot.github.io/Durchblick](https://kungfubrot.github.io/Durchblick/)

[![Screenshot of the site: votes in the Bundestag with one bar per parliamentary group](docs/screenshot.jpg)](https://kungfubrot.github.io/Durchblick/)

## What the site shows

- **Politics:** what the Bundestag is debating and how each parliamentary group voted
- **Economy:** growth, wages, pensions, profits, prices, the labour market, and government debt compared with the EU, USA, Japan and China
- **Benefits:** a quick check of twelve social benefits you may be entitled to

Votes, news and figures update automatically every day. On a phone the site can be installed like an app.

## Your data stays with you

The benefits check runs entirely in your browser. It sends nothing, stores nothing, and its Content Security Policy blocks all connections. The site uses no cookies, tracking or sign-up.

## Good to know

- Only **roll-call votes** are included. Most Bundestag votes are by show of hands and are not recorded per person.
- When parliament votes on *rejecting* a motion, the site shows who was for and against the motion itself, and says so.
- The benefits check gives orientation and is not legal advice.

## Try it locally

```sh
python scripts/update.py                            # fetch data, no packages needed
python -m http.server 8000 --directory public
node --test "tests/*.test.mjs"                      # benefit rules
python -m unittest discover tests                   # data
```

Data sources, calculations and yearly maintenance: [docs/technical.md](docs/technical.md)

## Sources

[abgeordnetenwatch.de](https://www.abgeordnetenwatch.de) (CC0), [German Bundestag](https://www.bundestag.de), [Eurostat](https://ec.europa.eu/eurostat), [International Monetary Fund](https://data.imf.org), [Federal Employment Agency statistics](https://statistik.arbeitsagentur.de) via [Jobmarkt](https://github.com/KungFuBrot/Jobmarkt), [gesetze-im-internet.de](https://www.gesetze-im-internet.de)

A private project with no ties to any party or authority.
