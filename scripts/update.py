"""Fetch all public data for Durchblick and write public/data/*.json.

Standard library only. Sources, checks and formats: docs/technical.md

Exit codes: 0 ok, 1 a source could not be reached for days, 2 a source changed its format.
On errors in one area its old file stays untouched; the other areas are still updated.
A single failed request is normal and only a warning: the next run is a few hours away.
"""
from __future__ import annotations

import csv
import html
import io
import json
import re
import statistics
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import zipfile
import xml.etree.ElementTree as ET
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from datetime import date, datetime, timedelta, timezone
from email.utils import parsedate_to_datetime
from functools import cache
from pathlib import Path

from import_profits import sheet_rows

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "public" / "data"
RENTENWERT = ROOT / "data" / "rentenwert.json"
LONG_SERIES = ROOT / "data" / "langzeit.json"        # West Germany 1970 to 1991
BIG_COMPANIES = ROOT / "data" / "konzerne.json"       # dividends and board pay, by hand once a year
PROJECTION = ROOT / "data" / "bevoelkerung.json"     # see scripts/import_projection.py
AI_TASKS = ROOT / "data" / "ki_aufgaben.json"         # METR, series ended in September 2026
AI_LAYOFFS = ROOT / "data" / "ki_entlassungen.json"   # Challenger until November 2026, and corrections by hand
AUTOMATION = ROOT / "data" / "automatisierbar.json"   # IAB, a new edition every three years or so
POLL_TEXTS = ROOT / "data" / "poll_texts.json"
PARTIAL = ROOT / "data" / "politik.partial.json"  # progress of an interrupted first load, not in git

USER_AGENT = "Mozilla/5.0 (compatible; Durchblick data update)"
AW = "https://api.abgeordnetenwatch.de/api/v2"
AW_WEB = "https://www.abgeordnetenwatch.de"
PARLIAMENT_PERIOD = 161  # Bundestag 2025-2029
AW_PAUSE = 3.0  # seconds between vote lists; the API answers 429 when asked too quickly
EUROSTAT = "https://ec.europa.eu/eurostat/api/dissemination/statistics/1.0/data"
BUNDESTAG_RSS = "https://www.bundestag.de/static/appdata/includes/rss"
IMF = "https://api.imf.org/external/sdmx/2.1/data/WEO"
BUNDESBANK_PRICES = "https://api.statistiken.bundesbank.de/rest/data/BBDP1/M.DE.N.VPI.C.A00000.I20.A?format=csv&lang=en"
OECD_SHARES = "https://sdmx.oecd.org/public/rest/data/OECD.SDD.STES,DSD_STES@DF_FINMARK,4.0/DEU.A.SHARE.IX._Z._Z._Z._Z.N"
BUNDESBANK_LABOUR = "https://api.statistiken.bundesbank.de/rest/data/BBDL1/Q.DE.Y.{}.D00.0.ABA.A?format=csv&lang=en"  # per quarter, seasonally adjusted
AGENCY = "https://statistik-dr.arbeitsagentur.de/bifrontend/bids-api/ct/v1/tableFetch/csv/"  # Federal Employment Agency
OCCUPATIONS = ("https://statistik.arbeitsagentur.de/Statistikdaten/Detail/{0}/iiia4/berufe-heft-kldb2010/"
               "berufe-heft-kldb2010-dwol-0-{0}-xlsx.xlsx?__blob=publicationFile&v=1")  # month as 202611
INDEED = "https://raw.githubusercontent.com/hiring-lab/job_postings_tracker/master/"  # CC BY 4.0
AI_TEST_RESULTS = "https://epoch.ai/data/benchmark_data.zip"  # Epoch AI, CC BY 4.0
JOB_BOARDS = {  # the public lists behind the career pages
    "openai": "https://api.ashbyhq.com/posting-api/job-board/openai",
    "anthropic": "https://boards-api.greenhouse.io/v1/boards/anthropic/jobs",
}
CHALLENGER = "https://www.challengergray.com/wp-json/wp/v2/posts?search=job+cuts&per_page=50&_fields=date,content&after={}T00:00:00"
START_YEAR = 2015


class FormatError(Exception):
    """A source answered, but not in the expected shape."""


# ---------------------------------------------------------------- network

def fetch(url: str, tries: int = 4) -> bytes:
    for attempt in range(1, tries + 1):
        wait = 3 * attempt
        try:
            request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
            with urllib.request.urlopen(request, timeout=45) as response:
                return response.read()
        except urllib.error.HTTPError as e:
            if e.code not in (429, 500, 502, 503, 504) or attempt == tries:
                raise
            if e.code == 429:  # too many requests: do as we are told, or back off clearly
                asked = e.headers.get("Retry-After", "")
                wait = min(int(asked), 120) if asked.isdigit() else 30 * attempt
        except (urllib.error.URLError, TimeoutError, ConnectionError):
            if attempt == tries:
                raise
        time.sleep(wait)
    raise AssertionError("unreachable")


def fetch_json(url: str) -> dict:
    try:
        return json.loads(fetch(url))
    except json.JSONDecodeError as e:
        raise FormatError(f"no JSON from {url}: {e}") from e


# ---------------------------------------------------------------- politics

PARTIES = {  # source label -> (key, display name)
    "CDU/CSU": ("union", "CDU/CSU"),
    "AfD": ("afd", "AfD"),
    "SPD": ("spd", "SPD"),
    "BÜNDNIS 90/DIE GRÜNEN": ("gruene", "Grüne"),
    "Die Linke": ("linke", "Die Linke"),
    "fraktionslos": ("fraktionslos", "Fraktionslos"),
}
PROPOSERS = [  # how motions name the proposing group, in titles and introductions
    (r"AfD", "afd"),
    (r"Grünen?\b|BÜNDNIS 90/DIE GRÜNEN", "gruene"),
    (r"Linken?\b|Linksfraktion", "linke"),
]
VOTES = ("yes", "no", "abstain", "no_show")


def plain(text: str | None) -> str:
    """HTML to plain text; block elements become paragraph breaks."""
    text = re.sub(r"(?i)</(p|li|h\d|ul|ol)>|<br\s*/?>", "\n", text or "")
    text = html.unescape(re.sub(r"<[^>]*>", "", text)).replace("\u00ad", "")
    lines = (re.sub(r"\s+", " ", line).strip() for line in text.split("\n"))
    return "\n".join(line for line in lines if line)


def party_of(label: str) -> tuple[str, str]:
    name = label.replace("\u00ad", "").split(" (Bundestag")[0].strip()
    if name not in PARTIES:
        raise FormatError(f"unknown parliamentary group {name!r}")
    return PARTIES[name]


def looks_like_rejection(title: str, intro: str) -> bool:
    """True if parliament voted on a recommendation to REJECT a motion.

    In these votes a "yes" is a vote AGAINST the motion.
    """
    if "Beschlussempfehlung" not in title and not re.search(r"\bAblehnung (eine[sr]?|des|der)\b", title):
        return False
    return bool(re.search(
        r"Ablehnung (des Antrags|der Anträge)?[^.]{0,60}empf"        # "die Ablehnung empfohlen"
        r"|empf[^.]{0,80}(Ablehnung|abzulehnen)"
        r"|Antrag[^.]{0,120}(abgelehnt|angelehnt)"                   # the source has this typo
        r"|lehnte der Bundestag den Antrag"
        r"|Beschlussempfehlung[^.]{0,120}(ablehn|abzulehnen|Ablehnung)", intro))


def proposer_of(title: str, intro: str) -> str | None:
    """Which opposition group tabled the motion - only if the text names exactly one.

    From the most to the least specific wording. Names in brackets are members who
    voted differently from their group, not the authors.
    """
    text = re.sub(r"\([^)]*\)", "", intro)
    for text in (title,
                 " ".join(re.findall(r"\b(?:Antrag|Antrags|Anträge) (?:der|von) [^.,]{0,40}", text)),
                 " ".join(re.findall(r"\bFraktion [^.,]{0,30}|\b\w+-Fraktion|Linksfraktion", text)),
                 text):
        found = {key for pattern, key in PROPOSERS if re.search(pattern, text)}
        if found:
            return found.pop() if len(found) == 1 else None
    return None


def majority(counts: dict) -> str:
    """Position of a group: yes / no / abstain, or 'split' without an absolute majority."""
    cast = counts["yes"] + counts["no"] + counts["abstain"]
    if not cast:
        return "none"
    best = max(("yes", "no", "abstain"), key=lambda k: counts[k])
    return best if counts[best] * 2 > cast else "split"


def reading_of(title: str, intro: str, parties: list[dict]) -> str:
    """How a 'yes' has to be read: 'direct', 'inverted' or 'unclear'.

    'inverted' needs the wording AND a plausibility check: the group that tabled
    the motion must have voted against its rejection. Anything doubtful becomes
    'unclear', and the site then shows the raw votes with a note.
    """
    if not looks_like_rejection(title, intro):
        return "direct" if "Beschlussempfehlung" not in title else "recommendation"
    proposer = proposer_of(title, intro)
    if proposer is None:
        return "unclear"
    position = next((p["position"] for p in parties if p["key"] == proposer), None)
    return "inverted" if position == "no" else "unclear"


def count_votes(votes: list[dict]) -> list[dict]:
    table: dict[str, Counter] = {}
    names: dict[str, str] = {}
    for vote in votes:
        if vote["vote"] not in VOTES:
            raise FormatError(f"unknown vote {vote['vote']!r}")
        if not vote.get("fraction"):
            raise FormatError(f"vote {vote.get('id')} without parliamentary group")
        key, name = party_of(vote["fraction"]["label"])
        names[key] = name
        table.setdefault(key, Counter())[vote["vote"]] += 1
    parties = []
    for key, _ in PARTIES.values():  # fixed order; the site sorts by group size
        if key in table:
            counts = {v: table[key][v] for v in VOTES}
            parties.append({"key": key, "name": names[key], **counts, "position": majority(counts)})
    return parties


# Who a vote may concern in daily life. Entries in data/poll_texts.json name the groups and the
# effect; for votes that nobody has described yet, the topics give a first idea.
GROUPS = ("work", "self", "retired", "jobless", "study", "kids", "rent", "own", "car", "care",
          "young", "savings", "farm", "foreign", "insured", "all")
TOPIC_GROUPS = {
    "Arbeit und Beschäftigung": ["work"], "Bildung und Erziehung": ["kids", "study"], "Energie": ["own", "rent"],
    "Gesundheit": ["insured"], "Landwirtschaft und Ernährung": ["farm"], "Migration und Aufenthaltsrecht": ["foreign"],
    "Raumordnung, Bau- und Wohnungswesen": ["own", "rent"], "Soziale Sicherung": ["jobless", "retired"], "Verkehr": ["car"],
}


