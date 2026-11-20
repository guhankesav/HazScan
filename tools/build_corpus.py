#!/usr/bin/env python3
"""Build HazScanKit/Sources/HazScanCore/Data/corpus.json from the eCFR.

The corpus is the only place regulatory text comes from in the app. Every
passage is taken from one official eCFR rendition and checked against a
second one before it is written:

  1. The eCFR renderer HTML for each section supplies the passage text, the
     official paragraph identifiers (for example "173.185(c)(1)(i)") and the
     cross-references (the links eCFR itself draws).
  2. The eCFR versioner XML for the whole part is the canonical source. Every
     passage taken from the HTML must occur, in document order, in the XML
     text of the same section, character for character after removing
     whitespace. If one does not, the build stops; nothing is written.

Whitespace is the only difference allowed: runs of spaces, line breaks and
<br> tags are collapsed to one space. Nothing else is rewritten.

Each passage stores its section, paragraph identifier, kind, exact text,
table cells (for table rows), cross-references, source URL and SHA-256 of the
text. Sections that are too large to bundle in full (the Hazardous Materials
Table, the special provisions, the vessel stowage codes) are excerpted: the
prose is kept in full, and only the table rows and coded entries used by the
bundled materials are kept. Every kept passage keeps its original position in
the section ("ordinal") so an excerpt never hides where it came from.

Usage:
  python3 tools/build_corpus.py [--date 2026-11-12] [--refresh]
"""
import argparse, datetime, gzip, hashlib, html.parser, json, os, re, sys, time, urllib.request
import xml.etree.ElementTree as ET

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "HazScanKit", "Sources", "HazScanCore", "Data", "corpus.json")
MATERIALS = os.path.join(ROOT, "HazScanKit", "Sources", "HazScanCore", "Data", "materials.json")
CACHE = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".cache")
ECFR = "https://www.ecfr.gov"

PARTS = ["171", "172", "173", "176"]

# Sections copied in full.
FULL = [
    "171.4",
    "172.201", "172.202", "172.203", "172.204", "172.301", "172.302", "172.312", "172.313",
    "172.315", "172.322", "172.400", "172.500", "172.504", "172.604",
    "173.24", "173.150", "173.185", "173.202", "173.242", "173.304", "173.315",
    "176.24", "176.27", "176.30", "176.63", "176.76",
]
# The whole Hazardous Materials Table, all special provisions and all vessel
# stowage codes are bundled in full, so every row of the Table has its text.
FULL += ["172.101", "172.102", "176.84"]
EXCERPTED = []


def table_part173_sections(xml172):
    """Every § 173.x referenced in Column 8A, 8B or 8C of any row."""
    root = ET.fromstring(xml172.replace(b"<br/>", b" "))
    sec = [d for d in root.iter("DIV8") if d.get("N") == "172.101"][0]
    out = set()
    for tr in sec.iter("TR"):
        cells = [" ".join("".join(td.itertext()).split()) for td in tr]
        if len(cells) == 14 and cells[3]:
            for col in (7, 8, 9):
                for tok in re.split(r"[,\s]+", cells[col]):
                    m = re.match(r"^(\d+[a-z]?)(?:\(|$)", tok)
                    if m:
                        out.add("173." + m.group(1))
    return sorted(out)

# Table rows bundled for reference only (no checklist): real examples for the
# inspector edge cases in docs/edge-cases.md. Each is shown verbatim.
# (Reference-only rows are no longer needed: every row with an identification number is bundled.)

# Terms whose presence or absence in the whole of the bundled parts is
# recorded, so the app can state it as a measured fact (ORM-D: edge case 14).
TERMS = ["ORM-D"]

HMT_COLUMNS = ["1", "2", "3", "4", "5", "6", "7", "8A", "8B", "8C", "9A", "9B", "10A", "10B"]

SP_CODE = re.compile(r"^((?:IB|IP|TP|[ABNRTW])?\d+)\s")


# ---------------------------------------------------------------- fetching

