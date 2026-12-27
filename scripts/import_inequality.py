"""How wealth, income and company profits are spread -> public/data/verteilung.json

Once a year, best in spring: download the Excel file "Statistischer Bericht - Körperschaftsteuerstatistik"
from the page in COMPANIES and run
    python scripts/import_inequality.py path/to/file.xlsx
People come straight from the World Inequality Database, the European Central Bank and Eurostat.
"""
import csv
import io
import json
import re
import struct
import sys
import urllib.request
import zipfile
import zlib
from datetime import datetime, timezone
from pathlib import Path

import update
from import_profits import sheet_rows

TARGET = Path(__file__).resolve().parent.parent / "public" / "data" / "verteilung.json"
COMPANIES = "https://www.destatis.de/DE/Themen/Staat/Steuern/Unternehmenssteuern/_inhalt.html"
WID = "https://wid.world/bulk_download/wid_all_data.zip"
WID_FILE = "WID_data_DE.csv"
# Adults, couples split equally. scainc: income after taxes and cash benefits, shweal: net wealth
SERIES = {"wealth": "shweal992j", "income": "scainc992j"}
FIRST_YEAR = 1991
ECB = "https://data-api.ecb.europa.eu/service/data/DWA/Q.DE.S14.{key}.S.N?format=csvdata&detail=dataonly&lastNObservations=1"
ECB_KEYS = {"top10": "_Z._Z.NWA.T10.PT", "bottom50": "_Z._Z.NWA.B50.PT",
            "top10_household": "N.LE.NWA.D10.EUR_R_NH", "bottom50_household": "N.LE.NWA.B50.EUR_R_NH", "median_household": "N.LE.NWA._Z.EUR_MD"}
SMALL = ("0 bis 1", "1 bis 5 000", "5 000 bis 10 000", "10 000 bis 15 000")  # together almost half of all with a profit
LARGE = "5 Mill. oder mehr"


def wid_file() -> str:
    """One file out of the archive of 1 GB, read with range requests."""
    def part(first: int, last: int) -> bytes:
        request = urllib.request.Request(WID, headers={"Range": f"bytes={first}-{last}"})
        with urllib.request.urlopen(request, timeout=60) as response:
            if response.status != 206:
                raise SystemExit("wid.world no longer sends parts of the archive")
            return response.read()

    with urllib.request.urlopen(urllib.request.Request(WID, method="HEAD"), timeout=60) as response:
        size = int(response.headers["Content-Length"])
    tail = part(size - 70_000, size - 1)
    length, start = struct.unpack("<II", tail[tail.rindex(b"PK\5\6") + 12:][:8])
    directory, at = part(start, start + length - 1), 0
    while directory[at:at + 4] == b"PK\1\2":
        packed, = struct.unpack("<I", directory[at + 20:at + 24])
        name, extra, comment = struct.unpack("<HHH", directory[at + 28:at + 34])
        offset, = struct.unpack("<I", directory[at + 42:at + 46])
        if directory[at + 46:at + 46 + name].decode() == WID_FILE:
            begin = offset + 30 + sum(struct.unpack("<HH", part(offset, offset + 29)[26:]))
            return zlib.decompress(part(begin, begin + packed - 1), -15).decode("utf-8")
        at += 46 + name + extra + comment
    raise SystemExit(f"{WID_FILE} is not in the archive")


def people(text: str) -> dict:
    """Shares in percent of the poorer half, the next 40 %, the next 9 % and the richest 1 %."""
    shares: dict[tuple[str, str], dict[int, float]] = {}
    for row in csv.reader(io.StringIO(text), delimiter=";"):
        if row[1] in SERIES.values() and row[2] in ("p0p50", "p50p90", "p90p100", "p99p100") and int(row[3] if row[3].isdigit() else 0) >= FIRST_YEAR:
            shares.setdefault((row[1], row[2]), {})[int(row[3])] = float(row[4]) * 100
    result = {}
    for name, code in SERIES.items():
        half, middle, tenth, top = (shares[code, p] for p in ("p0p50", "p50p90", "p90p100", "p99p100"))
        years = sorted(half)
        if years != list(range(FIRST_YEAR, years[-1] + 1)) or any(abs(half[y] + middle[y] + tenth[y] - 100) > 0.2 for y in years):
            raise SystemExit(f"{name}: {years[0]} to {years[-1]}, shares do not add up")
        result[name] = {"years": years, "half": [round(half[y], 1) for y in years], "middle": [round(middle[y], 1) for y in years],
                        "next": [round(tenth[y] - top[y], 1) for y in years], "top": [round(top[y], 1) for y in years]}
    return result