def concerns(poll_id: int, topics: list[str], texts: dict) -> dict:
    entry = texts.get(str(poll_id))
    if entry is None:
        return {"affects": sorted({g for t in topics for g in TOPIC_GROUPS.get(t, [])})}
    return {key: entry[key] for key in ("affects", "effect", "effect_en") if key in entry}


PROPOSER_NAMES = {"afd": ("der AfD", "the AfD"), "gruene": ("der Grünen", "the Greens"), "linke": ("der Linken", "The Left")}


def texts_of(poll_id: int, title: str, intro: str, reading: str, texts: dict) -> dict:
    """Titles in both languages, and the final reading.

    The source names a rejected motion after the rejection ("Keine Abschaffung ..."). Votes for
    and against the MOTION under such a title would be read the wrong way round. So a vote is
    only flipped if data/poll_texts.json says in neutral words what the motion demanded.
    """
    entry = texts.get(str(poll_id), {})
    if reading == "inverted":
        if "motion" in entry:
            german, english = PROPOSER_NAMES[proposer_of(title, intro)]
            return {"reading": reading, "title": f"{entry['motion']} (Antrag {german})",
                    "title_en": f"{entry['motion_en']} (motion by {english})", "source_title": title}
        print(f"::warning::poll {poll_id}: rejection without a motion text, add it to data/poll_texts.json: {title}")
        reading = "unclear"
    result = {"reading": reading, "title": title}
    if "title_en" in entry:
        result["title_en"] = entry["title_en"]
    return result


def build_poll(poll: dict, parties: list[dict], texts: dict | None = None) -> dict:
    title = re.sub(r"\s+", " ", plain(poll["label"]))
    intro = plain(poll["field_intro"])
    total = {v: sum(p[v] for p in parties) for v in VOTES}
    accepted = poll["field_accepted"]
    if accepted and total["yes"] <= total["no"]:
        # Impossible under any majority rule, so the flag in the source is wrong.
        # (The reverse is possible: more yes than no, but a qualified majority missed.)
        print(f"::warning::poll {poll['id']}: marked as accepted with {total}, shown as rejected")
        accepted = False
    slug = poll["abgeordnetenwatch_url"].split(".de", 1)[1]
    topics = [t["label"] for t in poll.get("field_topics") or []]
    return {
        "id": poll["id"],
        "date": poll["field_poll_date"],
        **texts_of(poll["id"], title, intro, reading_of(title, intro, parties), texts or {}),
        "summary": intro.split("\n")[0].replace(" (PDF)", ""),
        "accepted": accepted,
        "topics": topics,
        **concerns(poll["id"], topics, texts or {}),
        "total": total,
        "parties": parties,
        "url": AW_WEB + slug,
    }


def aw_list(path: str) -> list[dict]:
    """All pages of a list."""
    rows: list[dict] = []
    while True:
        page = fetch_json(f"{AW}/{path}&range_start={len(rows)}&range_end=1000")
        rows += page["data"]
        total = page["meta"]["result"]["total"]
        if len(rows) >= total or not page["data"]:
            return rows


def fetch_feed(name: str) -> list[dict]:
    root = ET.fromstring(fetch(f"{BUNDESTAG_RSS}/{name}.rss"))
    items = []
    for item in root.iter("item"):
        link = item.findtext("link") or ""
        if not link.startswith("https://www.bundestag.de/"):
            continue
        items.append({
            "title": plain(item.findtext("title")),
            "text": plain(item.findtext("description")),
            "url": link,
            "date": parsedate_to_datetime(item.findtext("pubDate")).date().isoformat(),
            "tags": [plain(c.text) for c in item.findall("category") if c.text],
        })
    if not items:
        raise FormatError(f"feed {name} has no usable entries")
    return items


KINDS = {"KleineAnfrage": "Kleine Anfrage", "GroßeAnfrage": "Große Anfrage", "GrosseAnfrage": "Große Anfrage"}


def news_item(item: dict) -> dict:
    """hib entries start with 'Topic/Kind ' in the text; the same words are the tags."""
    topic = item["tags"][0] if item["tags"] else "Bundestag"
    kind = item["tags"][1] if len(item["tags"]) > 1 else ""
    text = item["text"]
    prefix = "/".join(item["tags"])
    if prefix and text.startswith(prefix):
        text = text[len(prefix):].strip()
    return {"title": item["title"], "text": text, "url": item["url"], "date": item["date"],
            "topic": topic, "kind": KINDS.get(kind, kind)}


MONTHS = {m: i for i, m in enumerate(
    "Januar Februar März April Mai Juni Juli August September Oktober November Dezember".split(), 1)}


def session_item(item: dict) -> dict | None:
    """'Gesundheit: 74. Sitzung ... am Mittwoch, dem 13. Januar 2027, 16:00 Uhr - öffentlich'"""
    match = re.search(r"(\d{1,2})\.\s*(%s)\s*(\d{4})(?:,\s*(\d{1,2}[:.]\d{2}))?" % "|".join(MONTHS), item["title"])
    if not match:
        return None
    day, month, year, clock = match.groups()
    return {
        "committee": item["title"].split(":")[0].strip(),
        "title": item["title"],
        "date": f"{year}-{MONTHS[month]:02d}-{int(day):02d}",
        "time": (clock or "").replace(".", ":").zfill(5) if clock else "",
        "public": bool(re.search(r"(?<!nicht)(?<!nicht )\böffentlich", item["title"])),
        "url": item["url"],
    }


def update_votes(previous: dict | None) -> dict:
    polls = aw_list(f"polls?field_legislature={PARLIAMENT_PERIOD}&sort_by=field_poll_date&sort_direction=desc")
    # The API returns votes of the same day in changing order; a fixed one avoids empty commits.
    polls.sort(key=lambda p: (p["field_poll_date"], p["id"]), reverse=True)
    if len(polls) < 100:
        raise FormatError(f"only {len(polls)} polls, expected at least 100")

    def load_parties(poll: dict) -> list[dict]:
        votes = aw_list(f"votes?poll={poll['id']}")
        if not 500 <= len(votes) <= 700:
            raise FormatError(f"poll {poll['id']}: {len(votes)} votes")
        return count_votes(votes)

    # Corrections happen shortly after a vote: reload the last two weeks, reuse the rest.
    saved = previous or read_json(PARTIAL) or {}
    known = {p["id"]: p["parties"] for p in saved.get("polls", [])}
    recent = (date.today() - timedelta(days=14)).isoformat()
    fresh = [p for p in polls if p["field_poll_date"] >= recent or p["id"] not in known]
    for number, poll in enumerate(fresh):
        if number:
            time.sleep(AW_PAUSE)
        known[poll["id"]] = load_parties(poll)
        if previous is None:
            PARTIAL.write_text(json.dumps({"polls": [{"id": i, "parties": p} for i, p in known.items()]}), "utf-8")

    PARTIAL.unlink(missing_ok=True)
    # Titles, texts and the reading are rebuilt every time, only the counts are reused.
    texts = json.loads(POLL_TEXTS.read_text("utf-8"))
    return {"polls": [build_poll(p, known[p["id"]], texts) for p in polls]}


def update_news(previous: dict | None) -> dict:
    sessions = {}  # supplements repeat the same meeting: keep one entry, preferably with a time
    for s in filter(None, map(session_item, fetch_feed("tagesordnungen"))):
        old = sessions.get((s["committee"], s["date"]))
        if not old or (s["time"] and not old["time"]):
            sessions[s["committee"], s["date"]] = s
        elif s["public"]:
            old["public"] = True
    return {
        "news": [news_item(i) for i in fetch_feed("hib")],
        "sessions": sorted(sessions.values(), key=lambda s: (s["date"], s["time"])),
    }


# ---------------------------------------------------------------- economy

def eurostat(dataset: str, **filters: str) -> dict[str, float]:
    """One time series {period: value}. Fails if the filters select more than one."""
    query = urllib.parse.urlencode({"format": "JSON", "geo": "DE", **filters})
    data = fetch_json(f"{EUROSTAT}/{dataset}?{query}")
    if data.get("id", [None])[-1] != "time" or any(size != 1 for size in data["size"][:-1]):
        raise FormatError(f"{dataset} {filters}: not a single series, {data.get('id')} {data.get('size')}")
    periods = data["dimension"]["time"]["category"]["index"]
    series = {p: data["value"][str(i)] for p, i in periods.items() if str(i) in data["value"]}
    if len(series) < 8:
        raise FormatError(f"{dataset} {filters}: only {len(series)} values")
    return dict(sorted(series.items()))


def eurostat_table(dataset: str, by: str, **filters: str | list[str]) -> dict[str, dict[int, float]]:
    """Several yearly series at once: {item of the dimension `by`: {year: value}}."""
    query = urllib.parse.urlencode({"format": "JSON", "geo": "DE", **filters}, doseq=True)
    data = fetch_json(f"{EUROSTAT}/{dataset}?{query}")
    ids, sizes = data.get("id", []), data.get("size", [])
    if ids[-1:] != ["time"] or any(size != 1 for name, size in zip(ids, sizes) if name not in (by, "time")):
        raise FormatError(f"{dataset} {filters}: unexpected dimensions {ids} {sizes}")
    years = sorted(data["dimension"]["time"]["category"]["index"].items(), key=lambda e: e[1])
    result: dict[str, dict[int, float]] = {}
    for item, row in data["dimension"][by]["category"]["index"].items():
        cells = {int(year): data["value"].get(str(row * len(years) + column)) for year, column in years}
        result[item] = {year: value for year, value in cells.items() if value is not None}
    return result


def rolling_year(series: dict[str, float]) -> dict[str, float]:
    """Sum of four consecutive quarters - removes seasonal effects such as Christmas pay."""
    keys = list(series)
    numbers = [int(k[:4]) * 4 + int(k[-1]) for k in keys]
    return {keys[i]: sum(series[k] for k in keys[i - 3:i + 1])
            for i in range(3, len(keys)) if numbers[i] - numbers[i - 3] == 3}


def quarter_of(month: str) -> str:
    return f"{month[:4]}-Q{(int(month[5:7]) + 2) // 3}"


def quarterly_mean(months: dict[str, float]) -> dict[str, float]:
    groups: dict[str, list[float]] = {}
    for month, value in months.items():
        groups.setdefault(quarter_of(month), []).append(value)
    return {q: sum(v) / 3 for q, v in groups.items() if len(v) == 3}


