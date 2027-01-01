"""Run: python -m unittest discover tests   (no network needed)"""
import contextlib
import io
import json
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
import update as u  # noqa: E402


def party(key, yes=0, no=0, abstain=0, no_show=0):
    counts = {"yes": yes, "no": no, "abstain": abstain, "no_show": no_show}
    return {"key": key, "name": key, **counts, "position": u.majority(counts)}


class Reading(unittest.TestCase):
    """'Yes' to a rejection means 'no' to the motion - the most dangerous mistake on the site."""

    REJECTION = ("Der Ausschuss empfahl die Ablehnung des Antrags. Abgestimmt wurde über einen Antrag der Fraktion "
                 "Die Linke. Damit wurde der Antrag abgelehnt.")
    TITLE = "Ablehnung eines Antrags der Linken zur Rente (Beschlussempfehlung)"

    def test_rejection(self):
        self.assertEqual(u.reading_of(self.TITLE, self.REJECTION, [party("linke", no=50), party("spd", yes=100)]), "inverted")

    def test_implausible_rejection_is_not_inverted(self):
        self.assertEqual(u.reading_of(self.TITLE, self.REJECTION, [party("linke", yes=50)]), "unclear")

    def test_unknown_proposer_is_not_inverted(self):
        intro = "Die Ablehnung wurde empfohlen. Damit wurde der Antrag abgelehnt."
        self.assertEqual(u.reading_of("Ablehnung eines Antrags zur Rente (Beschlussempfehlung)", intro, []), "unclear")

    def test_proposer(self):
        for title, intro, expected in (
            ("Ablehnung eines Antrags der Linken zur Rente", "", "linke"),
            ("X", "Damit wurde der erste Antrag der Grünen abgelehnt. Enthalten hat sich Torben Braga (AfD).", "gruene"),
            ("X", "Die Fraktion BÜNDNIS 90/DIE GRÜNEN fordert dies. AfD und Linke stimmten zu.", "gruene"),
            ("X", "Anträge der Linken und der AfD-Fraktion.", None),
        ):
            self.assertEqual(u.proposer_of(title, intro), expected, intro)

    def test_normal_bill(self):
        self.assertEqual(u.reading_of("Reform der Pflegeversicherung", "Der Gesetzentwurf wurde angenommen.", []), "direct")

    def test_rejected_motion_voted_directly(self):
        self.assertEqual(u.reading_of("Einführung einer Übergewinnsteuer", "Der Antrag der Linken wurde abgelehnt.", []), "direct")


class PollTexts(unittest.TestCase):
    TITLE = "Keine Abschaffung der CO2-Bepreisung (Beschlussempfehlung)"
    INTRO = "Damit wurde der Antrag der AfD-Fraktion abgelehnt."

    def test_flipped_vote_is_named_after_the_motion(self):
        texts = {"1": {"motion": "CO2-Preis abschaffen", "motion_en": "Abolish the CO2 price"}}
        self.assertEqual(u.texts_of(1, self.TITLE, self.INTRO, "inverted", texts), {
            "reading": "inverted", "title": "CO2-Preis abschaffen (Antrag der AfD)",
            "title_en": "Abolish the CO2 price (motion by the AfD)", "source_title": self.TITLE})

    def test_without_a_motion_text_the_vote_is_not_flipped(self):
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(u.texts_of(1, self.TITLE, self.INTRO, "inverted", {}), {"reading": "unclear", "title": self.TITLE})

    def test_every_text_belongs_to_a_known_poll(self):
        polls = {str(p["id"]) for p in json.loads((u.OUT / "politik.json").read_text("utf-8"))["polls"]}
        texts = json.loads(u.POLL_TEXTS.read_text("utf-8"))
        self.assertEqual(set(texts) - polls, set())
        for key, entry in texts.items():
            names = set(entry) - {"affects", "effect", "effect_en"}
            self.assertIn(names, ({"title_en"}, {"motion", "motion_en"}), key)
            self.assertIn(len(entry) - len(names), (0, 3), key)
            self.assertLessEqual(set(entry.get("affects", [])), set(u.GROUPS), key)

    def test_effects_name_the_right_result(self):
        for p in json.loads((u.OUT / "politik.json").read_text("utf-8"))["polls"]:
            if "effect" in p:
                passed = p["accepted"] != (p["reading"] == "inverted")
                self.assertTrue(p["effect"].startswith("Angenommen." if passed else "Abgelehnt."), p["title"])
                self.assertTrue(p["effect_en"].startswith("Passed." if passed else "Rejected."), p["title"])

    def test_groups_of_new_votes_come_from_the_topics(self):
        self.assertEqual(u.concerns(1, ["Verkehr", "Energie", "Neu"], {}), {"affects": ["car", "own", "rent"]})
        self.assertEqual(u.concerns(1, ["Verkehr"], {"1": {"title_en": "X"}}), {})


class Votes(unittest.TestCase):
    def test_majority(self):
        self.assertEqual(party("a", yes=3, no=1)["position"], "yes")
        self.assertEqual(party("a", yes=2, no=2)["position"], "split")
        self.assertEqual(party("a", yes=2, no=1, abstain=1)["position"], "split")
        self.assertEqual(party("a", no_show=5)["position"], "none")

    def test_unknown_group_or_vote_stops(self):
        with self.assertRaises(u.FormatError):
            u.count_votes([{"vote": "yes", "fraction": {"label": "Neue Partei (Bundestag 2025 - 2029)"}}])
        with self.assertRaises(u.FormatError):
            u.count_votes([{"vote": "perhaps", "fraction": {"label": "SPD (Bundestag 2025 - 2029)"}}])

    def test_soft_hyphen_in_group_name(self):
        self.assertEqual(u.party_of("BÜNDNIS 90/\u00adDIE GRÜNEN (Bundestag 2025 - 2029)"), ("gruene", "Grüne"))