def fetch(url, path, refresh):
    if os.path.exists(path) and not refresh:
        return open(path, "rb").read()
    req = urllib.request.Request(url, headers={"Accept-Encoding": "gzip", "User-Agent": "HazScan-corpus-build"})
    for attempt in range(4):
        try:
            with urllib.request.urlopen(req, timeout=300) as r:
                data = r.read()
                if r.headers.get("Content-Encoding") == "gzip":
                    data = gzip.decompress(data)
            break
        except Exception as e:  # network hiccup: retry, then give up loudly
            if attempt == 3:
                raise SystemExit(f"fetch failed: {url}: {e}")
            time.sleep(2 * (attempt + 1))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, "wb").write(data)
    time.sleep(0.3)
    return data


def part_xml(part, date, refresh):
    url = f"{ECFR}/api/versioner/v1/full/{date}/title-49.xml?part={part}"
    return url, fetch(url, os.path.join(CACHE, date, f"part-{part}.xml"), refresh)


def section_html(num, date, refresh):
    part = num.split(".")[0]
    url = f"{ECFR}/api/renderer/v1/content/enhanced/{date}/title-49?part={part}&section={num}"
    return url, fetch(url, os.path.join(CACHE, date, f"section-{num}.html"), refresh).decode("utf-8")


# ---------------------------------------------------------------- text rules

def clean(text):
    """The only normalisation applied: whitespace runs (including no-break
    spaces) become one space, and the ends are trimmed."""
    return " ".join(text.replace(" ", " ").split())


def key(text):
    """Comparison key between the two renditions: all whitespace removed."""
    return "".join(text.split())


def sha256(text):
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


# ---------------------------------------------------------------- HTML blocks

class Blocks(html.parser.HTMLParser):
    """Splits the section <div> of a renderer page into blocks in document
    order: paragraphs, headings, table captions and table rows."""

    BLOCK = {"p", "h1", "h2", "h3", "h5", "h6", "caption"}

    def __init__(self, section):
        super().__init__(convert_charrefs=True)
        self.section = section
        self.depth = 0          # div depth inside the section div; 0 = outside
        self.blocks = []
        self.cur = None         # block being collected
        self.row = None         # table row being collected
        self.cell = None
        self.em = 0
        self.heading = None
        self.in_h4 = False
        self.in_header_div = False
        self.skip = 0           # inside <script>/<style>
        self.skip_div = 0       # inside an editorial box
        self.spans = []         # classes of open <span>s
        self.table = None       # ordinal of the open <table>
        self.tables = 0

    # helpers
    def _text(self, s):
        if self.skip:
            return
        if "fraction" in self.spans:
            # The renderer draws <FR>1/2</FR> of the XML with a fraction
            # slash (U+2044); keep the canonical XML character.
            s = s.replace("\u2044", "/")
        if self.in_h4:
            self.heading += s
            return
        if self.cell is not None:
            self.cell["text"] += s
            self.cell["runs"].append([s, self.em > 0])
        elif self.cur is not None:
            self.cur["text"] += s

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if tag in ("script", "style"):
            self.skip += 1
            return
        if self.depth == 0:
            if tag == "div" and a.get("class") == "section" and a.get("id") == self.section:
                self.depth = 1
            return
        if self.skip_div:
            if tag == "div":
                self.skip_div += 1
            return
        if tag == "div":
            self.depth += 1
            cls = (a.get("class") or "").split()
            # eCFR editorial boxes (amendment cross-reference links, editorial
            # notes) are not regulatory text.
            if "fr-cross-reference" in cls or "editorial-note" in cls:
                self.skip_div = 1
                return
            if a.get("class") == "header":
                self.in_header_div = True
                self.cur = {"tag": "note-header", "cls": "header", "title": None, "text": "", "links": [], "images": 0}
            return
        if tag == "table":
            self.table = self.tables
            self.tables += 1
            return
        if tag == "h4" and self.heading is None:
            self.in_h4 = True
            self.heading = ""
            return
        if tag == "tr":
            self.row = {"tag": "tr", "cells": [], "links": [], "images": 0, "header": False, "table": self.table}
            return
        if tag in ("td", "th") and self.row is not None:
            self.cell = {"text": "", "runs": []}
            if tag == "th":
                self.row["header"] = True
            return
        if tag == "span":
            self.spans.append(a.get("class") or "")
            return
        if tag == "br":
            self._text(" ")
            return
        if tag == "em":
            self.em += 1
            return
        if tag == "img":
            target = self.row if self.row is not None else self.cur
            if target is None and self.blocks:
                # A figure outside any paragraph belongs with the block
                # before it (for example "Figure 1 to paragraph (c)(3)(i)").
                target = self.blocks[-1]
            if target is not None:
                target["images"] += 1
            return
        if tag == "a":
            href = a.get("href") or ""
            cls = a.get("class") or ""
            if "cfr" in cls.split() and href.startswith("/on/"):
                target = self.row if self.row is not None else self.cur
                if target is not None:
                    target["links"].append(href)
            return
        if tag in self.BLOCK and self.row is None:
            self.cur = {"tag": tag, "cls": a.get("class") or "", "title": a.get("data-title"),
                        "text": "", "links": [], "images": 0, "table": self.table}

    def handle_endtag(self, tag):
        if tag in ("script", "style"):
            self.skip -= 1
            return
        if self.depth == 0:
            return
        if self.skip_div:
            if tag == "div":
                self.skip_div -= 1
                if self.skip_div == 0:
                    self.depth -= 1
            return
        if tag == "div":
            if self.in_header_div:
                self.in_header_div = False
                self._close()
            self.depth -= 1
            return
        if tag == "h4" and self.in_h4:
            self.in_h4 = False
            return
        if tag == "table":
            self.table = None
            return
        if tag == "em":
            self.em -= 1
            return
        if tag == "span":
            if self.spans:
                self.spans.pop()
            return
        if tag in ("td", "th") and self.cell is not None:
            self.row["cells"].append(self.cell)
            self.cell = None
            return
        if tag == "tr" and self.row is not None:
            self.blocks.append(self.row)
            self.row = None
            return
        if tag in self.BLOCK and self.row is None:
            self._close()

    def _close(self):
        if self.cur is not None:
            self.blocks.append(self.cur)
            self.cur = None

    def handle_data(self, data):
        if self.depth and not self.skip_div:
            self._text(data)