def add_new_pension_value(file: dict) -> dict:
    """The ordinance for each 1 July has a predictable address; add missing years."""
    last = int(file["values"][-1]["from"][:4])
    today = date.today()
    for year in range(last + 1, today.year + (1 if today.month >= 7 else 0)):
        url = f"https://www.gesetze-im-internet.de/rwbestv_{year}/__1.html"
        try:
            text = plain(fetch(url).decode("iso-8859-1"))
        except urllib.error.HTTPError as e:
            print(f"::warning::pension value for {year} not found ({e.code}), add it to data/rentenwert.json")
            break
        match = re.search(rf"aktuelle Rentenwert beträgt ab dem 1\. Juli {year} (\d+,\d\d) Euro", text)
        if not match:
            raise FormatError(f"no pension value in {url}")
        value = float(match[1].replace(",", "."))
        before = file["values"][-1]["euro"]
        if not before <= value < before * 1.1:
            raise FormatError(f"implausible pension value {value} for {year}")
        file["values"].append({"from": f"{year}-07-01", "euro": value})
        write_pension_file(file)
    return file


def write_pension_file(file: dict) -> None:
    rows = ",\n".join(f'  {{"from": "{v["from"]}", "euro": {v["euro"]:.2f}}}' for v in file["values"])
    note = json.dumps(file["note"], ensure_ascii=False)
    RENTENWERT.write_text(f'{{\n "note": {note},\n "values": [\n{rows}\n ]\n}}\n', "utf-8", newline="\n")


def pension_by_quarter(values: list[dict], quarters: list[str]) -> dict[str, float]:
    """Pension value in force in each quarter (changes always on 1 July = start of Q3)."""
    result = {}
    for quarter in quarters:
        valid = [v["euro"] for v in values if quarter_of(v["from"]) <= quarter]
        if valid:
            result[quarter] = valid[-1]
    return result


def index_to(series: dict[str, float], base: str) -> dict[str, float]:
    return {k: round(100 * v / series[base], 1) for k, v in series.items() if k >= base}


def update_economy(previous: dict | None) -> dict:
    since_q, since_m = f"{START_YEAR}-Q1", f"{START_YEAR}-01"
    jobs = {
        "growth": lambda: eurostat("namq_10_gdp", unit="CLV_PCH_PRE", s_adj="SCA", na_item="B1GQ", sinceTimePeriod=since_q),
        "gdp": lambda: eurostat("namq_10_gdp", unit="CLV_I20", s_adj="SCA", na_item="B1GQ", sinceTimePeriod=since_q),
        "wages": lambda: eurostat("namq_10_gdp", unit="CP_MEUR", s_adj="NSA", na_item="D11", sinceTimePeriod=since_q),
        "profits": lambda: eurostat("namq_10_gdp", unit="CP_MEUR", s_adj="NSA", na_item="B2A3G", sinceTimePeriod=since_q),
        "employees": lambda: eurostat("namq_10_pe", unit="THS_PER", s_adj="NSA", na_item="SAL_DC", sinceTimePeriod=since_q),
        "prices": lambda: eurostat("prc_hicp_minr", unit="I25", coicop18="TOTAL", sinceTimePeriod=since_m),
        "inflation": lambda: eurostat("prc_hicp_minr", unit="RCH_A", coicop18="TOTAL", sinceTimePeriod=since_m),
        "labour": agency_months,
        # Survey of companies: all vacancies, also those the employment agency never hears of
        "all_vacancies": lambda: eurostat("jvs_q_nace2", s_adj="NSA", nace_r2="A-S", sizeclas="TOTAL", indic_em="JOBVAC", sinceTimePeriod=since_q),
        **{f"year_{name}": job for name, job in income_year_jobs().items()},
    }
    with ThreadPoolExecutor(4) as pool:
        futures = {name: pool.submit(job) for name, job in jobs.items()}
        raw = {name: future.result() for name, future in futures.items()}

    wages, profits, employees = (rolling_year(raw[k]) for k in ("wages", "profits", "employees"))
    prices = rolling_year(quarterly_mean(raw["prices"]))
    quarters = [q for q in wages if q in profits and q in employees and q in prices]
    base = f"{START_YEAR}-Q4"  # four quarters ending here = the whole start year
    if base not in quarters:
        raise FormatError(f"start period {base} is missing")

    pension_file = add_new_pension_value(json.loads(RENTENWERT.read_text("utf-8")))
    first = f"{START_YEAR}-Q1"
    pension_q = pension_by_quarter(pension_file["values"], [q for q in raw["wages"] if q >= first])
    pensions = rolling_year(pension_q)

    income = {
        "wages": index_to({q: wages[q] / employees[q] for q in quarters}, base),
        "pensions": index_to({q: pensions[q] for q in quarters}, base),
        "profits": index_to({q: profits[q] for q in quarters}, base),
        "prices": index_to({q: prices[q] for q in quarters}, base),
    }

    return {
        "growth": [{"period": k, "value": v} for k, v in raw["growth"].items()],
        "gdp_index": [{"period": k, "value": v} for k, v in index_to(raw["gdp"], f"{START_YEAR}-Q1").items()],
        "inflation": [{"period": k, "value": v} for k, v in raw["inflation"].items()],
        "income": [{"period": q, **{k: s[q] for k, s in income.items()}} for q in quarters],
        "income_years": income_years({k[5:]: v for k, v in raw.items() if k.startswith("year_")}, pension_file["values"]),
        "income_billion": income_billion({k[5:]: v for k, v in raw.items() if k.startswith("year_")}),
        "turnover_split": turnover_split({k[5:]: v for k, v in raw.items() if k.startswith("year_")}),
        "gdp_years": gdp_years(raw["year_gdp"]),
        "pension_value": pension_file["values"],
        "labour": [row for row in raw["labour"] if row["period"] >= since_m],
        "all_vacancies": [{"period": k, "value": v} for k, v in raw["all_vacancies"].items()],
    }


def income_year_jobs() -> dict:
    since = {"sinceTimePeriod": str(START_YEAR)}
    return {
        "wages": lambda: eurostat_table("nama_10_gdp", "na_item", unit="CP_MEUR", na_item="D11", **since)["D11"],
        "employees": lambda: eurostat_table("nama_10_pe", "na_item", unit="THS_PER", na_item="SAL_DC", **since)["SAL_DC"],
        # Net operating surplus: after depreciation. Corporations only, because the surplus of
        # households is mostly the rent that home owners save.
        "profits": lambda: eurostat_table("nasa_10_nf_tr", "sector", unit="CP_MEUR", direct="PAID", na_item="B2A3N",
                                          sector=["S11", "S12"], **since),
        # What the same corporations take in, and what they pay for staff and wear; traders count with their margin only
        **{name: lambda item=item, direct=direct: eurostat_table("nasa_10_nf_tr", "sector", unit="CP_MEUR", direct=direct, na_item=item, sector=["S11", "S12"], **since)
           for name, item, direct in (("turnover", "P1", "RECV"), ("pay", "D1", "PAID"), ("wear", "P51C", "RECV"))},
        # Balance of payments: what German companies earn with their subsidiaries abroad, paid out or kept there
        "abroad": lambda: eurostat_table("bop_c6_a", "bop_item", currency="MIO_EUR", sector10="S1", sectpart="S1", partner="WRL_REST",
                                         stk_flow="CRE", bop_item="D4S__D__F5", **since)["D4S__D__F5"],
        "prices": lambda: eurostat_table("prc_hicp_aind", "coicop", unit="INX_A_AVG", coicop="CP00", **since)["CP00"],
        # Statutory pensions, pensions of civil servants, and those of widows and orphans; published a year later
        "pensions_paid": lambda: eurostat_table("gov_10a_exp", "cofog99", unit="MIO_EUR", sector="S13", na_item="D62", cofog99=["GF1002", "GF1003"], **since),
        "gdp": lambda: {"person": eurostat_table("nama_10_pc", "unit", na_item="B1GQ", unit="CLV20_EUR_HAB", **since)["CLV20_EUR_HAB"],
                        "total": eurostat_table("nama_10_gdp", "unit", na_item="B1GQ", unit="CLV_I20", **since)["CLV_I20"]},
    }


def both_sectors(table: dict) -> dict[int, float]:
    """Companies and banks together."""
    return {y: v + table["S12"][y] for y, v in table["S11"].items() if y in table["S12"]}


def corporate_profits(surplus: dict, abroad: dict[int, float]) -> tuple[dict[int, float], dict[int, float]]:
    """Profits of all corporations: earned in Germany, and together with those of their subsidiaries abroad."""
    home = both_sectors(surplus)
    return home, {y: v + abroad[y] for y, v in home.items() if y in abroad}


def income_years(raw: dict, pension_values: list[dict]) -> list[dict]:
    """Yearly index, 2015 = 100, in current prices. Wages and profits both per employee, so that
    more jobs do not look like higher profits. The pages divide by `prices` for purchasing power."""
    home, world = corporate_profits(raw["profits"], raw["abroad"])
    turnover = both_sectors(raw["turnover"])
    pensions = pension_by_quarter(pension_values, [f"{y}-Q{q}" for y in raw["wages"] for q in range(1, 5)])
    series = {
        "wages": {y: v / raw["employees"][y] for y, v in raw["wages"].items() if y in raw["employees"]},
        "pensions": {y: sum(pensions[f"{y}-Q{q}"] for q in range(1, 5)) for y in raw["wages"]},
        "profits": {y: v / raw["employees"][y] for y, v in home.items() if y in raw["employees"]},
        "profits_world": {y: v / raw["employees"][y] for y, v in world.items() if y in raw["employees"]},
        "turnover": {y: v / raw["employees"][y] for y, v in turnover.items() if y in raw["employees"]},
        "prices": raw["prices"],
    }
    years = [y for y in sorted(raw["wages"]) if all(y in s for s in series.values())]
    if years[:1] != [START_YEAR] or len(years) < 10:
        raise FormatError(f"yearly income: only {years}")
    return [{"period": str(y), **{key: round(100 * s[y] / s[START_YEAR], 1) for key, s in series.items()}} for y in years]