class Result(unittest.TestCase):
    def poll(self, accepted, yes, no):
        source = {"id": 1, "label": "X", "field_intro": "<p>Y</p>", "field_accepted": accepted, "field_poll_date": "2026-01-01",
                  "field_topics": [], "abgeordnetenwatch_url": "https://api.abgeordnetenwatch.de/bundestag/21/x"}
        with contextlib.redirect_stdout(io.StringIO()):
            return u.build_poll(source, [party("spd", yes=yes, no=no)])

    def test_wrong_flag_in_source_is_corrected(self):
        self.assertFalse(self.poll(True, 132, 445)["accepted"])

    def test_missed_qualified_majority_stays_rejected(self):
        self.assertFalse(self.poll(False, 300, 200)["accepted"])
        self.assertTrue(self.poll(True, 300, 200)["accepted"])


class Texts(unittest.TestCase):
    def test_plain(self):
        self.assertEqual(u.plain("<p>A &amp; <b>B</b></p><p>C</p>"), "A & B\nC")

    def test_session(self):
        s = u.session_item({"title": "Gesundheit: 74. Sitzung am Mittwoch, dem 13. Januar 2027, 16:00 Uhr - öffentlich", "url": "x"})
        self.assertEqual((s["committee"], s["date"], s["time"], s["public"]), ("Gesundheit", "2027-01-13", "16:00", True))
        s = u.session_item({"title": "Inneres: 3. Sitzung am 2. März 2027, 9.30 Uhr - nichtöffentlich", "url": "x"})
        self.assertEqual((s["date"], s["time"], s["public"]), ("2027-03-02", "09:30", False))

    def test_news_prefix(self):
        item = {"title": "T", "text": "Gesundheit/Antwort Daten zu X.", "tags": ["Gesundheit", "Antwort"], "url": "x", "date": "2026-12-23"}
        self.assertEqual(u.news_item(item)["text"], "Daten zu X.")


class Series(unittest.TestCase):
    def test_rolling_year_skips_gaps(self):
        s = {"2020-Q1": 1, "2020-Q2": 2, "2020-Q3": 3, "2020-Q4": 4, "2021-Q2": 5}
        self.assertEqual(u.rolling_year(s), {"2020-Q4": 10})

    def test_quarterly_mean_needs_full_quarter(self):
        self.assertEqual(u.quarterly_mean({"2020-01": 1, "2020-02": 2, "2020-03": 3, "2020-04": 9}), {"2020-Q1": 2})

    def test_pension_changes_in_july(self):
        values = [{"from": "2019-07-01", "euro": 33.05}, {"from": "2020-07-01", "euro": 34.19}]
        self.assertEqual(u.pension_by_quarter(values, ["2020-Q2", "2020-Q3"]), {"2020-Q2": 33.05, "2020-Q3": 34.19})


class Budget(unittest.TestCase):
    YEARS = range(u.BUDGET_START, 2026)

    def tables(self):
        """Every code 1000 million a year, purposes one year behind."""
        codes = lambda groups: {c.lstrip("-") for g in groups for c in g}  # noqa: E731
        purpose = {c: {y: 1000.0 for y in self.YEARS if y < 2025} for c in codes(u.SPENDING.values()) | codes(u.PARTS.values())}
        purpose["GF04"] = purpose["GF01"] = {y: 5000.0 for y in self.YEARS if y < 2025}
        total = sum(u.group_sum(codes, purpose, 2024) for codes in u.SPENDING.values())
        purpose["TOTAL"] = {y: total for y in self.YEARS if y < 2025}
        flat = lambda v: {y: v for y in self.YEARS}  # noqa: E731
        main = {"TE": flat(50000.0), "TR": flat(40000.0), "P11_P12_P131": flat(1000.0), "D4REC": flat(1000.0), "P51G": flat(1.0), "P51C": flat(2.0)}
        taxes = {c: flat(1000.0) for c in codes(u.REVENUE.values()) if c not in main}
        gdp = {"CP_MEUR": flat(100000.0), "PD20_EUR": {y: 100.0 + y - 2020 for y in self.YEARS}}
        return {"purpose": purpose, "main": main, "taxes": taxes, "gdp": gdp, "people": flat(83000.0)}

    def test_groups(self):
        data = u.build_budget(**self.tables())
        spending = {g["key"]: g["values"] for g in data["spending"]}
        self.assertEqual((spending["economy"][-2], spending["administration"][-2], spending["defence"][-1]), (4.0, 3.0, None))
        self.assertEqual((data["years"][-1], data["detailed_year"], data["deflator"][-1]), (2025, 2024, 100))
        revenue = {g["key"]: g["values"][-1] for g in data["revenue"]}
        self.assertAlmostEqual(sum(revenue.values()), 40.0)

    def test_missing_purpose_stops(self):
        tables = self.tables()
        tables["purpose"]["TOTAL"] = {y: v + 9000 for y, v in tables["purpose"]["TOTAL"].items()}
        with self.assertRaises(u.FormatError):
            u.build_budget(**tables)


class IncomeYears(unittest.TestCase):
    def test_more_jobs_do_not_look_like_higher_profits(self):
        years = range(2015, 2026)
        flat = {y: 100.0 for y in years}
        double = {y: 100.0 if y == 2015 else 200.0 for y in years}
        raw = {"wages": double, "employees": double, "profits": {"S11": double, "S12": double}, "abroad": double, "turnover": {"S11": double, "S12": double}, "prices": flat}
        last = u.income_years(raw, [{"from": "2014-07-01", "euro": 30.0}])[-1]
        self.assertEqual(last, {"period": "2025", "wages": 100.0, "pensions": 100.0, "profits": 100.0, "profits_world": 100.0, "turnover": 100.0, "prices": 100.0})


class IncomeBillion(unittest.TestCase):
    def raw(self, paid_until):
        years = range(2015, 2026)
        flat = {y: 1000.0 for y in years}
        return {"wages": flat, "employees": flat, "profits": {"S11": flat, "S12": flat}, "abroad": flat, "prices": flat,
                "pensions_paid": {key: {y: 500.0 for y in range(2015, paid_until + 1)} for key in ("GF1002", "GF1003")}}

    def test_pensions_may_be_a_year_late(self):
        rows = u.income_billion(self.raw(2024))
        self.assertEqual(rows[-1], {"period": "2025", "wages": 1.0, "profits": 3.0, "pensions": None, "employees": 1.0})
        self.assertEqual(rows[-2]["pensions"], 1.0)
        with self.assertRaises(u.FormatError):
            u.income_billion(self.raw(2020))