# ---------------------------------------------------------------- XML check

def xml_sections(xml_bytes):
    root = ET.fromstring(xml_bytes)
    out = {}
    for sec in root.iter("DIV8"):
        parts = []
        for child in sec:
            if child.tag == "HEAD":
                continue
            parts.append("".join(child.itertext()))
        head = sec.find("HEAD")
        out[sec.get("N")] = {"key": key(" ".join(parts)),
                             "heading": clean("".join(head.itertext())) if head is not None else ""}
    appendices = []
    for div in root.iter("DIV9"):
        head = div.find("HEAD")
        appendices.append({"n": div.get("N"), "heading": clean("".join(head.itertext())) if head is not None else ""})
    return out, appendices


# ---------------------------------------------------------------- passages

def xref(href):
    """'/on/2026-11-12/title-49/section-173.185#p-173.185(c)(3)' -> '173.185(c)(3)'"""
    m = re.match(r"^/on/[^/]+/title-49/(.*)$", href)
    if not m:
        return None
    rest = m.group(1)
    if "#p-" in rest:
        return rest.split("#p-", 1)[1]
    m = re.match(r"^section-([\d.]+)$", rest)
    if m:
        return m.group(1)
    m = re.match(r"^part-(\d+)(?:/subpart-([A-Z]+))?$", rest)
    if m:
        return f"part {m.group(1)}" + (f" subpart {m.group(2)}" if m.group(2) else "")
    m = re.match(r"^part-(\d+)/appendix-([A-Za-z]+)", rest)
    if m:
        return f"Appendix {m.group(2)} to Part {m.group(1)}"
    return rest


def depth_of(label):
    return len(re.findall(r"\([^)]*\)", label))


def parent_of(pid):
    m = re.match(r"^(.*)\([^)]*\)$", pid)
    if not m:
        return None
    p = m.group(1)
    return p if "(" in p else None