def income_billion(raw: dict) -> list[dict]:
    """How large they are: all wages, profits and pensions in billions of euros, in current prices."""
    world = corporate_profits(raw["profits"], raw["abroad"])[1]
    paid = raw["pensions_paid"]
    years = [y for y in sorted(raw["wages"]) if all(y in s for s in (world, raw["employees"], raw["prices"]))]
    if not all(y in paid["GF1002"] and y in paid["GF1003"] for y in years[:-2]):
        raise FormatError(f"pensions paid: only {sorted(paid['GF1002'])}")
    return [{
        "period": str(y), "wages": round(raw["wages"][y] / 1000, 1), "profits": round(world[y] / 1000, 1),
        "pensions": round((paid["GF1002"][y] + paid["GF1003"][y]) / 1000, 1) if y in paid["GF1002"] and y in paid["GF1003"] else None,
        "employees": round(raw["employees"][y] / 1000, 2),
    } for y in years]


def turnover_split(raw: dict) -> dict:
    """Where the turnover of corporations in Germany goes, in percent. What is left at the end is the profit."""
    parts = {name: both_sectors(raw[key]) for name, key in (("turnover", "turnover"), ("wages", "pay"), ("wear", "wear"), ("profit", "profits"))}
    year = max(y for y in parts["turnover"] if all(y in s for s in parts.values()))
    share = {name: round(parts[name][year] / parts["turnover"][year] * 100, 1) for name in ("wages", "wear", "profit")}
    # The rest: materials, energy, services, and taxes on production less subsidies
    return {"year": year, "turnover": round(parts["turnover"][year] / 1000, 1), "purchases": round(100 - sum(share.values()), 1), **share}


def gdp_years(raw: dict) -> list[dict]:
    """GDP after inflation, 2015 = 100, for the country and per inhabitant."""
    total, person = raw["total"], raw["person"]
    return [{"period": str(y), "total": round(100 * total[y] / total[START_YEAR], 1), "person": round(100 * person[y] / person[START_YEAR], 1)}
            for y in sorted(total) if y in person]


# ---------------------------------------------------------------- shares and profits

def parse_shares(text: str) -> dict[int, float]:
    """Yearly average of German share prices, without dividends."""
    rows = [r for r in csv.DictReader(io.StringIO(text)) if (r["REF_AREA"], r["MEASURE"], r["FREQ"]) == ("DEU", "SHARE", "A")]
    values = {int(r["TIME_PERIOD"]): float(r["OBS_VALUE"]) for r in rows if r["OBS_VALUE"]}
    if len(values) != len(rows) or START_YEAR not in values:
        raise FormatError(f"OECD shares: {len(rows)} rows for {sorted(values)}")
    return values


def update_shares(previous: dict | None) -> dict:
    jobs = income_year_jobs()
    shares = parse_shares(fetch(f"{OECD_SHARES}?startPeriod={START_YEAR}&format=csvfile").decode("utf-8-sig"))
    return build_shares(jobs["profits"](), jobs["abroad"](), jobs["prices"](), shares)


def build_shares(surplus: dict, abroad: dict[int, float], prices: dict[int, float], shares: dict[int, float]) -> dict:
    """Index, 2015 = 100, in current prices. Profits of all corporations together, not per employee.
    `home_billion` and `abroad_billion` are the same profits in billions of euros."""
    home, world = corporate_profits(surplus, abroad)
    series = {"shares": shares, "prices": prices, "home": home, "world": world}
    years = [y for y in sorted(shares) if y >= START_YEAR and all(y in s for s in series.values())]
    if years[:1] != [START_YEAR] or len(years) < 10:
        raise FormatError(f"shares and profits: only {years}")
    return {
        "years": years, **{name: [round(100 * s[y] / s[START_YEAR], 1) for y in years] for name, s in series.items()},
        "home_billion": [round(home[y] / 1000, 1) for y in years], "abroad_billion": [round(abroad[y] / 1000, 1) for y in years],
    }


# ---------------------------------------------------------------- generations and pensions

LINK_YEAR = 1991  # until then West Germany, from then on Germany
MARK = 1.95583


def yearly_prices(text: str) -> dict[int, float]:
    """Average consumer prices of complete years from the monthly CSV of the Bundesbank."""
    months: dict[int, list[float]] = {}
    for row in csv.reader(io.StringIO(text)):
        if len(row) > 1 and re.fullmatch(r"\d{4}-\d\d", row[0]) and re.fullmatch(r"[\d.]+", row[1]):
            months.setdefault(int(row[0][:4]), []).append(float(row[1]))
    return {year: sum(values) / 12 for year, values in months.items() if len(values) == 12}


def at_once(jobs: dict) -> dict:
    with ThreadPoolExecutor(4) as pool:
        futures = {name: pool.submit(job) for name, job in jobs.items()}
        return {name: future.result() for name, future in futures.items()}


@cache  # two files need it in one run
def long_comparison() -> dict:
    since = {"sinceTimePeriod": str(LINK_YEAR)}
    raw = at_once({
        "person": lambda: eurostat_table("nama_10_pc", "unit", na_item="B1GQ", unit="CLV20_EUR_HAB", **since)["CLV20_EUR_HAB"],
        "gdp": lambda: eurostat_table("nama_10_gdp", "unit", na_item="B1GQ", unit="CLV_I20", **since)["CLV_I20"],
        "people": lambda: eurostat_table("nama_10_pe", "na_item", unit="THS_PER", na_item=["EMP_DC", "SAL_DC"], **since),
        # National currency: in CP_MEUR the years before 1999 swing with the exchange rate of the mark
        "accounts": lambda: eurostat_table("nama_10_gdp", "na_item", unit="CP_MNAC", na_item=["B1GQ", "D1", "D11", "D2", "D3"], **since),
        "national": lambda: eurostat_table("nasa_10_nf_tr", "na_item", unit="CP_MNAC", direct="RECV", sector="S1", na_item=["B2A3N", "B1NQ", "B5N"], **since),
        "prices": lambda: yearly_prices(fetch(BUNDESBANK_PRICES).decode("utf-8-sig")),
    })
    west = json.loads(LONG_SERIES.read_text("utf-8"))
    values = west["pension_value"] + json.loads(RENTENWERT.read_text("utf-8"))["values"]
    return build_long(west, values, **raw)


def update_generations(previous: dict | None) -> dict:
    ages = eurostat_table("demo_pjan", "age", geo="DE_TOT", sex="T", unit="NR")  # with East Germany from the start
    return {"people": build_people(ages, json.loads(PROJECTION.read_text("utf-8"))), "long": long_comparison()}


def build_people(ages: dict[str, dict[int, float]], projection: dict) -> dict:
    """Young and old people per 100 of working age at the end of each year; later years from the projection."""
    def quota(year: int, limit: int) -> tuple[float, float]:
        group = lambda first, end: sum(ages[f"Y{a}" if a else "Y_LT1"][year + 1] for a in range(first, end))  # noqa: E731
        young, work = group(0, 20), group(20, limit)
        return round(young / work * 100, 1), round((ages["TOTAL"][year + 1] - young - work) / work * 100, 1)

    known = [y - 1 for y in sorted(ages["TOTAL"]) if all(y in ages[a] for a in ("Y_LT1", "Y1", "Y19", "Y20", "Y66"))]
    if known != list(range(1959, known[-1] + 1)) or known[-1] < projection["years"][0]:
        raise FormatError(f"population by age: {known[:1]} to {known[-1:]}")
    known = known[1:]
    future = [i for i, y in enumerate(projection["years"]) if y > known[-1]]
    result: dict = {"years": known + [projection["years"][i] for i in future], "last_known": known[-1]}
    for age in ("65", "67"):
        past = [quota(y, int(age)) for y in known]
        source = projection[age]
        for n, group in enumerate(("young", "old")):
            step = source[group][future[0]] - past[-1][n]
            if abs(step) > 3:
                raise FormatError(f"projection does not fit the population: {age} {group} {step:+.1f}")
        result[age] = {"young": [q[0] for q in past] + [source["young"][i] for i in future],
                       "old": [q[1] for q in past] + [source["old"][i] for i in future], "low": source["low"], "high": source["high"]}
    return result


def build_long(west: dict, pension_values: list[dict], person: dict, gdp: dict, people: dict, accounts: dict, prices: dict, national: dict) -> dict:
    """Index since 1970 = 100 after inflation, West Germany joined to Germany in 1991; labour share in percent.

    Since 1991 the growth of Germany counts, so the union itself makes no jump.
    """
    old = {key: dict(zip(west["years"], west[key], strict=True)) for key in ("gdp_person", "gdp_worker", "wage", "prices", "labour_share", "pension", "profit")}
    old["profit_total"] = {y: v * n for y, v, n in zip(west["years"], west["profit"], west["employees"], strict=True)}
    years = [y for y in sorted(accounts["D11"]) if all(y in s for s in (person, gdp, people["EMP_DC"], people["SAL_DC"], accounts["D1"], accounts["B1GQ"], prices))]
    if years != list(range(LINK_YEAR, years[-1] + 1)) or len(years) < 30:
        raise FormatError(f"long comparison: {years[:1]} to {years[-1:]}")
    halves = pension_by_quarter(pension_values, [f"{y}-Q{q}" for y in years for q in (1, 3)])
    new = {
        "gdp_person": person,
        "gdp_worker": {y: gdp[y] / people["EMP_DC"][y] for y in years},
        "wage": {y: accounts["D11"][y] / people["SAL_DC"][y] for y in years},
        "prices": prices,
        "pension": {y: halves[f"{y}-Q1"] + halves[f"{y}-Q3"] for y in years},
    }
    # Pay of the self-employed counts like that of employees; output without taxes on products and production
    # Profits, interest and rents of the whole economy per employee, after depreciation: the net surplus without
    # the pay of the self-employed, plus income from abroad less what flows out. Before 1995 from the file.
    def profit(year: int) -> float:
        if str(year) in west["profit_germany"]:
            return west["profit_germany"][str(year)]
        employees = people["SAL_DC"][year]
        own_pay = accounts["D1"][year] / employees * (people["EMP_DC"][year] - employees)
        return (national["B2A3N"][year] - own_pay + national["B5N"][year] - national["B1NQ"][year]) / employees

    new["profit"] = {y: profit(y) for y in years}
    new["profit_total"] = {y: v * people["SAL_DC"][y] for y, v in new["profit"].items()}
    # Euros a month as they were paid: West Germany until 1990, then all of Germany, where wages were lower
    month = {
        "wage": {y: new["wage"][y] * 1000 / 12 if y in years else old["wage"][y] / MARK / 12 for y in west["years"][:-1] + years},
        "pension": {y: new["pension"][y] / 2 * 45 if y in years else old["pension"][y] / MARK / 12 for y in west["years"][:-1] + years},
    }
    share = {y: 100 * accounts["D1"][y] / people["SAL_DC"][y] * people["EMP_DC"][y] / (accounts["B1GQ"][y] - accounts["D2"][y] + accounts["D3"][y]) for y in years}
    first = west["years"][0]

    def growth(key: str, year: int) -> float:
        if year <= LINK_YEAR:
            return old[key][year] / old[key][first]
        return old[key][LINK_YEAR] / old[key][first] * new[key][year] / new[key][LINK_YEAR]

    every = [y for y in west["years"] if y < LINK_YEAR] + years
    real = lambda key, y: round(100 * growth(key, y) / (1 if key.startswith("gdp") else growth("prices", y)), 1)  # noqa: E731
    return {"years": every, **{key: [real(key, y) for y in every] for key in ("gdp_person", "gdp_worker", "wage", "pension", "profit", "profit_total")},
            "prices": [round(100 * growth("prices", y), 1) for y in every],
            **{f"{key}_month": [round(values[y] * growth("prices", years[-1]) / growth("prices", y)) for y in every] for key, values in month.items()},
            "labour_share": [round(old["labour_share"][y] if y < LINK_YEAR else share[y], 1) for y in every]}


