import csv
import json
import sys

def main():
    if len(sys.argv) != 3:
        print("Usage: python json_to_csv.py input.json output.csv")
        sys.exit(1)

    in_json = sys.argv[1]
    out_csv = sys.argv[2]

    with open(in_json, "r", encoding="utf-8") as f:
        rows = json.load(f)

    if not rows:
        with open(out_csv, "w", newline="", encoding="utf-8") as f:
            f.write("")
        return

    keys = sorted({k for r in rows for k in r.keys()})

    with open(out_csv, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=keys)
        w.writeheader()
        w.writerows(rows)

if __name__ == "__main__":
    main()