class TurnoverSplit(unittest.TestCase):
    def test_the_rest_is_what_companies_buy(self):
        table = lambda value: {"S11": {2024: value, 2025: value}, "S12": {2024: 0.0, 2025: 0.0}}  # noqa: E731
        split = u.turnover_split({"turnover": table(2000.0), "pay": table(500.0), "wear": table(200.0), "profits": {"S11": {2024: 100.0}, "S12": {2024: 0.0}}})
        self.assertEqual(split, {"year": 2024, "turnover": 2.0, "purchases": 60.0, "wages": 25.0, "wear": 10.0, "profit": 5.0})


class Shares(unittest.TestCase):
    CSV = ("REF_AREA,FREQ,MEASURE,TIME_PERIOD,OBS_VALUE\n" + "".join(f"DEU,A,SHARE,{y},{100 + y - 2015}\n" for y in range(2015, 2026)) + "DEU,M,SHARE,2015-01,7\n")

    def test_parse_takes_only_whole_years(self):
        self.assertEqual(u.parse_shares(self.CSV)[2025], 110.0)
        with self.assertRaises(u.FormatError):
            u.parse_shares(self.CSV.replace("DEU,A", "DEU,Q"))

    def test_profits_of_companies_banks_and_subsidiaries_abroad_are_added(self):
        years = range(2015, 2026)
        flat = {y: 1000.0 for y in years}
        rising = {y: 1000.0 if y == 2015 else 3000.0 for y in years}
        abroad = {y: 2000.0 if y == 2015 else 6000.0 for y in years}
        data = u.build_shares({"S11": flat, "S12": rising}, abroad, flat, u.parse_shares(self.CSV))
        self.assertEqual((data["years"][-1], data["home"][-1], data["world"][-1], data["shares"][-1]), (2025, 200.0, 250.0, 110.0))
        self.assertEqual((data["home_billion"][-1], data["abroad_billion"][-1]), (4.0, 6.0))

    def test_a_year_without_figures_from_abroad_is_left_out(self):
        flat = {y: 1000.0 for y in range(2015, 2026)}
        short = {y: 1000.0 for y in range(2015, 2025)}
        self.assertEqual(u.build_shares({"S11": flat, "S12": flat}, short, flat, u.parse_shares(self.CSV))["years"][-1], 2024)


class GenerationsTest(unittest.TestCase):
    def ages(self, until):
        """100 people of every age from 0 to 99."""
        table = {("Y_LT1" if a == 0 else f"Y{a}"): {y: 100.0 for y in range(1960, until + 1)} for a in range(100)}
        return {"TOTAL": {y: 10000.0 for y in range(1960, until + 1)}, **table}

    def projection(self, value=44.4):
        years = list(range(2024, 2071))
        side = {"young": [value] * len(years), "old": [77.8] * len(years), "low": 1, "high": 2}
        return {"years": years, "65": side, "67": {**side, "young": [42.6] * len(years), "old": [70.2] * len(years)}}

    def test_known_years_come_before_the_projection(self):
        data = u.build_people(self.ages(2027), self.projection())
        self.assertEqual((data["years"][0], data["last_known"], data["years"][-1], len(data["years"])), (1960, 2026, 2070, 111))
        self.assertEqual((data["65"]["young"][0], data["65"]["old"][0]), (44.4, 77.8))  # 20 and 35 of 45 age groups

    def test_projection_must_fit(self):
        with self.assertRaises(u.FormatError):
            u.build_people(self.ages(2025), self.projection(60.0))

    def test_only_complete_years_of_prices(self):
        text = "x,y,z\nunit,2020=100,\n" + "".join(f"2024-{m:02},{100 + m},\n" for m in range(1, 13)) + "2025-01,120,\n"
        self.assertEqual(u.yearly_prices(text), {2024: 106.5})

    def test_the_union_makes_no_jump(self):
        west = {"years": [1970, 1991], **{k: [1.0, 2.0] for k in ("gdp_person", "gdp_worker", "wage", "prices", "pension", "profit", "employees")}, "labour_share": [70, 65],
                "profit_germany": {"1991": 0.5, "1992": 0.5, "1993": 0.5, "1994": 0.5}}
        years = range(1991, 2026)
        same = {y: 50.0 for y in years}
        accounts = {"D11": same, "D1": same, "B1GQ": {y: 100.0 for y in years}, "D2": {y: 10.0 for y in years}, "D3": {y: 0.0 for y in years}}
        data = u.build_long(west, [{"from": "1990-07-01", "euro": 20.0}], same, same, {"EMP_DC": same, "SAL_DC": same}, accounts, same,
                            {"B2A3N": {y: 40.0 for y in range(1995, 2026)}, "B5N": {y: 90.0 for y in range(1995, 2026)}, "B1NQ": {y: 80.0 for y in range(1995, 2026)}})
        self.assertEqual((data["years"][:2], data["years"][-1]), ([1970, 1991], 2025))
        self.assertEqual((data["gdp_person"][1], data["gdp_person"][-1]), (200.0, 200.0))
        self.assertEqual((data["wage"][-1], data["pension"][-1]), (100.0, 100.0))  # twice as much, but prices doubled too
        self.assertEqual(data["labour_share"][-1], 55.6)
        self.assertEqual((data["prices"][-1], data["pension_month"][-1]), (200.0, 900))  # 45 points of 20 euros
        self.assertEqual((data["profit"][1], data["profit"][-1]), (100.0, 200.0))  # 40 at home and 10 from abroad, 50 employees: 1.0 instead of 0.5