# ---------------------------------------------------------------- work

GERMAN_MONTHS = ("Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember")
OCCUPATION_GROUPS = {  # area -> group -> two-digit occupations of ISCO-08; names on the pages
    "office": {"office": "11 12 24 33 41 43 44", "technology": "13 21 31", "it": "25 35"},
    "service": {"sales": "14 42 51 52 94", "health": "22 32 53", "education": "23", "social": "26 34", "cleaning": "91 96", "security": "54 01 02 03"},
    "craft": {"craft": "71 72 73 74 75", "industry": "81 82 83 93"},
    "farming": {"farming": "61 62 92"},
}
PROJECTIONS = {"none": "NMIGR", "middle": "BSL", "high": "HMIGR"}  # Eurostat, EUROPOP2025: without, medium and high net migration
OUTLOOK_END = 2050
MARKET_START = "2000-Q1"  # earlier vacancies are not in the adjusted series
SOFTWARE = ("434", "Softwareentwicklung und Programmierung")  # occupation group of KldB 2010
SOFTWARE_START = "2023-11"
SOFTWARE_LAG = 3  # months; when the latest table is older, its address has probably changed


def next_month(month: str) -> str:
    year, number = int(month[:4]), int(month[5:])
    return f"{year + number // 12}-{number % 12 + 1:02d}"


def parse_agency(text: str, column: str) -> dict[str, int]:
    """One column of a monthly table of the employment agency: {2026-11: value}."""
    rows = list(csv.reader(io.StringIO(text), delimiter=";"))
    head = next((i for i, r in enumerate(rows) if r and r[0] == "Berichtsmonat"), None)
    if head is None or column not in rows[head] or not any(r[:1] == ["Region:"] and r[1].strip() == "Deutschland" for r in rows[:head]):
        raise FormatError(f"employment agency: no column {column!r} for Germany")
    values = {}
    for row in rows[head + 1:]:
        name = row[0].split() if row else []
        if len(name) != 2 or name[0] not in GERMAN_MONTHS:
            break  # end of the table
        values[f"{name[1]}-{GERMAN_MONTHS.index(name[0]) + 1:02d}"] = int(row[rows[head].index(column)])
    if len(values) < 200:
        raise FormatError(f"employment agency: only {len(values)} months of {column}")
    return dict(sorted(values.items()))


@cache  # three files need it in one run
def agency_table(name: str, column: str) -> dict[str, int]:
    return parse_agency(fetch(AGENCY + name).decode("utf-8-sig"), column)


def agency_months() -> list[dict]:
    """Unemployed people and registered vacancies per month since 2007, unadjusted."""
    unemployed, vacancies = agency_table("EckwerteZeitreiheALOD", "Arbeitslose"), agency_table("EckwerteZeitreiheSTEAD", "Bestand Arbeitsstellen")
    return [{"period": m, "unemployed": v, "vacancies": vacancies[m]} for m, v in unemployed.items() if m in vacancies]


def parse_quarters(text: str) -> dict[str, float]:
    """Quarterly CSV of the Bundesbank: {1991-Q1: persons}."""
    rows = [r for r in csv.reader(io.StringIO(text)) if len(r) > 1]
    unit = next((r[1] for r in rows if r[0] == "unit multiplier"), "").lower()
    factor = {"one": 1, "thousands": 1000}.get(unit)
    values = {r[0]: float(r[1]) for r in rows if re.fullmatch(r"\d{4}-Q[1-4]", r[0]) and r[1] not in ("", ".")}
    if not factor or len(values) < 100:
        raise FormatError(f"Bundesbank labour market: unit {unit!r}, {len(values)} quarters")
    return {q: v * factor for q, v in values.items()}


def update_work(previous: dict | None) -> dict:
    year = {"unit": "PC", "sex": "T"}
    raw = at_once({
        "employed": lambda: eurostat("namq_10_pe", unit="THS_PER", s_adj="SCA", na_item="EMP_DC"),
        "unemployed": lambda: parse_quarters(fetch(BUNDESBANK_LABOUR.format("UNE.UBA000.A0000.A01")).decode("utf-8-sig")),
        "vacancies": lambda: parse_quarters(fetch(BUNDESBANK_LABOUR.format("VAC.VBA000.A0000.A00")).decode("utf-8-sig")),
        "months": agency_months,
        "insured": lambda: agency_table("EckwerteZeitreiheBSTD", "Sozialversicherungspflichtig Beschäftigte"),
        "survey": lambda: eurostat("jvs_q_nace2", s_adj="NSA", nace_r2="A-S", sizeclas="TOTAL", indic_em="JOBVAC", sinceTimePeriod=f"{START_YEAR}-Q1"),
        # Hours a year per person, all the hours of a year, and the usual week of people aged 20 to 64
        "hours": lambda: eurostat_table("nama_10_a10_e", "unit", nace_r2="TOTAL", na_item="EMP_DC", unit=["THS_PER", "THS_HW"], sinceTimePeriod=str(LINK_YEAR)),
        "week_old": lambda: eurostat_table("lfsa_ewhuna", "worktime", nace_r1="TOTAL", wstatus="EMP", age="Y20-64", sex="T", worktime=["FT", "PT"]),
        "week": lambda: eurostat_table("lfsa_ewhun2", "worktime", nace_r2="TOTAL", wstatus="EMP", age="Y20-64", sex="T", worktime=["FT", "PT"]),
        "part_time": lambda: eurostat_table("lfsa_eppga", "sex", age="Y15-64", **year)["T"],
        "occupations": lambda: eurostat_table("lfsa_egai2d", "isco08", sex="T", age="Y_GE15", unit="THS_PER", sinceTimePeriod="2021"),
        "rates": lambda: eurostat_table("lfsa_ergan", "age", citizen="TOTAL", sinceTimePeriod=str(START_YEAR), **year),
        "migration": lambda: eurostat_table("demo_gind", "indic_de", indic_de="CNMIGRAT", sinceTimePeriod=str(START_YEAR))["CNMIGRAT"],
        **{f"people_{name}": lambda code=code: eurostat_table("proj_25np", "age", sex="T", unit="PER", projection=code, untilTimePeriod=str(OUTLOOK_END + 1))
           for name, code in PROJECTIONS.items()},
    })
    west = json.loads(LONG_SERIES.read_text("utf-8"))
    return {
        "market": build_market(raw["employed"], raw["unemployed"], raw["vacancies"]),
        "latest": build_latest(raw["months"], raw["insured"], raw["survey"]),
        "hours": build_hours(west["hours"], raw["hours"], raw["week_old"], raw["week"], raw["part_time"]),
        "occupations": build_occupations(raw["occupations"], json.loads(AUTOMATION.read_text("utf-8"))),
        "outlook": build_outlook(raw["hours"]["THS_PER"], raw["rates"], {name: raw[f"people_{name}"] for name in PROJECTIONS}, raw["migration"]),
    }


def build_market(employed: dict, unemployed: dict, vacancies: dict) -> list[dict]:
    """Everyone at work, unemployed and registered vacancies per quarter, seasonally adjusted."""
    quarters = [q for q in sorted(employed) if q >= MARKET_START and q in unemployed and q in vacancies]
    numbers = [int(q[:4]) * 4 + int(q[-1]) for q in quarters]
    if quarters[:1] != [MARKET_START] or numbers != list(range(numbers[0], numbers[0] + len(numbers))):
        raise FormatError(f"labour market: gaps between {quarters[:1]} and {quarters[-1:]}")
    rows = [{"period": q, "employed": round(employed[q] * 1000), "unemployed": round(unemployed[q]), "vacancies": round(vacancies[q])} for q in quarters]
    for row in rows:
        if not 35e6 < row["employed"] < 55e6 or not 1.5e6 < row["unemployed"] < 6e6 or not 1e5 < row["vacancies"] < 2e6:
            raise FormatError(f"labour market: implausible {row}")
    return rows


def build_latest(months: list[dict], insured: dict[str, int], survey: dict[str, float]) -> dict:
    now, before = months[-1], months[-13]
    month, quarter = max(insured), max(survey)
    return {**now, "year_ago": {k: before[k] for k in ("unemployed", "vacancies")}, "insured": {"period": month, "value": insured[month]},
            "all_vacancies": {"period": quarter, "value": survey[quarter]}}


def build_hours(west: list[float], volume: dict, week_old: dict, week: dict, part_time: dict[int, float]) -> dict:
    """Hours a year per person at work: West Germany from 1970, all of Germany from 1991."""
    people, hours = volume["THS_PER"], volume["THS_HW"]
    years = [y for y in sorted(hours) if y in people]
    first = LINK_YEAR - len(west)
    if first != 1970 or years != list(range(LINK_YEAR, years[-1] + 1)):
        raise FormatError(f"working hours: {years[:1]} to {years[-1:]}")
    week = {kind: {**week_old[kind], **week[kind]} for kind in ("FT", "PT")}  # the newer classification counts from 2008 on
    weeks = [y for y in sorted(week["FT"]) if y in week["PT"] and y in part_time]
    if weeks != list(range(weeks[0], weeks[-1] + 1)) or weeks[0] > 1995:
        raise FormatError(f"hours a week: {weeks}")
    return {"years": list(range(first, LINK_YEAR)) + years, "person": [round(h) for h in west] + [round(hours[y] / people[y]) for y in years],
            "total": {"years": years, "billion": [round(hours[y] / 1e6, 1) for y in years]},
            "week": {"years": weeks, "full": [week["FT"][y] for y in weeks], "part": [week["PT"][y] for y in weeks], "share": [part_time[y] for y in weeks]}}


