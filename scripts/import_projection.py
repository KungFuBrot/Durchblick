"""Population projection of the statistics office -> data/bevoelkerung.json

Every three to four years there is a new edition. Download the Excel file of the "Statistischer
Bericht" on the projection for Germany (address in SOURCE) and run
    python scripts/import_projection.py path/to/file.xlsx
The next daily update puts it into public/data/rente.json.
"""
import json
import sys
import zipfile
from pathlib import Path

from import_profits import sheet_rows

TARGET = Path(__file__).resolve().parent.parent / "data" / "bevoelkerung.json"
SOURCE = ("https://www.destatis.de/DE/Themen/Gesellschaft-Umwelt/Bevoelkerung/Bevoelkerungsvorausberechnung/Publikationen/"
          "Downloads-Vorausberechnung/statistischer-bericht-bvb-deutschland-2070-5124202249005.html")
SHEETS = {"65": "csv-12421-b07", "67": "csv-12421-b08"}  # working age from 20 to below 65 / 67
MODERATE = "2"  # moderate births, life expectancy and migration


def read_sheet(rows: list[dict[str, str]]) -> dict[str, dict[int, tuple[float, float]]]:
    """{variant: {year: (young, old)}} per 100 people of working age."""
    names = {name.strip(): column for column, name in rows[0].items()}
    variants: dict[str, dict[int, tuple[float, float]]] = {}
    for row in rows[1:]:
        cell = lambda name: row[names[name]].strip()  # noqa: B023, E731
        variants.setdefault(cell("Variante"), {})[int(cell("Jahr"))] = (float(cell("Jugendquotient")), float(cell("Altenquotient")))
    return variants


def main(file: str) -> None:
    content: dict = {"note": "16. koordinierte Bevölkerungsvorausberechnung, Statistisches Bundesamt, per 100 people of working age at the end of the year",
                     "source": SOURCE}
    with zipfile.ZipFile(file) as book:
        for age, sheet in SHEETS.items():
            variants = read_sheet(sheet_rows(book, sheet))
            moderate = variants[MODERATE]
            years = sorted(moderate)
            real = {v: rows for v, rows in variants.items() if v.isdigit()}  # without model calculations M1 to M3
            if years != list(range(years[0], 2071)) or len(real) < 20:
                raise SystemExit(f"{sheet}: {years[0]} to {years[-1]}, {len(real)} variants")
            totals = [sum(rows[years[-1]]) for rows in real.values()]
            content["years"] = years
            content[age] = {"young": [round(moderate[y][0], 1) for y in years], "old": [round(moderate[y][1], 1) for y in years],
                            "low": round(min(totals), 1), "high": round(max(totals), 1)}
    TARGET.write_text(json.dumps(content, ensure_ascii=False) + "\n", "utf-8", newline="\n")
    print(f"{TARGET.name}: {content['years'][0]} to {content['years'][-1]}, "
          + ", ".join(f"{age}: {content[age]['low']} to {content[age]['high']}" for age in SHEETS))


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