def build_section(num, date, html_text, xml_info):
    parser = Blocks(num)
    parser.feed(html_text)
    if parser.heading is None:
        raise SystemExit(f"{num}: section not found in renderer HTML")
    heading = re.sub(r"^§\s*[\d.]+\s*", "", clean(parser.heading)).rstrip(".")

    passages = []
    under = None
    region = "body"
    last_code = None
    for ordinal, b in enumerate(parser.blocks):
        links = []
        for h in b["links"]:
            x = xref(h)
            if x and x not in links:
                links.append(x)
        p = {"ordinal": ordinal, "xrefs": links}
        if b["tag"] == "tr":
            cells = [clean(c["text"]) for c in b["cells"]]
            if not any(cells):
                continue
            p["kind"] = "table_header" if b["header"] else "row"
            p["cells"] = cells
            p["text"] = " | ".join(cells)
            # Italic runs of each cell, so that column 2 of the Hazardous
            # Materials Table can tell the proper shipping name (roman) from
            # descriptive text (italics), as 172.101(c)(2) requires.
            p["italic"] = [clean("".join(t for t, it in c["runs"] if it)) for c in b["cells"]]
            if len(b["cells"]) == 14:
                p["names"] = names_from_runs(b["cells"][1]["runs"])
        else:
            text = clean(b["text"])
            if not text:
                continue
            p["text"] = text
            if b["title"]:
                p["kind"] = "paragraph"
                # eCFR marks italic levels inside the id: "(D)(<em>1</em>)".
                p["id"] = re.sub(r"<[^>]+>", "", b["title"])
                region = "body"
            elif b["cls"] == "citation":
                p["kind"] = "source_note"
            elif b["tag"] == "caption" or b["cls"] == "title":
                p["kind"] = "table_title"
            elif b["tag"] in ("h1", "h2", "h3", "h5", "h6") or b["cls"] in ("hd1-paragraph", "headnote"):
                p["kind"] = "heading"
            elif b["tag"] == "note-header":
                p["kind"] = "note_header"
            else:
                p["kind"] = "text"
        if b["images"]:
            p["has_image"] = True
        if b.get("table") is not None:
            p["table"] = b["table"]

        # Region: the Hazardous Materials Table and the two appendices to
        # 172.101 follow paragraph (l)(3) in the document but are not part of it.
        t = p["text"]
        if num == "172.101":
            if p["kind"] == "table_title" and t.startswith("§ 172.101 Hazardous Materials Table"):
                region, under = "hmt", None
            elif p["kind"] == "heading" and t.startswith("Appendix A to § 172.101"):
                region, under = "appendix-a", None
            elif p["kind"] == "heading" and t.startswith("Appendix B to § 172.101"):
                region, under = "appendix-b", None
        p["region"] = region

        if p["kind"] == "paragraph":
            pid = p["id"]
            p["label"] = pid[len(num):]
            p["depth"] = depth_of(p["label"])
            p["parent"] = parent_of(pid)
            under = pid
            last_code = None
        else:
            p["id"] = f"{num}#{ordinal}"
            p["under"] = under
            p["depth"] = (depth_of(under[len(num):]) + 1) if under else 0

        # Coded entries: special provisions (172.102) and stowage codes (176.84).
        if num == "172.102" and p["kind"] == "paragraph":
            m = re.match(r"^\([ivx]+\) (T\d+)\.? ", t)
            if m:
                p["code"] = m.group(1)   # portable tank instructions T50, T75
        if num == "172.102" and region == "body":
            # Each coded entry runs until the next code, heading or numbered
            # paragraph, and takes with it any sub-items and tables that follow
            # it (for example the "a.", "b." items of 181 and Table I of B33).
            # A code starts an entry whatever paragraph style the source used:
            # 398 is set as a sub-item, R1 as an unnumbered paragraph, and
            # IP15/IP22 have their text in the code cell.
            if p["kind"] == "text" and SP_CODE.match(t):
                last_code = SP_CODE.match(t).group(1)
                p["code"] = last_code
            elif p["kind"] == "row" and p["cells"][0] and SP_CODE.match(p["cells"][0] + " ") and (
                    p["cells"][0] == SP_CODE.match(p["cells"][0] + " ").group(1)
                    or not SP_CODE.match(p["cells"][0] + " ").group(1).isdigit()):
                # A cell that is only a code, or starts with a lettered code
                # (IP15). A number followed by text is a table footnote.
                last_code = SP_CODE.match(p["cells"][0] + " ").group(1)
                p["code"] = last_code
            elif p["kind"] == "heading":
                last_code = None
            elif p["kind"] == "table_title" and not (last_code and t.startswith("Table I")):
                last_code = None
            elif last_code and p["kind"] in ("text", "row", "table_title", "table_header", "note_header"):
                p["code"] = last_code
                p["continuation"] = True
        if num == "176.84" and p["kind"] == "row" and p["cells"][0]:
            p["code"] = p["cells"][0]

        p["sha256"] = sha256(t)
        passages.append(p)

    # ---- check every passage against the XML of the same section, in order
    stream = xml_info["key"]
    cursor = 0
    for p in passages:
        k = key(p["text"].replace(" | ", ""))
        at = stream.find(k, cursor)
        if at < 0:
            raise SystemExit(f"{num} {p['id']}: text not found in eCFR XML after position {cursor}:\n  {p['text'][:200]}")
        cursor = at + len(k)
        p["xml_verified"] = True
    if key(xml_info["heading"]).find(key(heading)) < 0:
        raise SystemExit(f"{num}: heading differs between renderer and XML: {heading!r} vs {xml_info['heading']!r}")

    return heading, passages