def build_occupations(table: dict[str, dict[int, float]], automation: dict) -> dict:
    """People at work by what they do, in thousands; those without an answer are left out.

    `automatable`: share of tasks that machines or programs could do, the average of the occupations in a group
    weighted by the people who work in them.
    """
    year = max(table["TOTAL"])
    value = lambda code: table.get(f"OC{code}", {}).get(year, 0)  # noqa: E731
    segments = automation["segments"]
    share = lambda code: statistics.mean(segments[s] for s in automation["occupations"][code])  # noqa: E731

    def average(codes: list[str]) -> float:
        return round(sum(value(c) * share(c) for c in codes) / sum(map(value, codes)), 1)

    areas = [{"key": area, "groups": [{"key": key, "value": round(sum(map(value, codes.split()))), "automatable": average(codes.split())} for key, codes in groups.items()]}
             for area, groups in OCCUPATION_GROUPS.items()]
    total = sum(g["value"] for a in areas for g in a["groups"])
    known = table["TOTAL"][year] - table.get("NRP", {}).get(year, 0)
    if abs(total / known - 1) > 0.005:  # a new or missing occupation
        raise FormatError(f"occupations {year}: groups add up to {total} of {known}")
    return {"year": year, "total": total, "automation_year": automation["year"], "areas": areas}


AGE_GROUPS = [(a, a + 4) for a in range(15, 75, 5)]


def build_outlook(employed: dict[int, float], rates: dict[str, dict[int, float]], people: dict[str, dict], migration: dict[int, float]) -> dict:
    """An estimate: how many would be at work if each age group worked as much as today.

    Population of the projections by age times today's employment rate of that age; the result moves the
    actual number of the last year. `later` is the gain if the rise among those aged 60 to 69 went on half as fast for ten years.
    """
    last = max(y for y in employed if all(y in rates[f"Y{a}-{b}"] for a, b in AGE_GROUPS))
    count = lambda name, year, a, b: sum((people[name][f"Y{n}"][year] + people[name][f"Y{n}"][year + 1]) / 2 for n in range(a, b + 1))  # noqa: E731
    workers = lambda name, year, year_of_rates=last: sum(rates[f"Y{a}-{b}"][year_of_rates] / 100 * count(name, year, a, b) for a, b in AGE_GROUPS)  # noqa: E731
    years = list(range(last, OUTLOOK_END + 1))
    at_work = {name: [round(employed[last] * workers(name, y) / workers(name, last)) for y in years] for name in PROJECTIONS}
    turning = lambda age: sum(people["none"][f"Y{age}"][y] for y in range(last + 1, last + 11))  # noqa: E731
    older = sum((rates[f"Y{a}-{b}"][last] - rates[f"Y{a}-{b}"][last - 10]) / 200 * count("middle", last + 10, a, b) for a, b in ((60, 64), (65, 69)))
    past = [y for y in sorted(employed) if y <= last]
    return {"last_known": last, "past": {"years": past, "values": [round(employed[y]) for y in past]}, "years": years, **at_work,
            "leaving": round(turning(66) / 1000), "entering": round(turning(19) / 1000), "later": round(older / 1000),
            "migration": {"year": max(migration), "value": round(migration[max(migration)])}}


def parse_occupations(file: bytes, month: str, total: dict[str, int]) -> dict:
    """Unemployed people and vacancies for software development from the monthly Excel table (sheet 1.1, Germany)."""
    with zipfile.ZipFile(io.BytesIO(file)) as book:
        rows = sheet_rows(book, "1.1")
    month_of = lambda cell: (date(1899, 12, 30) + timedelta(days=int(cell))).isoformat()[:7] if cell and cell.isdigit() else None  # noqa: E731  Excel counts days
    head = next((i for i, r in enumerate(rows[:30]) if r.get("D") == "Arbeitslose" and r.get("L") == "Gemeldete Arbeitsstellen"), None)
    if head is None or not any(r.get("A") == "Deutschland" for r in rows[:head]) or (rows[head + 1].get("D"), rows[head + 1].get("L")) != ("Bestand", "Bestand"):
        raise FormatError(f"occupations {month}: unexpected columns")
    if (month_of(rows[head + 2].get("D")), month_of(rows[head + 2].get("L"))) != (month, month):
        raise FormatError(f"occupations {month}: table is for another month")

    def values(*name: str) -> dict[str, int]:
        found = [r for r in rows if (r.get("A"), r.get("B"))[:len(name)] == name and r.get("C") == "Gesamt"]
        if len(found) != 1:
            raise FormatError(f"occupations {month}: {len(found)} rows {name}")
        return {"unemployed": int(found[0]["D"]), "vacancies": int(found[0]["L"])}

    everyone, software = values("Insgesamt"), values(*SOFTWARE)
    for key, low, high in (("unemployed", 1_000, 200_000), ("vacancies", 100, 100_000)):
        if abs(everyone[key] / total[key] - 1) > 0.005 or not low < software[key] < high:
            raise FormatError(f"occupations {month}: {key} {everyone[key]} instead of {total[key]}, software {software[key]}")
    return {"period": month, **software}


def monthly_means(days: dict[str, float]) -> dict[str, float]:
    """Averages of complete months from daily values."""
    months: dict[str, list[float]] = {}
    for day, value in days.items():
        months.setdefault(day[:7], []).append(value)
    complete = lambda m: (date.fromisoformat(f"{next_month(m)}-01") - timedelta(days=1)).isoformat() in days  # noqa: E731
    return {m: round(sum(v) / len(v), 1) for m, v in sorted(months.items()) if len(v) >= 25 and complete(m)}


def parse_indeed(text: str, column: str, sector: str | None = None) -> dict[str, float]:
    rows = csv.DictReader(io.StringIO(text))
    if not {"date", "variable", column} <= set(rows.fieldnames or ()):
        raise FormatError(f"Indeed: columns {rows.fieldnames}")
    return monthly_means({r["date"]: float(r[column]) for r in rows if r["variable"] == "total postings" and (not sector or r["display_name"] == sector)})


def update_software(previous: dict | None) -> dict:
    """Months already published are kept; each new one is a file of about 5 MB."""
    total = {row["period"]: row for row in agency_months()}
    months = list((previous or {}).get("months", []))
    month = next_month(months[-1]["period"]) if months else SOFTWARE_START
    while month <= max(total):
        try:
            months.append(parse_occupations(fetch(OCCUPATIONS.format(month.replace("-", ""))), month, total[month]))
        except urllib.error.HTTPError as e:
            if e.code != 404:
                raise
            break  # not published yet
        month = next_month(month)
        time.sleep(5)  # the server of the agency slows down quick requests
    lag = (date.today().year - int(months[-1]["period"][:4])) * 12 + date.today().month - int(months[-1]["period"][5:]) if months else 99
    if lag > SOFTWARE_LAG:
        raise FormatError(f"occupations: latest table is {lag} months old, see OCCUPATIONS")
    files = at_once({f"{country}_{kind}": lambda path=f"{country.upper()}/{file}_{country.upper()}.csv": fetch(INDEED + path).decode("utf-8-sig")
                     for country in ("de", "us") for kind, file in (("software", "job_postings_by_sector"), ("total", "aggregate_job_postings"))})
    postings = {name: parse_indeed(text, "indeed_job_postings_index", "Software Development") if name.endswith("software") else parse_indeed(text, "indeed_job_postings_index_SA")
                for name, text in files.items()}
    everyone = [{**row, "all_unemployed": total[row["period"]]["unemployed"], "all_vacancies": total[row["period"]]["vacancies"]} for row in months]
    return {"months": everyone, "postings": build_postings(postings)}


def build_postings(series: dict[str, dict[str, float]]) -> list[dict]:
    """Job postings on Indeed per month, 1 February 2020 = 100, seasonally adjusted."""
    periods = sorted(set.intersection(*(set(s) for s in series.values())))
    if len(periods) < 24 or any(next_month(a) != b for a, b in zip(periods, periods[1:])):
        raise FormatError(f"Indeed: {len(periods)} months from {periods[:1]} to {periods[-1:]}")
    if not all(5 < s[p] < 400 for s in series.values() for p in periods):
        raise FormatError("Indeed: implausible values")
    return [{"period": p, **{name: s[p] for name, s in series.items()}} for p in periods]


# ---------------------------------------------------------------- how good AI systems are

AI_TESTS = {"science": "gpqa_diamond.csv", "math": "frontiermath_tiers_1_3_v2.csv"}
AI_START = "2022-11"  # ChatGPT
SCIENCE_EXPERTS = 69.7  # people with a doctorate in the subject on GPQA Diamond, measured by OpenAI, named by Epoch AI


def best_so_far(results: list[tuple[str, float]], months: list[str]) -> list[float | None]:
    """The best result of all systems released until each month; results are (date, value)."""
    return [max((v for d, v in results if d[:7] <= month), default=None) for month in months]


def months_between(first: str, last: str) -> list[str]:
    months = [first]
    while months[-1] < last:
        months.append(next_month(months[-1]))
    return months


def update_ai(previous: dict | None) -> dict:
    with zipfile.ZipFile(io.BytesIO(fetch(AI_TEST_RESULTS))) as archive:
        tables = {name: list(csv.DictReader(io.StringIO(archive.read(file).decode("utf-8")))) for name, file in AI_TESTS.items()}
    return build_ai(tables, json.loads(AI_TASKS.read_text("utf-8"))["best"])


def build_ai(tables: dict[str, list[dict]], tasks: list[dict]) -> dict:
    """Tests: share of tasks solved by the best system so far, in percent. Tasks: their length in hours."""
    results = {}
    for name, rows in tables.items():
        results[name] = [(r["Release date"], float(r["mean_score"]) * 100) for r in rows if r["Release date"] and r["mean_score"]]
        if len(results[name]) < 50 or not all(0 <= v <= 100 and re.fullmatch(r"\d{4}-\d\d-\d\d", d) for d, v in results[name]):
            raise FormatError(f"AI tests: {len(results[name])} results of {name}")
    months = months_between(AI_START, max(d for r in results.values() for d, _ in r)[:7])
    best = {name: best_so_far(r, months) for name, r in results.items()}
    lengths = [(t["date"], t["minutes"] / 60) for t in tasks]
    spans = months_between(lengths[0][0][:7], lengths[-1][0][:7])
    return {
        "tests": [{"period": m, **{name: None if v[i] is None else round(v[i], 1) for name, v in best.items()}} for i, m in enumerate(months)],
        "experts": SCIENCE_EXPERTS,
        "tasks": [{"period": m, "hours": round(v, 4)} for m, v in zip(spans, best_so_far(lengths, spans), strict=True)],
    }