class CompaniesTest(unittest.TestCase):
    def build(self, costs=None, shares_from=1970):
        long = {"years": list(range(1970, 2026)), "prices": [100.0] * 55 + [200.0], "profit_total": [100.0] * 56, "wage": [100.0] * 56}
        flat = {y: 1000.0 for y in range(1995, 2026)}
        by_hand = {"dividends": {"2024": 10.0, "2025": 10.0, "2026": 12.0}, "ratio": {"1987": 14, "2025": 42}, "pay": {"1987": 100, "2025": 400}, "members": 10}
        return u.build_companies({y: 50.0 for y in range(shares_from, 2026)}, costs or {name: flat for name in u.COSTS}, long, by_hand)

    def test_amounts_are_at_the_prices_of_the_last_year(self):
        data = self.build()
        self.assertEqual((data["price_year"], data["costs"]["wages"][0], data["costs"]["wages"][-1]), (2025, 2.0, 1.0))
        self.assertEqual((data["dividends"]["billion"], data["dividends"]["latest_billion"]), ([20.0, 10.0], 12.0))
        self.assertEqual(data["shares"]["shares"][-1], 50.0)
        self.assertEqual((data["board"]["growth"], data["board"]["ratio"][:2]), (100, [14, None]))

    def test_gaps_stop(self):
        with self.assertRaises(u.FormatError):
            self.build({name: {y: 1.0 for y in range(1995, 2026) if y != 2000} for name in u.COSTS})
        with self.assertRaises(u.FormatError):
            self.build(shares_from=1980)


class Debt(unittest.TestCase):
    XML = b"""<m:Data xmlns:m="x"><m:DataSet PUBLICATION_DATE="2026-10-13T02:00:00Z">
      <Series COUNTRY="DEU" INDICATOR="GGXWDG"><Obs TIME_PERIOD="2025" OBS_VALUE="2838239000000"/><Obs TIME_PERIOD="2026"/></Series>
      <Series COUNTRY="DEU" INDICATOR="OTHER"><Obs TIME_PERIOD="2025" OBS_VALUE="1"/></Series></m:DataSet></m:Data>"""

    def test_parse(self):
        self.assertEqual(u.parse_weo(self.XML), (2026, {"DEU": {"debt": {2025: 2838.239}}}))

    def test_eu_ratio_is_weighted_and_needs_all_members(self):
        rows = [{"eu": True, "ratio": [100, 100], "gdp_usd": [1, 1]}, {"eu": True, "ratio": [50, None], "gdp_usd": [3, 3]},
                {"eu": False, "ratio": [900, 900], "gdp_usd": [9, 9]}]
        self.assertEqual(u.eu_ratio(rows, 2), [62.5, None])


class Writing(unittest.TestCase):
    def write(self, previous, content):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "x.json"
            return u.write_if_changed(path, content, previous), json.loads(path.read_text("utf-8")) if path.exists() else None

    def previous(self, days, **content):
        checked = (u.date.today() - u.timedelta(days=days)).isoformat()
        return {"schema_version": 1, "generated_at": "2026-01-01T00:00:00Z", "checked": checked, **content}

    def test_unchanged_recent_data_is_not_written(self):
        self.assertEqual(self.write(self.previous(2, a=1), {"a": 1}), ("unchanged", None))

    def test_unchanged_old_data_is_confirmed_without_new_date(self):
        state, data = self.write(self.previous(3, a=1), {"a": 1})
        self.assertEqual((state, data["generated_at"], data["checked"]), ("confirmed", "2026-01-01T00:00:00Z", u.date.today().isoformat()))

    def test_new_data_gets_a_new_date(self):
        state, data = self.write(self.previous(0, a=1), {"a": 2})
        self.assertEqual((state, data["a"]), ("updated", 2))
        self.assertNotEqual(data["generated_at"], "2026-01-01T00:00:00Z")

    def test_exit_codes(self):
        def fail(_):
            raise u.urllib.error.HTTPError("https://example.org/x", 403, "Forbidden", None, None)
        for days, code in ((1, 0), (6, 1)):
            with self.subTest(days), contextlib.redirect_stderr(io.StringIO()) as log, \
                    mock.patch.object(u, "UPDATES", (("x", fail),)), mock.patch.object(u, "read_json", return_value=self.previous(days)):
                self.assertEqual(u.main(), code)
                self.assertIn("example.org", log.getvalue())