# ---------------------------------------------------------------- excerpting

def keep_passages(num, passages, materials, hmt_rows, see_entries):
    """For excerpted sections, which passages to keep. Returns (kept, rule)."""
    if num not in EXCERPTED:
        return passages, None
    if num == "172.101":
        un_ids = {r["columns"]["4"] for r in hmt_rows}
        see_ids = {e["passage"] for e in see_entries}
        names = {r["proper_shipping_name"].lower() for r in hmt_rows}
        kept = []
        for p in passages:
            r = p["region"]
            if r == "body":
                kept.append(p)
            elif r == "hmt":
                if p["kind"] in ("table_title", "table_header"):
                    kept.append(p)
                elif p["kind"] == "row" and len(p["cells"]) == 14 and (p["cells"][3] in un_ids or p["id"] in see_ids):
                    kept.append(p)
            elif r in ("appendix-a", "appendix-b"):
                if p["kind"] != "row":
                    kept.append(p)
                elif p["cells"] and _appendix_relevant(_appendix_name(r, p), names):
                    kept.append(p)
        return _table_context(kept), ("Paragraphs (a) to (l) in full. From the Table, the header, the rows for "
                      + ", ".join(sorted(un_ids)) + ", and the \u201csee\u201d entries that refer to them. From Appendices A and B, the introductory text, "
                      "table headings, and the entries whose name is identical to a bundled proper shipping name or is that name followed by a comma and a qualifier.")
    if num == "172.102":
        codes = set()
        for r in hmt_rows:
            codes |= {c.strip() for c in r["columns"]["7"].split(",") if c.strip()}
        kept = [p for p in passages if p["kind"] == "paragraph" or (p["code"] in codes if p.get("code") else p["kind"] != "row")]
        found = {p["code"] for p in kept if p.get("code")}
        if codes - found:
            print(f"note: special provisions cited in the Table but not found in § 172.102: {sorted(codes - found)}")
        return _table_context(kept), ("Paragraphs (a) to (c) in full. From the tables of special provisions, the complete entries for codes "
                      + ", ".join(sorted(codes, key=_code_sort)) + ".")
    if num == "176.84":
        codes = set()
        for r in hmt_rows:
            codes |= {c.strip() for c in r["columns"]["10B"].split(",") if c.strip()}
        kept = [p for p in passages if p["kind"] != "row" or p.get("code") in codes]
        return _table_context(kept), ("Paragraphs (a) to (c) in full. From the tables, the rows for codes "
                      + ", ".join(sorted(codes, key=_code_sort)) + ".")
    return passages, None


def _table_context(kept):
    """Drop the title and header rows of a table none of whose rows is kept."""
    with_rows = {p["table"] for p in kept if p["kind"] == "row" and "table" in p}
    return [p for p in kept
            if not (p["kind"] in ("table_title", "table_header") and "table" in p and p["table"] not in with_rows)]