# ---------------------------------------------------------------- jobs at AI companies, layoffs attributed to AI

DEVELOPERS = re.compile(r"\bsoftware\b[^,]*\bengineer\b"
                        r"|\b(?:full[- ]?stack|front[- ]?end|back[- ]?end|android|ios|mobile|web|devops|site reliability|machine learning|ml|data|data infra)\s+engineer\b", re.I)
LAYOFF_LAG = 1  # months; reports come in the first days of the next month, sometimes on the last day of the same one
MONTH_NAMES = ("January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December")


def count_jobs(name: str, postings: list[dict]) -> dict[str, int]:
    """Postings for software developers, told by their title, and all postings of a company."""
    titles = [p["title"] for p in postings if p.get("isListed", True)]
    software = sum(bool(DEVELOPERS.search(t)) for t in titles)
    if not 50 <= len(titles) <= 10_000 or not 0.02 < software / len(titles) < 0.7:
        raise FormatError(f"jobs: {software} of {len(titles)} postings at {name}")
    return {name: software, f"{name}_all": len(titles)}


def update_ai_jobs(previous: dict | None) -> dict:
    """One count per month, on the first day both lists can be read. Earlier months cannot be loaded again, so they are never dropped."""
    jobs = list((previous or {}).get("jobs", []))
    today = date.today().isoformat()
    if not jobs or jobs[-1]["period"] < today[:7]:
        row = {"period": today[:7], "day": today}
        for name, url in JOB_BOARDS.items():
            row |= count_jobs(name, fetch_json(url)["jobs"])
        jobs.append(row)
    return {"jobs": jobs}


def whole(text: str) -> int:
    return int(text.replace(",", ""))


def parse_layoffs(text: str, month: str, known: list[dict]) -> dict | None:
    """One month from an article by Challenger, None if it is about something else.

    The wording changes every month. So a number for AI only counts if it fits another one in the article:
    the running total of the year or since 2023, or else its rounded share of all layoffs.
    """
    year, name = month[:4], MONTH_NAMES[int(month[5:]) - 1]
    total = re.search(r"employers announced ([\d,]+) (?:job )?cuts in (\w+)", text)
    if not total or total[2] != name:
        return None
    everyone = whole(total[1])
    sentences = [s for s in re.split(r"(?<=[.!?\u201d])\s", text) if re.search(r"Artificial Intelligence|\bAI\b", s)]
    numbers = {whole(n) for s in sentences for n in re.findall(r"(?<![\d,.])\d{1,3}(?:,\d{3})+|(?<![\d,.])\d{1,3}(?= (?:job )?cuts)", s)}
    found: set[int] = set()
    for before in (sum(r["ai"] for r in known if r["period"][:4] == year), sum(r["ai"] for r in known)):
        found = found or {n for n in numbers if before and n <= everyone and n + before in numbers}
    for s in sentences if not found else ():
        if name in s:
            shares = {int(p) for p in re.findall(r"\b(\d+)%", s)}
            found |= {n for n in numbers if f"{n:,}" in s and 0 < n <= everyone and round(n / everyone * 100) in shares}
    if len(found) != 1:
        raise FormatError(f"layoffs {month}: {sorted(found) or 'no'} numbers for AI fit, add the month to data/{AI_LAYOFFS.name}")
    return {"period": month, "ai": found.pop(), "all": everyone}


def update_ai_layoffs(previous: dict | None) -> dict:
    """Months already read are kept; those entered by hand take precedence."""
    by_hand = json.loads(AI_LAYOFFS.read_text("utf-8"))
    months = {r["period"]: r for r in [*(previous or {}).get("layoffs", []), *by_hand["months"]]}
    current = date.today().isoformat()[:7]
    month = next_month(max(months))
    if month < current:
        early = [{"period": year, "ai": value} for year, value in by_hand["before"].items()]  # the total since 2023 contains them
        articles = [re.sub(r"\s+", " ", html.unescape(re.sub(r"<[^>]+>", " ", a["content"]["rendered"])))
                    for a in sorted(fetch_json(CHALLENGER.format(f"{month}-15")), key=lambda a: a["date"])]
        while month < current:
            known = early + [months[m] for m in sorted(months)]
            row = next((r for text in articles if (r := parse_layoffs(text, month, known))), None)
            if not row:
                break  # not published yet
            months[month] = row
            month = next_month(month)
        if len(months_between(month, current)) - 1 > LAYOFF_LAG:
            raise FormatError(f"layoffs: no article about {month}, add the month to data/{AI_LAYOFFS.name}")
    return {"layoffs": [months[m] for m in sorted(months)]}


# ---------------------------------------------------------------- what companies spend

COSTS = {"turnover": ("P1", "RECV"), "purchases": ("P2", "PAID"), "wages": ("D1", "PAID"), "wear": ("P51C", "RECV"), "surplus": ("B2A3N", "RECV"),
         "interest": ("D41", "PAID"), "taxes": ("D51", "PAID"), "payouts": ("D42", "PAID")}


def update_companies(previous: dict | None) -> dict:
    """Costs of companies without banks and insurers, dividends and board pay of the DAX companies, share prices."""
    account = lambda item, direct: eurostat_table("nasa_10_nf_tr", "na_item", unit="CP_MNAC", direct=direct, sector="S11", na_item=item)[item]  # noqa: E731
    raw = at_once({
        **{name: lambda item=item, direct=direct: account(item, direct) for name, (item, direct) in COSTS.items()},
        "shares": lambda: parse_shares(fetch(f"{OECD_SHARES}?startPeriod=1970&format=csvfile").decode("utf-8-sig")),
    })
    return build_companies(raw.pop("shares"), raw, long_comparison(), json.loads(BIG_COMPANIES.read_text("utf-8")))


def build_companies(shares: dict[int, float], costs: dict, long: dict, by_hand: dict) -> dict:
    prices = dict(zip(long["years"], long["prices"], strict=True))
    last = long["years"][-1]
    real = lambda value, year: value * prices[last] / prices[year]  # noqa: E731
    years = [y for y in sorted(costs["turnover"]) if y in prices and all(y in s for s in costs.values())]
    if len(years) < 25 or years != list(range(years[0], years[-1] + 1)):
        raise FormatError(f"costs of companies: only {years}")
    first = long["years"][0]
    both = [y for y in long["years"] if y in shares]
    if both[:1] != [first] or len(both) < 50:
        raise FormatError(f"share prices since {both[:1]}")
    profits = dict(zip(long["years"], long["profit_total"], strict=True))
    paid = {int(y): v for y, v in by_hand["dividends"].items()}
    known = [y for y in sorted(paid) if y in prices]
    ratio = {int(y): v for y, v in by_hand["ratio"].items()}
    pay = {int(y): v for y, v in by_hand["pay"].items()}
    board = list(range(min(ratio), max(ratio) + 1))
    wage = dict(zip(long["years"], long["wage"], strict=True))
    start, end = min(pay), max(y for y in pay if y in prices)
    return {
        "price_year": last,
        "costs": {"years": years, **{name: [round(real(s[y], y) / 1000, 1) for y in years] for name, s in costs.items()}},
        "shares": {"years": both, "shares": [round(100 * shares[y] / shares[first] / prices[y] * 100, 1) for y in both], "profits": [profits[y] for y in both]},
        "dividends": {"years": known, "billion": [round(real(paid[y], y), 1) for y in known], "latest": max(paid), "latest_billion": paid[max(paid)]},
        "board": {"years": board, "ratio": [ratio.get(y) for y in board], "first_pay": pay[start], "pay": pay[max(pay)], "members": by_hand["members"],
                  "growth": round((real(pay[end], end) / real(pay[start], start) - 1) * 100), "wage_growth": round((wage[end] / wage[start] - 1) * 100)},
    }


# ---------------------------------------------------------------- government budget

BUDGET_START = 2000  # earlier years have no details by purpose
# Our groups -> COFOG codes (what the money is for). "-" subtracts a part that has a group of its own.
SPENDING = {
    "pensions": ("GF1002", "GF1003"), "health": ("GF07",), "education": ("GF09",), "care": ("GF1001",),
    "poverty": ("GF1005", "GF1006", "GF1007"), "family": ("GF1004",), "transport": ("GF0405",),
    "economy": ("GF04", "-GF0405"), "administration": ("GF01", "-GF0107", "-GF0102"), "abroad": ("GF0102",),
    "interest": ("GF0107",), "defence": ("GF02",), "safety": ("GF03",), "environment": ("GF05", "GF06"),
    "culture": ("GF08",), "social": ("GF1008", "GF1009"),
}
PARTS = {  # what the pages list inside a group
    "pensions": ("GF1002", "GF1003"), "health": ("GF0701", "GF0702", "GF0703", "GF0704", "GF0706"),
    "education": ("GF0901", "GF0902", "GF0904", "GF0906"), "poverty": ("GF1005", "GF1006", "GF1007"),
    "economy": ("GF0403", "GF0401", "GF0402", "GF0404", "GF0408"), "administration": ("GF0101", "GF0103", "GF0104"),
    "defence": ("GF0201", "GF0203"), "safety": ("GF0301", "GF0303", "GF0302", "GF0304"),
    "environment": ("GF0501", "GF0502", "GF0503", "GF0504", "GF0601", "GF0602"), "culture": ("GF0802", "GF0801", "GF0803"),
}
# Our groups -> codes of national accounts (where the money comes from); the rest becomes "other"
REVENUE = {
    "insured": ("D613",), "income_tax": ("D51A_C1",), "employers": ("D611",), "vat": ("D211",), "fees": ("P11_P12_P131",),
    "company_tax": ("D51B_C2",), "excise": ("D2122C", "D214A"), "civil_servants": ("D612",), "property_income": ("D4REC",),
    "transactions": ("D214B", "D214F", "D214G"), "co2": ("D29F",), "land_tax": ("D29A",), "inheritance": ("D91",),
    "vehicles": ("D59D", "D29B"),
}


def group_sum(codes: tuple[str, ...], table: dict[str, dict[int, float]], year: int) -> float | None:
    """None if a part is missing for the year. Taxes that did not exist yet are 0 in the source."""
    values = [(-1 if code[0] == "-" else 1, table[code.lstrip("-")].get(year)) for code in codes]
    return None if any(v is None for _, v in values) else sum(sign * v for sign, v in values)


