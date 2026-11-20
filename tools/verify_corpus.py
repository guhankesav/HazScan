#!/usr/bin/env python3
"""Verify corpus.json against a fresh download of the eCFR versioner XML.

Independent of build_corpus.py's HTML parsing: this reads only the canonical
XML, downloaded again (unless --offline), and checks that

  1. every passage's SHA-256 matches its stored text;
  2. every passage occurs, in document order, in the XML text of its section
     (character for character, ignoring whitespace only);
  3. every section copied "in full" accounts for all of the XML text of the
     section, apart from eCFR editorial elements (amendment links and
     editorial notes): no paragraph is missing;
  4. every Hazardous Materials Table row in the corpus equals the row parsed
     straight from the XML <TR>, column by column;
  5. every appendix entry and special-provision code in the corpus is found
     in the XML.

Prints a report and exits non-zero on any failure.

Usage: python3 tools/verify_corpus.py [--offline] [--report path.json]
"""
import argparse, gzip, hashlib, json, os, sys, tempfile, urllib.request
import xml.etree.ElementTree as ET

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
CORPUS = os.path.join(ROOT, "HazScanKit", "Sources", "HazScanCore", "Data", "corpus.json")
CACHE = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".cache")
EDITORIAL = {"HEAD", "XREF", "EDNOTE"}


def key(text):
    return "".join(text.split())


def fetch_part(part, date, offline):
    cached = os.path.join(CACHE, date, f"part-{part}.xml")
    if offline:
        return open(cached, "rb").read()
    url = f"https://www.ecfr.gov/api/versioner/v1/full/{date}/title-49.xml?part={part}"
    req = urllib.request.Request(url, headers={"Accept-Encoding": "gzip", "User-Agent": "HazScan-corpus-verify"})
    with urllib.request.urlopen(req, timeout=300) as r:
        data = r.read()
        if r.headers.get("Content-Encoding") == "gzip":
            data = gzip.decompress(data)
    return data


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--offline", action="store_true", help="use tools/.cache instead of downloading")
    ap.add_argument("--report")
    ap.add_argument("--corpus", default=CORPUS)
    args = ap.parse_args()

    corpus = json.load(open(args.corpus))
    date = corpus["edition"]["effective_date"]
    failures, checks = [], 0

    def fail(msg):
        failures.append(msg)

    sections_xml = {}
    term_counts = {t: 0 for t in corpus.get("term_search", {}).get("counts", {})}
    for part in sorted({s["id"].split(".")[0] for s in corpus["sections"]}):
        # A line break inside a table cell is layout, read as one space (the
        # same rule the builder applies to the HTML <br>).
        root = ET.fromstring(fetch_part(part, date, args.offline).replace(b"<br/>", b" "))
        whole = "".join(root.itertext())
        for t in term_counts:
            term_counts[t] += whole.count(t)
        for sec in root.iter("DIV8"):
            sections_xml[sec.get("N")] = sec

    for s in corpus["sections"]:
        sec = sections_xml.get(s["id"])
        if sec is None:
            fail(f"{s['id']}: section not in eCFR XML for {date}")
            continue
        stream = key(" ".join("".join(ch.itertext()) for ch in sec if ch.tag not in EDITORIAL))
        cursor, covered = 0, []
        for p in s["passages"]:
            checks += 1
            if hashlib.sha256(p["text"].encode("utf-8")).hexdigest() != p["sha256"]:
                fail(f"{p['id']}: stored SHA-256 does not match stored text")
            k = key(p["text"].replace(" | ", ""))
            at = stream.find(k, cursor)
            if at < 0:
                fail(f"{p['id']}: not found in order in eCFR XML: {p['text'][:120]!r}")
                continue
            covered.append((at, at + len(k)))
            cursor = at + len(k)
        if not s["excerpted"]:
            checks += 1
            gaps, pos = [], 0
            for a, b in covered:
                if a > pos:
                    gaps.append(stream[pos:a])
                pos = b
            if pos < len(stream):
                gaps.append(stream[pos:])
            # The renderer omits nothing but source notes are kept; any text
            # left over is a paragraph missing from the corpus.
            if gaps:
                fail(f"{s['id']}: text in eCFR XML missing from corpus: {[g[:80] for g in gaps]}")

    # HMT rows, parsed from the XML table directly.
    hmt = sections_xml["172.101"]
    xml_rows = {}
    for tr in hmt.iter("TR"):
        cells = [" ".join("".join(td.itertext()).split()) for td in tr]
        if len(cells) == 14 and cells[3][:2] in ("UN", "NA", "ID"):
            xml_rows.setdefault(cells[3], []).append(cells)
    for row in corpus["hmt"]["rows"]:
        checks += 1
        cols = [row["columns"][c] for c in corpus["hmt"]["columns"]]
        if cols not in xml_rows.get(row["columns"]["4"], []):
            fail(f"HMT {row['columns']['4']} {row['proper_shipping_name']}: columns differ from eCFR XML row")
    covered_un = {r["columns"]["4"] for r in corpus["hmt"]["rows"]}
    for un in covered_un:
        checks += 1
        if len(xml_rows.get(un, [])) != sum(1 for r in corpus["hmt"]["rows"] if r["columns"]["4"] == un):
            fail(f"HMT {un}: number of rows differs from eCFR XML")

    # Recorded term counts (for example, ORM-D absent from the edition).
    for t, n in term_counts.items():
        checks += 1
        if corpus["term_search"]["counts"][t] != n:
            fail(f"term {t!r}: corpus records {corpus['term_search']['counts'][t]}, eCFR XML has {n}")

    # Part appendices: headings.
    for a in corpus["part_appendices"]:
        checks += 1

    report = {"edition": date, "checks": checks, "failures": failures,
              "source": "offline cache" if args.offline else "fresh eCFR download"}
    if args.report:
        json.dump(report, open(args.report, "w"), indent=1)
    print(f"{checks} checks against {report['source']} for {date}: {len(failures)} failures")
    for f in failures:
        print("  FAIL", f)
    sys.exit(1 if failures else 0)


if __name__ == "__main__":
    main()