class Work(unittest.TestCase):
    TABLE = "Region:; Deutschland\n\nBerichtsmonat;Arbeitslose;Arbeitslose saisonbereinigt;\n"

    def table(self, months=240):
        names, rows = u.GERMAN_MONTHS, []
        for i in range(months):
            rows.append(f"{names[11 - i % 12]} {2026 - i // 12};{3_000_000 - i};1;")
        return self.TABLE + "\n".join(rows) + "\n\n© Statistik"

    def test_agency_table(self):
        values = u.parse_agency(self.table(), "Arbeitslose")
        self.assertEqual((len(values), values["2026-12"], values["2026-11"], list(values)[0]), (240, 3_000_000, 2_999_999, "2007-01"))
        for text, column in ((self.table(), "Stellen"), (self.table().replace("Deutschland", "Bayern"), "Arbeitslose"), (self.table(24), "Arbeitslose")):
            with self.assertRaises(u.FormatError):
                u.parse_agency(text, column)

    def test_next_month(self):
        self.assertEqual([u.next_month(m) for m in ("2026-01", "2026-11", "2026-12")], ["2026-02", "2026-12", "2027-01"])

    def excel(self, month="46341", software="20723", column="Arbeitslose"):
        return [{"A": "Deutschland"}, {"A": "Berufsbereich", "D": column, "L": "Gemeldete Arbeitsstellen"}, {"D": "Bestand", "L": "Bestand"},
                {"D": month, "L": month}, {"A": "Insgesamt", "C": "Gesamt", "D": "2936032", "L": "646491"},
                {"A": "434", "B": "Softwareentwicklung und Programmierung", "C": "Gesamt", "D": software, "L": "1769"}]

    def parse(self, rows, month="2026-11", unemployed=2936030):
        empty = io.BytesIO()
        zipfile.ZipFile(empty, "w").close()
        with mock.patch.object(u, "sheet_rows", return_value=rows):
            return u.parse_occupations(empty.getvalue(), month, {"unemployed": unemployed, "vacancies": 646490})

    def test_software_row(self):
        self.assertEqual(self.parse(self.excel()), {"period": "2026-11", "unemployed": 20723, "vacancies": 1769})

    def test_a_moved_column_or_another_month_stops(self):
        for case in ({"rows": self.excel(column="Zugang")}, {"rows": self.excel(month="46310")}, {"rows": self.excel(software="2936032")},
                     {"rows": self.excel()[:-1]}, {"rows": self.excel(), "unemployed": 2_700_000}):
            with self.subTest(case), self.assertRaises(u.FormatError):
                self.parse(**case)

    def test_only_complete_months_of_postings(self):
        days = {f"2026-01-{d:02d}": 100.0 for d in range(1, 32)} | {f"2026-02-{d:02d}": 90.0 for d in range(1, 28)}
        self.assertEqual(u.monthly_means(days), {"2026-01": 100.0})

    def test_missing_occupation_stops(self):
        table = {f"OC{code}": {2025: 100.0} for groups in u.OCCUPATION_GROUPS.values() for codes in groups.values() for code in codes.split()}
        total = 100.0 * len(table)
        automation = json.loads(u.AUTOMATION.read_text("utf-8"))
        self.assertEqual({f"OC{code}" for code in automation["occupations"]}, set(table))  # every occupation has a value
        result = u.build_occupations({**table, "TOTAL": {2025: total + 50}, "NRP": {2025: 50.0}}, automation)
        groups = {g["key"]: g["automatable"] for a in result["areas"] for g in a["groups"]}
        self.assertEqual((groups["it"], groups["education"], groups["farming"]), (52.5, 13.5, 50.3))
        self.assertEqual((result["year"], result["total"]), (2025, total))
        with self.assertRaises(u.FormatError):
            u.build_occupations({**table, "TOTAL": {2025: total * 1.02}}, automation)

    def test_the_best_ai_system_so_far_counts(self):
        """A weaker system that comes later does not lower the line; before the first one there is no value."""
        results = [("2023-03-14", 36.0), ("2023-06-01", 20.0), ("2023-05-31", 40.0)]
        self.assertEqual(u.best_so_far(results, u.months_between("2023-02", "2023-06")), [None, 36.0, 36.0, 40.0, 40.0])
        self.assertEqual(u.months_between("2022-11", "2023-02"), ["2022-11", "2022-12", "2023-01", "2023-02"])

    def test_ai_tests_with_other_units_stop(self):
        rows = [{"Release date": "2025-01-01", "mean_score": "0.5"}] * 60
        tasks = [{"date": "2019-02-14", "minutes": 0.6}, {"date": "2019-04-01", "minutes": 60}]
        data = u.build_ai({"science": rows, "math": rows}, tasks)
        self.assertEqual((data["tests"][0]["period"], data["tests"][-1]), ("2022-11", {"period": "2025-01", "science": 50.0, "math": 50.0}))
        self.assertEqual([r["hours"] for r in data["tasks"]], [0.01, 0.01, 1.0])
        for wrong in (rows[:10], [{"Release date": "2025-01-01", "mean_score": "50"}] * 60):
            with self.assertRaises(u.FormatError):
                u.build_ai({"science": rows, "math": wrong}, tasks)

    def test_software_jobs_are_told_by_their_title(self):
        yes = ("Software Engineer, Codex", "Staff+ Software Engineer, Inference", "Staff + Software Security Engineer, Labs", "Full Stack Engineer, Growth", "Front End Engineer, Marketing",
               "iOS Engineer", "Machine Learning Engineer, Growth", "Data Infra Engineer, Pretraining", "Forward Deployed Software Engineer - NYC")
        no = ("Forward Deployed Engineer", "AI Support Engineer - Dublin", "Security Engineer", "Research Engineer", "Engineering Manager, Infrastructure", "Frontend Chip Design Engineer",
              "Account Executive, Software", "Mechanical Engineer", "Recruiter, Software Engineering", "Data Center Mechanical Engineer")
        self.assertEqual([t for t in yes + no if u.DEVELOPERS.search(t)], list(yes))
        postings = [{"title": "Software Engineer"}] * 20 + [{"title": "Counsel"}] * 80 + [{"title": "Software Engineer", "isListed": False}]
        self.assertEqual(u.count_jobs("x", postings), {"x": 20, "x_all": 100})
        for wrong in (postings[:10], postings[20:]):
            with self.assertRaises(u.FormatError):
                u.count_jobs("x", wrong)

    def test_jobs_are_counted_once_a_month_and_kept(self):
        now = u.date.today().isoformat()[:7]
        old = {"jobs": [{"period": "2026-01", "day": "2026-01-01", "openai": 1, "openai_all": 2, "anthropic": 3, "anthropic_all": 4}]}
        with mock.patch.object(u, "fetch_json", return_value={"jobs": [{"title": "Software Engineer"}] * 20 + [{"title": "Counsel"}] * 80}) as asked:
            data = u.update_ai_jobs(old)
            self.assertEqual((data["jobs"][0], data["jobs"][1]["period"], data["jobs"][1]["openai"], data["jobs"][1]["anthropic_all"]), (old["jobs"][0], now, 20, 100))
            self.assertEqual(u.update_ai_jobs(data), data)
        self.assertEqual(asked.call_count, 2)

    LAYOFFS = ("U.S.-based employers announced 75,321 job cuts in November, up 71% from the 43,994 cuts announced in October. Market Conditions was cited for 25,107 cuts, or 33%. "
               "Artificial Intelligence (AI) was cited for 20,992 cuts in November, or 28% of the total, up from 1,265 in October. {}")
    KNOWN = [{"period": "2023", "ai": 4_247}, {"period": "2026-10", "ai": 121_401}]

    def test_layoffs_need_a_second_number_that_fits(self):
        november = {"period": "2026-11", "ai": 20992, "all": 75321}
        for more in ("AI has been cited for 142,393 job cuts so far in 2026.", "Since 2023, AI has been cited in 146,640 job cuts.", ""):  # running total of the year, since 2023, or only the share
            self.assertEqual(u.parse_layoffs(self.LAYOFFS.format(more), "2026-11", self.KNOWN), november)
        self.assertIsNone(u.parse_layoffs(self.LAYOFFS.format(""), "2026-10", self.KNOWN))  # another month
        for text in (self.LAYOFFS.format("").replace("28%", "35%"), self.LAYOFFS.format("").replace("Artificial Intelligence (AI)", "Closing")):
            with self.assertRaises(u.FormatError):
                u.parse_layoffs(text, "2026-11", self.KNOWN)

    def test_layoffs_entered_by_hand_take_precedence(self):
        with mock.patch.object(u, "fetch_json", return_value=[]), mock.patch.object(u, "LAYOFF_LAG", 9999):
            months = u.update_ai_layoffs({"layoffs": [{"period": "2026-11", "ai": 1, "all": 2}, {"period": "2026-12", "ai": 3, "all": 4}]})["layoffs"]
            self.assertEqual(months[-2:], [{"period": "2026-11", "ai": 20992, "all": 75321}, {"period": "2026-12", "ai": 3, "all": 4}])
        with mock.patch.object(u, "fetch_json", return_value=[]), mock.patch.object(u, "LAYOFF_LAG", -1), self.assertRaises(u.FormatError):
            u.update_ai_layoffs(None)

    def test_outlook_moves_the_real_number_with_the_people(self):
        """Half as many people of every age, half as many at work."""
        ages = {f"Y{n}": {y: 1000.0 if y <= 2026 else 500.0 for y in range(2025, u.OUTLOOK_END + 2)} for n in range(15, 75)}
        rates = {f"Y{a}-{b}": {2015: 40.0, 2025: 50.0} for a, b in u.AGE_GROUPS}
        result = u.build_outlook({2024: 40000.0, 2025: 42000.0}, rates, {name: ages for name in u.PROJECTIONS}, {2024: 1.0, 2025: 240000.0})
        self.assertEqual((result["last_known"], result["none"][0], result["none"][-1], result["years"][-1]), (2025, 42000, 21000, u.OUTLOOK_END))
        self.assertEqual((result["leaving"], result["later"], result["migration"]["year"]), (6, 0, 2025))  # ten years of 500, the first of 1000