def update_budget(previous: dict | None) -> dict:
    since = {"sinceTimePeriod": str(BUDGET_START)}
    state = {"unit": "MIO_EUR", "sector": "S13", **since}
    jobs = {
        "purpose": lambda: eurostat_table("gov_10a_exp", "cofog99", na_item="TE", **state),
        "main": lambda: eurostat_table("gov_10a_main", "na_item", na_item=["TE", "TR", "P11_P12_P131", "D4REC", "P51G", "P51C"], **state),
        "taxes": lambda: eurostat_table("gov_10a_taxag", "na_item", **state),
        "gdp": lambda: eurostat_table("nama_10_gdp", "unit", na_item="B1GQ", unit=["CP_MEUR", "PD20_EUR"], **since),
        "people": lambda: eurostat_table("nama_10_pe", "na_item", unit="THS_PER", na_item="POP_NC", **since)["POP_NC"],
    }
    with ThreadPoolExecutor(4) as pool:
        futures = {name: pool.submit(job) for name, job in jobs.items()}
        raw = {name: future.result() for name, future in futures.items()}
    return build_budget(**raw)


def build_budget(purpose: dict, main: dict, taxes: dict, gdp: dict, people: dict) -> dict:
    last = max(y for y in main["TE"] if y in main["TR"] and y in gdp["PD20_EUR"] and y in gdp["CP_MEUR"] and y in people)
    years = list(range(BUDGET_START, last + 1))
    detailed = max(purpose["TOTAL"])  # purposes are published one year later
    billions = lambda v: None if v is None else round(v / 1000, 1)  # noqa: E731

    spending = []
    for key, codes in SPENDING.items():
        values = [group_sum(codes, purpose, y) for y in years]
        parts = [{"key": code, "value": billions(purpose[code][detailed])} for code in PARTS.get(key, ())]
        spending.append({"key": key, "values": [billions(v) for v in values], **({"parts": parts} if parts else {})})
    income = {**main, **taxes}
    revenue = [{"key": key, "values": [billions(group_sum(codes, income, y) or 0) for y in years]} for key, codes in REVENUE.items()]
    revenue.append({"key": "other", "values": [round(main["TR"][y] / 1000 - sum(g["values"][i] for g in revenue), 1) for i, y in enumerate(years)]})

    for i, y in enumerate(years[:detailed - BUDGET_START + 1]):
        whole, parts = purpose["TOTAL"][y] / 1000, sum(g["values"][i] for g in spending)
        if abs(whole - parts) > 2:
            raise FormatError(f"budget {y}: groups add up to {parts:.1f}, total is {whole:.1f}")
    if any(v < 0 for v in revenue[-1]["values"]):
        raise FormatError("budget: revenue groups exceed the total")

    return {
        "years": years, "detailed_year": detailed,
        "deflator": [round(100 * gdp["PD20_EUR"][y] / gdp["PD20_EUR"][last], 2) for y in years],
        "gdp": [billions(gdp["CP_MEUR"][y]) for y in years], "people": [round(people[y] / 1000, 3) for y in years],
        "spending_total": [billions(main["TE"][y]) for y in years], "revenue_total": [billions(main["TR"][y]) for y in years],
        "spending": spending, "revenue": revenue,
        "investment": [billions(main["P51G"][y]) for y in years], "wear": [billions(main["P51C"][y]) for y in years],
    }


# ---------------------------------------------------------------- government debt

DEBT_START = 2000
COUNTRIES = {  # ISO code -> (German name, national currency); all but the last three are in the EU
    "DEU": ("Deutschland", "EUR"), "FRA": ("Frankreich", "EUR"), "ITA": ("Italien", "EUR"), "ESP": ("Spanien", "EUR"),
    "POL": ("Polen", "PLN"), "NLD": ("Niederlande", "EUR"), "BEL": ("Belgien", "EUR"), "AUT": ("Österreich", "EUR"),
    "SWE": ("Schweden", "SEK"), "DNK": ("Dänemark", "DKK"), "FIN": ("Finnland", "EUR"), "IRL": ("Irland", "EUR"),
    "PRT": ("Portugal", "EUR"), "GRC": ("Griechenland", "EUR"), "CZE": ("Tschechien", "CZK"), "ROU": ("Rumänien", "RON"),
    "HUN": ("Ungarn", "HUF"), "SVK": ("Slowakei", "EUR"), "BGR": ("Bulgarien", "EUR"), "HRV": ("Kroatien", "EUR"),
    "SVN": ("Slowenien", "EUR"), "LTU": ("Litauen", "EUR"), "LVA": ("Lettland", "EUR"), "EST": ("Estland", "EUR"),
    "LUX": ("Luxemburg", "EUR"), "CYP": ("Zypern", "EUR"), "MLT": ("Malta", "EUR"),
    "USA": ("USA", "USD"), "JPN": ("Japan", "JPY"), "CHN": ("China", "CNY"),
}
NON_EU = ("USA", "JPN", "CHN")
# IMF code -> (our key, divisor): billions of currency units, millions of people
DEBT_SERIES = {"GGXWDG_NGDP": ("ratio", 1), "GGXWDG": ("debt", 1e9), "NGDP": ("gdp", 1e9),
               "NGDPD": ("gdp_usd", 1e9), "LP": ("people", 1e6), "NGDP_D": ("deflator", 1)}


def parse_weo(xml: bytes) -> tuple[int, dict]:
    """IMF World Economic Outlook -> (year of publication, {country: {key: {year: value}}})."""
    published, data = None, {}
    for node in ET.fromstring(xml).iter():
        tag = node.tag.rsplit("}", 1)[-1]
        if tag == "DataSet":
            published = int(node.attrib["PUBLICATION_DATE"][:4])
        elif tag == "Series" and node.attrib["INDICATOR"] in DEBT_SERIES:
            key, divisor = DEBT_SERIES[node.attrib["INDICATOR"]]
            data.setdefault(node.attrib["COUNTRY"], {})[key] = {
                int(o.attrib["TIME_PERIOD"]): float(o.attrib["OBS_VALUE"]) / divisor
                for o in node if o.attrib.get("OBS_VALUE") not in (None, "", "NaN")}
    if not published:
        raise FormatError("IMF: no publication date")
    return published, data


def update_debt(previous: dict | None) -> dict:
    url = f"{IMF}/{'+'.join(COUNTRIES)}.{'+'.join(DEBT_SERIES)}.A?startPeriod={DEBT_START}"
    published, data = parse_weo(fetch(url))
    years = list(range(DEBT_START, published))  # up to the last completed year, no forecasts
    digits = {"ratio": 1, "debt": 1, "gdp": 1, "gdp_usd": 1, "people": 3, "deflator": 2}
    countries = []
    for code, (name, currency) in COUNTRIES.items():
        series = data.get(code, {})
        if set(series) != set(digits):
            raise FormatError(f"IMF: {code} has only {sorted(series)}")
        last = {key: values.get(years[-1]) for key, values in series.items()}
        if None in last.values():
            raise FormatError(f"IMF: {code} has no value for {years[-1]}")
        series["deflator"] = {y: 100 * v / last["deflator"] for y, v in series["deflator"].items()}  # last year = 100
        if abs(last["debt"] / last["gdp"] * 100 - last["ratio"]) > 1:
            raise FormatError(f"IMF: debt, GDP and ratio of {code} do not fit together")
        countries.append({"code": code, "name": name, "currency": currency, "eu": code not in NON_EU,
                          **{key: [round(values[y], digits[key]) if y in values else None for y in years]
                             for key, values in series.items()}})
    return {"published": published, "years": years, "countries": countries, "eu_ratio": eu_ratio(countries, len(years))}


def eu_ratio(countries: list[dict], length: int) -> list[float | None]:
    """Debt of all EU countries together relative to their joint GDP (weights: GDP in US dollars)."""
    result = []
    for i in range(length):
        rows = [(c["ratio"][i], c["gdp_usd"][i]) for c in countries if c["eu"]]
        complete = all(None not in row for row in rows)
        result.append(round(sum(r * g for r, g in rows) / sum(g for _, g in rows), 1) if complete else None)
    return result


# ---------------------------------------------------------------- output

def read_json(path: Path) -> dict | None:
    return json.loads(path.read_text("utf-8")) if path.exists() else None


META = ("schema_version", "generated_at", "checked")
CONFIRM_AFTER = 3  # days until unchanged data is confirmed in the file, to keep commits rare
STALE_AFTER = 5    # days without a successful check until the workflow reports an error


def days_since_check(previous: dict | None) -> int:
    return (date.today() - date.fromisoformat(previous["checked"])).days if previous and "checked" in previous else 999


def write_if_changed(path: Path, content: dict, previous: dict | None) -> str:
    """generated_at only moves when the content does; checked also when it is old."""
    old = {k: v for k, v in (previous or {}).items() if k not in META}
    changed = old != json.loads(json.dumps(content))
    if not changed and days_since_check(previous) < CONFIRM_AFTER:
        return "unchanged"
    stamp = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ") if changed else previous["generated_at"]
    path.parent.mkdir(parents=True, exist_ok=True)
    body = json.dumps({"schema_version": 1, "generated_at": stamp, "checked": date.today().isoformat(), **content}, ensure_ascii=False, indent=1)
    path.write_text(body + "\n", "utf-8", newline="\n")
    return "updated" if changed else "confirmed"


UPDATES = (("politik", update_votes), ("aktuell", update_news), ("wirtschaft", update_economy),
           ("boerse", update_shares), ("rente", update_generations), ("arbeit", update_work), ("software", update_software), ("ki", update_ai), ("ki_stellen", update_ai_jobs), ("ki_entlassungen", update_ai_layoffs), ("unternehmen", update_companies), ("haushalt", update_budget), ("schulden", update_debt))


def failed_host(error: Exception) -> str:
    return urllib.parse.urlsplit(getattr(error, "url", "") or "").hostname or "source"


def main() -> int:
    code = 0
    for name, update in UPDATES:
        path = OUT / f"{name}.json"
        previous = read_json(path)
        try:
            print(f"{name}.json {write_if_changed(path, update(previous), previous)}")
        except (FormatError, KeyError, IndexError, TypeError, ValueError, ET.ParseError) as e:
            print(f"::error::{name}: unexpected format, old data kept: {type(e).__name__}: {e}", file=sys.stderr)
            code = 2
        except (urllib.error.URLError, ConnectionError, TimeoutError) as e:
            days = days_since_check(previous)
            level = "error" if days > STALE_AFTER else "warning"
            print(f"::{level}::{name}: {failed_host(e)} not reachable, data from {days} days ago kept: {e}", file=sys.stderr)
            if level == "error":
                code = code or 1
    return code


if __name__ == "__main__":
    sys.exit(main())