def central_bank() -> dict:
    result: dict = {}
    for name, key in ECB_KEYS.items():
        with urllib.request.urlopen(ECB.format(key=key), timeout=60) as response:
            row, = csv.DictReader(io.StringIO(response.read().decode("utf-8")))
        if result.setdefault("period", row["TIME_PERIOD"]) != row["TIME_PERIOD"]:
            raise SystemExit(f"{key}: other quarter")
        value = float(row["OBS_VALUE"])
        # per household in thousands of euros, the median in euros
        result[name] = round(value, 1) if key.endswith("PT") else round(value * (1 if key.endswith("MD") else 1000), -3)
    return result


def survey() -> dict:
    """The yearly household survey of the EU, as a second view of incomes."""
    table = update.eurostat_table("ilc_di01", "quant_inc", unit="EUR", statinfo="SHARE", quant_inc=["D1", "D2", "D3", "D4", "D5", "P100"])
    year = max(table["P100"])
    return {"year": year, "half": round(sum(table[f"D{n}"][year] for n in range(1, 6)), 1), "top": round(table["P100"][year], 1)}


def companies(file: str) -> dict:
    """Corporations by size of their taxable income; groups that file one tax return count once."""
    with zipfile.ZipFile(file) as book:
        sheets = re.findall(r'<sheet [^>]*name="(73211-\d\d)"', book.read("xl/workbook.xml").decode("utf-8"))
        for sheet in sheets:
            rows = [list(row.values()) for row in sheet_rows(book, sheet)]
            title = " ".join(" ".join(row) for row in rows[:3])
            if "Unbeschränkt" in title and "Größenklassen" in title:
                break
        else:
            raise SystemExit("no table by size")
    year = int(re.search(r"Einkünfte (20\d\d)", title)[1])
    begin = next(i for i, row in enumerate(rows) if row and row[0].startswith("Gewinnfälle"))
    cells = {row[0].removeprefix("davon ").strip(): (int(row[1]), 0.0 if row[2] == "-" else float(row[2]) / 1e6) for row in rows[begin:] if len(row) > 2 and row[1].isdigit()}
    count, profit = cells["Gewinnfälle insgesamt"]
    losses = next(int(row[1]) for row in rows if row and row[0].startswith("Verlustfälle"))
    small = [cells[name] for name in SMALL]
    large = cells[LARGE]
    share = lambda part, whole: round(part / whole * 100, 1)  # noqa: E731
    number = {"half": share(sum(n for n, _ in small), count), "top": share(large[0], count)}
    earned = {"half": share(sum(p for _, p in small), profit), "top": share(large[1], profit)}
    for group in (number, earned):
        group["middle"] = round(100 - group["half"] - group["top"], 1)
    if not (40 < number["half"] < 55 and 0.5 < number["top"] < 1.5):
        raise SystemExit(f"other size classes needed: {number}")
    return {"year": year, "count": count, "large_count": large[0], "profit": round(profit, 1), "no_profit": share(losses, losses + count), "companies": number, "profits": earned}


def main(file: str) -> None:
    content = {"schema_version": 1, "generated_at": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
               **people(wid_file()), "ecb": central_bank(), "survey": survey(), "companies": companies(file)}
    TARGET.write_text(json.dumps(content, ensure_ascii=False, indent=1) + "\n", "utf-8", newline="\n")
    print(f"{TARGET.name}: people until {content['wealth']['years'][-1]}, companies {content['companies']['year']}")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