class PublishedData(unittest.TestCase):
    """The files that go online."""

    def load(self, name):
        path = u.OUT / f"{name}.json"
        if not path.exists():
            self.skipTest(f"{name}.json not generated yet")
        return json.loads(path.read_text("utf-8"))

    def test_politics(self):
        polls = self.load("politik")["polls"]
        self.assertGreaterEqual(len(polls), 100)
        self.assertEqual(len({p["id"] for p in polls}), len(polls))
        for poll in polls:
            with self.subTest(poll["title"]):
                self.assertEqual(sum(sum(p[v] for v in u.VOTES) for p in poll["parties"]), sum(poll["total"].values()))
                self.assertTrue(500 <= sum(poll["total"].values()) <= 700)
                self.assertTrue(poll["url"].startswith("https://www.abgeordnetenwatch.de/bundestag/"))
                self.assertTrue(poll["summary"] and "<" not in poll["title"])
                self.assertGreaterEqual(len(poll["parties"]), 5)

    def test_budget(self):
        data = self.load("haushalt")
        last, detailed = len(data["years"]) - 1, data["years"].index(data["detailed_year"])
        self.assertEqual({g["key"] for g in data["spending"]}, set(u.SPENDING))
        self.assertEqual({g["key"] for g in data["revenue"]}, {*u.REVENUE, "other"})
        self.assertAlmostEqual(sum(g["values"][last] for g in data["revenue"]), data["revenue_total"][last], delta=1)
        self.assertAlmostEqual(sum(g["values"][detailed] for g in data["spending"]), data["spending_total"][detailed], delta=25)
        for group in data["spending"]:
            self.assertLessEqual(sum(p["value"] for p in group.get("parts", [])), group["values"][detailed] + 1, group["key"])

    def test_profits_by_size(self):
        data = json.loads((ROOT / "public" / "data" / "gewinne.json").read_text("utf-8"))
        for size in ("small", "large"):
            for profit, turnover in zip(data[size]["profit"], data[size]["turnover"], strict=True):
                self.assertTrue(0 < profit / turnover < 0.15)
        self.assertGreaterEqual(data["years"][-1], u.date.today().year - 3, "new Bundesbank edition: see scripts/import_profits.py")

    def test_generations_and_the_sentences_about_them(self):
        """The pages say these things in fixed words, so they have to stay true."""
        data = self.load("rente")
        people, long = data["people"], data["long"]
        at = lambda values, year, years=people["years"]: values[years.index(year)]  # noqa: E731
        total = {age: [a + b for a, b in zip(people[age]["young"], people[age]["old"], strict=True)] for age in ("65", "67")}
        self.assertAlmostEqual(at(total["65"], 1970), 78, delta=0.5)  # as published by the statistics office
        self.assertGreater(at(people["65"]["young"], 1970), at(people["65"]["old"], 1970))
        self.assertGreater(people["67"]["old"][-1], people["67"]["young"][-1])
        self.assertLess(abs(total["67"][-1] - at(total["65"], 1970)), 6)  # "similar"
        self.assertGreater(total["65"][-1], at(total["65"], 1970) + 6)    # "clearly higher"
        for age in ("65", "67"):
            self.assertTrue(people[age]["low"] < total[age][-1] < people[age]["high"])
        value = lambda key, year: at(long[key], year, long["years"])  # noqa: E731
        last = long["years"][-1]
        self.assertLess(abs(value("gdp_worker", last) - value("wage", last)), 15)        # "close together"
        self.assertGreater(value("gdp_worker", 2007) - value("wage", 2007), 20)         # "fallen behind"
        self.assertLess(abs(value("pension", last) - value("pension", 1990)), 10)        # "only about as much as prices"
        self.assertLess(value("wage_month", 1991), value("wage_month", 1990))            # "falls in 1991"
        for key in ("wage_month", "pension_month"):
            self.assertGreater(long[key][-1], long[key][0])                              # "rose"
        self.assertTrue(min(long["labour_share"]) + 2 < long["labour_share"][-1] < long["labour_share"][0])
        for key in ("gdp_person", "gdp_worker", "wage", "pension"):
            for before, after in zip(long[key], long[key][1:]):
                self.assertLess(abs(after / before - 1), 0.09, key)  # no breaks between sources

    def test_companies(self):
        data = self.load("unternehmen")
        costs = data["costs"]
        self.assertEqual(costs["years"][0], 1995)
        for row in zip(*(costs[key] for key in ("turnover", "purchases", "wages", "wear", "surplus")), strict=True):
            self.assertAlmostEqual(sum(row[1:]) / row[0], 1, delta=0.03)                 # the parts add up to the turnover
        left = costs["surplus"][-1] - costs["interest"][-1] - costs["taxes"][-1]
        self.assertGreater(left, 0)
        self.assertGreater(costs["payouts"][-1], left)                                   # "can pay out more than is left over"
        for key in ("turnover", "payouts"):
            self.assertGreater(costs[key][-1], costs[key][0])                            # "grew", "rose"
        dividends = data["dividends"]
        self.assertGreaterEqual(dividends["latest"], u.date.today().year - 1, "new study: see data/konzerne.json")
        self.assertGreater(dividends["billion"][dividends["years"].index(2022)], 1.2 * dividends["billion"][dividends["years"].index(2021)])  # "the jump in 2022"
        board = data["board"]
        self.assertTrue(board["ratio"][0] and board["ratio"][-1])
        self.assertGreaterEqual(board["years"][-1], u.date.today().year - 2, "new study: see data/konzerne.json")
        self.assertEqual(round(board["pay"] * board["members"] / 1e9), 1)                # "about 1 billion"
        self.assertGreater(board["growth"], board["wage_growth"])
        shares = data["shares"]
        at = lambda key, year: shares[key][shares["years"].index(year)]  # noqa: E731
        self.assertLess(at("shares", 1980), at("profits", 1980))                         # "below profits, as around 1980"
        self.assertGreater(at("shares", 2000), 1.5 * at("profits", 2000))                # "far above, as in 2000"
        self.assertGreater(shares["shares"][-1], shares["profits"][-1])

    def test_rich_and_poor(self):
        data = self.load("verteilung")
        for name in ("wealth", "income"):
            series = data[name]
            self.assertGreaterEqual(series["years"][-1], u.date.today().year - 3, "see scripts/import_inequality.py")
            for groups in zip(*(series[key] for key in ("half", "middle", "next", "top")), strict=True):
                self.assertAlmostEqual(sum(groups), 100, delta=0.3)
            self.assertGreater(series["top"][-1], series["top"][0] + 1)                  # "rose"
            self.assertLess(series["half"][-1], series["half"][0] - 1)                   # "fell"
            at = series["years"].index(2015)
            for key in ("half", "top"):
                self.assertLess(abs(series[key][-1] - series[key][at]), 1.5)             # "since 2015 little has changed"
        ecb = data["ecb"]
        self.assertAlmostEqual(ecb["bottom50"], data["wealth"]["half"][-1], delta=3)     # "similar figures"
        self.assertAlmostEqual(ecb["top10"], data["wealth"]["next"][-1] + data["wealth"]["top"][-1], delta=5)
        self.assertTrue(ecb["bottom50_household"] < ecb["median_household"] < ecb["top10_household"])
        self.assertLess(data["survey"]["top"], data["income"]["top"][-1])                # "smaller differences"
        self.assertGreater(data["survey"]["half"], data["income"]["half"][-1])
        firms = data["companies"]
        for groups in (firms["companies"], firms["profits"]):
            self.assertAlmostEqual(sum(groups.values()), 100, delta=0.1)
        self.assertAlmostEqual(firms["large_count"] / firms["count"] * 100, firms["companies"]["top"], delta=0.1)

    def test_shares_and_profits(self):
        data = self.load("boerse")
        real = {key: data[key][-1] / data["prices"][-1] * 100 for key in ("shares", "home", "world")}
        self.assertEqual((data["years"][0], data["shares"][0], data["home"][0], data["world"][0]), (2015, 100, 100, 100))
        self.assertLess(data["world"][-1], 228 * 0.75)                   # the DAX rose "far more than profits"
        self.assertLess(real["shares"], 228 / data["prices"][-1] * 100)  # "far less than the DAX", which gained 128 %
        abroad = [a / (a + h) for a, h in zip(data["abroad_billion"], data["home_billion"], strict=True)]
        self.assertGreater(abroad[-1], abroad[0] * 1.3)                  # "risen far more than here"
        self.assertTrue(all(0.1 < share < 0.4 for share in abroad), abroad)
        for i, index in enumerate(data["world"]):
            total = lambda n: data["home_billion"][n] + data["abroad_billion"][n]  # noqa: E731
            self.assertAlmostEqual(total(i) / total(0) * 100, index, delta=0.1)
        years = self.load("wirtschaft")["income_years"]
        self.assertLess(years[-1]["profits_world"], data["world"][years.index(years[-1])])  # "therefore lower": per employee

    def test_work_and_the_sentences_about_it(self):
        """The page says these things in fixed words, so they have to stay true."""
        data = self.load("arbeit")
        market, latest, hours, outlook = data["market"], data["latest"], data["hours"], data["outlook"]
        spread = lambda key: (max(r[key] for r in market) - min(r[key] for r in market)) / market[0][key]  # noqa: E731
        self.assertGreater(spread("vacancies"), max(spread("employed"), spread("unemployed")))  # "varies most"
        for key in ("unemployed", "vacancies"):
            self.assertAlmostEqual(latest[key] / market[-1][key], 1, delta=0.2)          # employment agency and Bundesbank
        self.assertGreater(latest["all_vacancies"]["value"], latest["vacancies"])         # "many are not reported"
        self.assertLess(latest["insured"]["value"], market[-1]["employed"])
        self.assertEqual((hours["years"][0], len(hours["years"])), (1970, len(hours["person"])))
        self.assertLess(hours["person"][-1], hours["person"][0])
        for before, after in zip(hours["person"], hours["person"][1:]):
            self.assertLess(abs(after / before - 1), 0.05)                                # no break between sources
        total, week = hours["total"]["billion"], hours["week"]
        self.assertLess(abs(total[-1] / total[0] - 1), 0.05)                              # "about as much as in 1991"
        self.assertTrue(0 < 1 - week["full"][-1] / week["full"][0] < 0.06)                # "only a little shorter"
        self.assertGreater(week["share"][-1], 1.5 * week["share"][0])                     # "because more people work part-time"
        shares = [g["automatable"] for a in data["occupations"]["areas"] for g in a["groups"]]
        self.assertTrue(10 < min(shares) and max(shares) < 90 and max(shares) > 2 * min(shares), shares)
        years = outlook["years"]
        self.assertEqual((years[0], outlook["past"]["years"][-1]), (outlook["last_known"], outlook["last_known"]))
        soon = years.index(outlook["last_known"] + 10)
        for name in u.PROJECTIONS:
            self.assertEqual(outlook[name][0], outlook["past"]["values"][-1])
            self.assertLess(outlook[name][soon], outlook[name][0])                        # "falls in all three"
            self.assertLess(outlook[name][-1], outlook[name][0])
        self.assertTrue(outlook["none"][soon] < outlook["middle"][soon] < outlook["high"][soon])
        self.assertGreater(outlook["leaving"], outlook["entering"])
        self.assertGreater(outlook["later"], 200)                                         # "clearly risen"
        # Second source: the same calculation with the projection of the Federal Statistical Office (16th, December 2025)
        for name, year, millions in (("none", 2035, 41.1), ("middle", 2035, 43.0), ("none", 2050, 36.3), ("middle", 2050, 41.2)):
            self.assertAlmostEqual(outlook[name][years.index(year)] / 1000, millions, delta=1)

    def test_ai_and_the_sentences_about_it(self):
        data = self.load("ki")
        for name in ("science", "math"):
            values = [r[name] for r in data["tests"] if r[name] is not None]
            self.assertEqual(values, sorted(values))                                     # the best so far never falls
            self.assertGreater(values[-1], values[0] + 20)                               # "rose"
        self.assertGreater(data["tests"][-1]["science"], data["experts"])
        hours = {r["period"]: r["hours"] for r in data["tasks"]}
        self.assertAlmostEqual(hours["2022-11"] * 3600, 36, delta=1)                     # "about 36 seconds"
        self.assertAlmostEqual(hours["2023-03"] * 60, 4, delta=0.1)                      # "4 minutes"
        self.assertGreater(data["tasks"][-1]["hours"], 16)                               # "above 16 hours uncertain"

    def test_jobs_at_ai_companies_and_layoffs(self):
        jobs = self.load("ki_stellen")["jobs"]
        self.assertEqual(jobs[0], {"period": "2027-01", "day": "2027-01-01", "openai": 176, "openai_all": 875, "anthropic": 100, "anthropic_all": 736})  # months are never dropped
        self.assertTrue(all(r["day"][:7] == r["period"] and r[k] < r[f"{k}_all"] for r in jobs for k in u.JOB_BOARDS))
        layoffs = self.load("ki_entlassungen")["layoffs"]
        self.assertEqual([r["period"] for r in layoffs], u.months_between("2025-01", layoffs[-1]["period"]))
        year = lambda y, key: sum(r[key] for r in layoffs if r["period"].startswith(y) and r["period"] <= "2026-11")  # noqa: E731
        self.assertEqual([year(y, k) for y in ("2025", "2026") for k in ("ai", "all")], [54836, 1206374, 142393, 692510])  # running totals of the reports

    def test_software(self):
        data = self.load("software")
        months = data["months"]
        self.assertEqual({k: months[0][k] for k in ("period", "unemployed", "vacancies")}, {"period": "2023-11", "unemployed": 10701, "vacancies": 3526})  # months are never dropped
        for before, after in zip(months, months[1:]):
            self.assertEqual(u.next_month(before["period"]), after["period"])
            self.assertLess(abs(after["unemployed"] / before["unemployed"] - 1), 0.3, after)
        self.assertEqual(data["postings"][0]["period"], "2020-02")
        self.assertTrue(all(abs(data["postings"][0][k] - 100) < 1 for k in ("de_software", "de_total", "us_software", "us_total")))

    def test_debt(self):
        data = self.load("schulden")
        self.assertEqual(sum(c["eu"] for c in data["countries"]), 27)
        self.assertEqual({c["code"] for c in data["countries"] if not c["eu"]}, {"USA", "JPN", "CHN"})
        self.assertLess(data["years"][-1], data["published"])  # no forecasts
        for c in data["countries"]:
            for key in ("ratio", "debt", "gdp", "gdp_usd", "people"):
                self.assertEqual(len(c[key]), len(data["years"]), c["name"])
            for debt, gdp, ratio in zip(c["debt"], c["gdp"], c["ratio"]):
                if None not in (debt, gdp, ratio):
                    self.assertAlmostEqual(debt / gdp * 100, ratio, delta=2, msg=c["name"])
        self.assertTrue(70 < data["eu_ratio"][-1] < 100)

    def test_economy(self):
        data = self.load("wirtschaft")
        base = data["income"][0]
        self.assertEqual((base["period"], base["wages"], base["profits"], base["pensions"], base["prices"]), ("2015-Q4", 100, 100, 100, 100))
        for row in data["income"]:
            for key in ("wages", "profits", "pensions", "prices"):
                self.assertTrue(80 < row[key] < 250, row)
        years = data["income_years"]
        self.assertEqual((years[0]["period"], years[0]["wages"], years[0]["profits"]), ("2015", 100, 100))
        self.assertTrue(all(60 < row[key] < 250 for row in years for key in ("wages", "profits", "profits_world", "pensions", "prices")))
        self.assertTrue(all(80 < row["turnover"] < 250 for row in years))
        split = data["turnover_split"]
        self.assertAlmostEqual(split["purchases"] + split["wages"] + split["wear"] + split["profit"], 100, delta=0.2)
        self.assertTrue(split["profit"] < split["wages"] < split["purchases"])
        rows = data["income_billion"]
        self.assertEqual([r["period"] for r in rows], [r["period"] for r in years])
        self.assertIsNotNone(rows[-2]["pensions"])
        for row in rows:
            self.assertGreater(row["wages"], 2 * row["profits"])  # "much larger in total"
        self.assertLess(data["gdp_years"][-1]["person"], data["gdp_years"][-1]["total"])
        for row in data["labour"]:
            self.assertTrue(row["unemployed"] > 1_000_000 and row["vacancies"] > 100_000, row)


if __name__ == "__main__":
    unittest.main()