def _appendix_relevant(name, names):
    """An appendix entry is kept when its name is identical to a bundled
    proper shipping name, or is that name followed by a comma and a qualifier
    (for example "Gasoline, leaded"). The app shows the second kind as a
    related entry, never as a match."""
    n = name.lower()
    return n in names or any(n.startswith(x + ",") for x in names)


def _appendix_name(region, p):
    # Appendix A table 1: name | RQ.  Table 2: radionuclide | atomic number | RQ.
    # Appendix B: S.M.P. | name.
    return p["cells"][1] if region == "appendix-b" else p["cells"][0]


def _code_sort(c):
    m = re.match(r"^([A-Z]*)(\d+)$", c)
    return (m.group(1), int(m.group(2))) if m else (c, 0)


# ---------------------------------------------------------------- HMT rows

def names_from_runs(runs):
    """Proper shipping names in Column 2, from its roman and italic runs.
    § 172.101(c)(2): words in italics are not part of the proper shipping
    name. An italic "or" separates alternative names ("Petrol or Gasoline");
    any other italic run is descriptive and ends the name before it."""
    names, current, ended = [], "", False
    for text, italic in runs:
        if italic:
            if clean(text) == "or":
                if clean(current):
                    names.append(clean(current))
                current, ended = "", False
            elif clean(text):
                if clean(current):
                    names.append(clean(current))
                current, ended = "", True
        elif not ended:
            current += text
        elif clean(text):
            # Roman text after a descriptive italic run: still part of a name.
            current, ended = text, False
    if clean(current):
        names.append(clean(current))
    return [n.rstrip(",").strip() for n in names if n.rstrip(",").strip()]


def hmt_rows_from(passages, materials):
    """Every row of the Table that has an identification number."""
    reviewed = {(m["un_id"], m["proper_shipping_name"]) for m in materials}
    # (the reviewed materials have one name each, so "roman" equals that name)
    rows = []
    for p in passages:
        if p["region"] == "hmt" and p["kind"] == "row" and len(p["cells"]) == 14 and p["cells"][3]:
            cells = p["cells"]
            italic = p["italic"][1]
            names = p["names"] or [cells[1]]
            roman = " or ".join(names)
            rows.append({
                "passage": p["id"],
                "columns": dict(zip(HMT_COLUMNS, cells)),
                "proper_shipping_name": roman,
                "names": names,
                "italic_text": italic,
                "sha256": p["sha256"],
                "coverage": "reviewed" if (cells[3], roman) in reviewed else "table",
            })
    missing = reviewed - {(r["columns"]["4"], r["proper_shipping_name"]) for r in rows}
    if missing:
        raise SystemExit(f"HMT: no row for reviewed materials {sorted(missing)}")
    return rows


SEE = re.compile(r"^(?P<name>.+?),? see (?P<target>.+?)(?:,? etc\.?)?$")


def see_entries_from(passages, hmt_rows):
    """Rows of the Table that only refer to another entry ("Petrol, see
    Gasoline"), kept when every word of the target begins a word of a bundled
    proper shipping name. § 172.101(c)(5) governs their use."""
    names = [r["proper_shipping_name"].lower().split() for r in hmt_rows]
    out = []
    for p in passages:
        if p["region"] != "hmt" or p["kind"] != "row" or len(p["cells"]) != 14 or any(p["cells"][2:]):
            continue
        m = SEE.match(p["cells"][1])
        if not m:
            continue
        target = m.group("target").lower().split()
        # Exact name, or a family name of two words or more ("Lithium
        # batteries etc") each of which begins a word of a bundled name.
        # A one-word target such as "Lithium" (the metal) is not a match.
        exact = any(target == n for n in names)
        family = len(target) >= 2 and any(all(any(w.startswith(t) for w in n) for t in target) for n in names)
        if exact or family:
            out.append({"passage": p["id"], "name": m.group("name"), "target": m.group("target"), "text": p["cells"][1]})
    return out


