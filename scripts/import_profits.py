"""Profits by company size from the Bundesbank -> public/data/gewinne.json

Once a year, usually in November or December: download the Excel file of
"Jahresabschlussstatistik (Hochgerechnete Angaben)" from the page in SOURCE and run
    python scripts/import_profits.py path/to/file.xlsx https://www.bundesbank.de/...page-of-the-edition
The address of the file changes with every edition, so this is not part of the daily update.
"""
import html
import json
import re
import sys
import zipfile
from datetime import datetime, timezone
from pathlib import Path

DATA = Path(__file__).resolve().parent.parent / "public" / "data"
SHEETS = {"small": "GK1", "large": "GK2"}  # turnover below / from 50 million euros
ROWS = {"turnover": "Umsatz", "profit": "Jahresergebnis vor Gewinnsteuern"}  # first match: billions of euros
FIRST_YEAR = 2000


def sheet_rows(book: zipfile.ZipFile, name: str) -> list[dict[str, str]]:
    """Rows of one sheet as {column letters: text}; enough for this file, without extra packages."""
    text = lambda path: book.read(path).decode("utf-8")  # noqa: E731
    plain = lambda xml: html.unescape("".join(re.findall(r"<t[^>]*>([^<]*)</t>", xml)))  # noqa: E731
    shared = [plain(m) for m in re.findall(r"<si>(.*?)</si>", text("xl/sharedStrings.xml"), re.S)]
    relation = re.search(rf'<sheet [^>]*?name="{re.escape(name)}"[^>]*?r:id="([^"]+)"', text("xl/workbook.xml"))[1]
    tag = next(t for t in re.findall(r"<Relationship [^>]*>", text("xl/_rels/workbook.xml.rels")) if f'Id="{relation}"' in t)
    path = re.search(r'Target="([^"]+)"', tag)[1].removeprefix("/xl/")
    rows = []
    for row in re.findall(r"<row [^>]*>(.*?)</row>", text(f"xl/{path}"), re.S):
        cells = {}
        for column, attributes, body in re.findall(r'<c r="([A-Z]+)\d+"([^>]*?)(?:/>|>(.*?)</c>)', row, re.S):
            value = re.search(r"<v>([^<]*)</v>", body)
            if value:
                cells[column] = shared[int(value[1])] if 't="s"' in attributes else value[1]
        rows.append(cells)
    return rows


def read_sheet(rows: list[dict[str, str]]) -> dict[str, dict[int, float]]:
    head = next(r for r in rows if sum(bool(re.match(r"(19|20)\d\d", v)) for v in r.values()) > 10)
    years = {column: int(v[:4]) for column, v in head.items() if re.match(r"(19|20)\d\d", v)}
    result = {}
    for key, label in ROWS.items():
        row = next(r for r in rows if next(iter(r.values()), "").strip() == label)
        result[key] = {year: float(row[column]) for column, year in years.items() if column in row}
    return result


def main(file: str, page: str) -> None:
    with zipfile.ZipFile(file) as book:
        sizes = {size: read_sheet(sheet_rows(book, sheet)) for size, sheet in SHEETS.items()}
    budget = json.loads((DATA / "haushalt.json").read_text("utf-8"))
    deflator = dict(zip(budget["years"], budget["deflator"]))
    years = [y for y in sorted(sizes["small"]["profit"]) if y >= FIRST_YEAR and y in deflator]
    for size, values in sizes.items():
        for y in years:
            if not 0 < values["profit"][y] / values["turnover"][y] < 0.15:
                raise SystemExit(f"implausible: {size} {y} {values['profit'][y]} of {values['turnover'][y]}")
    content = {
        "schema_version": 1, "generated_at": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"), "source": page,
        "years": years, "price_year": budget["years"][-1], "deflator": [deflator[y] for y in years],
        **{size: {key: [round(values[key][y], 1) for y in years] for key in ROWS} for size, values in sizes.items()},
    }
    (DATA / "gewinne.json").write_text(json.dumps(content, ensure_ascii=False, indent=1) + "\n", "utf-8", newline="\n")
    print(f"gewinne.json: {years[0]} to {years[-1]}")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