# ---------------------------------------------------------------- main

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--date", default="2026-11-12")
    ap.add_argument("--refresh", action="store_true", help="ignore the download cache")
    args = ap.parse_args()
    date = args.date

    materials = json.load(open(MATERIALS))["materials"]

    xml = {}
    part_appendices = []
    xml_urls = {}
    term_counts = {t: 0 for t in TERMS}
    for part in PARTS:
        url, data = part_xml(part, date, args.refresh)
        text = "".join(ET.fromstring(data).itertext())
        for t in TERMS:
            term_counts[t] += text.count(t)
        xml_urls[part] = url
        secs, apps = xml_sections(data)
        xml.update(secs)
        for a in apps:
            a["part"] = part
        part_appendices += apps

    extra = [x for x in table_part173_sections(part_xml("172", date, False)[1]) if x not in FULL]
    sections = []
    hmt_rows = None
    see_entries = []
    def order(n):
        a, b = n.split(".")
        m = re.match(r"(\d+)([a-z]?)", b)
        return (int(a), int(m.group(1)), m.group(2))
    for num in sorted(set(FULL + EXCERPTED + extra), key=order):
        html_url, page = section_html(num, date, args.refresh)
        heading, passages = build_section(num, date, page, xml[num])
        if num == "172.101":
            hmt_rows = hmt_rows_from(passages, materials)
            see_entries = see_entries_from(passages, hmt_rows)
        sections.append({"id": num, "heading": heading, "passages": passages, "html_url": html_url,
                         "xml_url": xml_urls[num.split(".")[0]]})

    out_sections = []
    for s in sections:
        num = s["id"]
        kept, rule = keep_passages(num, s["passages"], materials, hmt_rows, see_entries)
        for p in kept:
            p["url"] = f"{ECFR}/on/{date}/title-49/section-{num}" + (f"#p-{p['id']}" if p["kind"] == "paragraph" else "")
        out_sections.append({
            "id": num,
            "citation": f"49 CFR {num}",
            "heading": s["heading"],
            "source_url": f"{ECFR}/on/{date}/title-49/section-{num}",
            "excerpted": rule is not None,
            "excerpt_rule": rule,
            "total_passages": len(s["passages"]),
            "passages": kept,
            "retrieved_from": {"html": s["html_url"], "xml": s["xml_url"]},
        })

    sp_codes = {p["code"] for s_ in out_sections if s_["id"] == "172.102" for p in s_["passages"] if p.get("code")}
    cited = set()
    for r in hmt_rows:
        cited |= {c for c in re.split(r"[,\s]+", r["columns"]["7"]) if c}
    unresolved = sorted(cited - sp_codes, key=_code_sort)
    print(f"special provisions cited in the Table with no text in § 172.102: {unresolved}")

    appendices = [{
        "id": f"Appendix {a['n'].split()[1]} to Part {a['part']}" if a["n"].startswith("Appendix ") else a["n"],
        "label": a["n"],
        "heading": a["heading"],
        "structure": "part",
        "source_url": f"{ECFR}/on/{date}/title-49/part-{a['part']}/appendix-{a['n'].split()[1]}" if a["n"].startswith("Appendix ") else None,
        "bundled": False,
    } for a in part_appendices if a["part"] in ("172", "173")]

    doc = {
        "schema": 2,
        "edition": {
            "label": f"49 CFR, eCFR as of {date}",
            "effective_date": date,
            "source_url": f"{ECFR}/on/{date}/title-49",
            "built": datetime.date.today().isoformat(),
            "method": "eCFR renderer HTML (text, paragraph ids, cross-references) checked against eCFR versioner XML (canonical text); whitespace is the only normalisation",
        },
        "hmt": {"section": "172.101", "columns": HMT_COLUMNS, "rows": hmt_rows, "see_entries": see_entries},
        "part_appendices": appendices,
        "term_search": {"parts": PARTS, "counts": term_counts},
        "unresolved_special_provisions": unresolved,
        "sections": out_sections,
    }
    with open(OUT, "w") as f:
        json.dump(doc, f, ensure_ascii=False, indent=1)
        f.write("\n")
    n = sum(len(s["passages"]) for s in out_sections)
    print(f"wrote {OUT}: {len(out_sections)} sections, {n} passages, {len(hmt_rows)} HMT rows; all XML-verified")


if __name__ == "__main__":
    main()
