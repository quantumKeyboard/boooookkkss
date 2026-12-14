#!/usr/bin/env python3
"""Builds and checks the fixtures corpus (ticket 002). Standard library only; re-runnable and deterministic.

    python tool/make_fixtures.py generate   # self-generated fixtures (no network)
    python tool/make_fixtures.py corrupt    # corrupt.epub, truncated from a downloaded EPUB
    python tool/make_fixtures.py check [DIR] # validate every file against expected.json and the
                                             # SHA-256 list in SOURCES.md (DIR defaults to fixtures/)

Downloaded fixtures (EPUB, MOBI) are fetched with `bash tool/fetch_fixtures.sh`.
Self-generated content is original text dedicated to the public domain (CC0).
"""
import hashlib
import json
import re
import struct
import sys
import zipfile
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FIX = ROOT / "fixtures"
MAX_BYTES = 5 * 1024 * 1024

# ---------------------------------------------------------------- source text
CHAPTERS = [
    ("The Lighthouse Keeper", [
        "The lamp turned slowly above the grey harbour.",
        "Mara counted the ships as they slid past the rocks.",
        "By midnight the fog had swallowed the whole coast.",
    ]),
    ("A Letter from the Mainland", [
        "The letter arrived folded inside a tin of biscuits.",
        "It said only that the supply boat would be late.",
        "Mara read it twice and set it beside the kettle.",
    ]),
    ("The Last Light", [
        "At dawn the storm finally broke over the water.",
        "Mara climbed the stairs one more time and switched off the lamp.",
        "Somewhere out at sea a ship answered with a single long horn.",
    ]),
]
PASSWORD = "fixture"  # user password of password.pdf


# ---------------------------------------------------------------- PDF writer
class Pdf:
    def __init__(self):
        self.objs = {}
        self.n = 0

    def reserve(self):
        self.n += 1
        return self.n

    def put(self, num, body):
        self.objs[num] = body if isinstance(body, bytes) else body.encode("latin-1")

    def add(self, body):
        num = self.reserve()
        self.put(num, body)
        return num

    def stream(self, extra, data, num=None, encrypt=None):
        num = num or self.reserve()
        raw = data if encrypt is None else encrypt(num, data)
        head = f"<< {extra} /Length {len(raw)} >>\nstream\n".encode("latin-1")
        self.put(num, head + raw + b"\nendstream")
        return num

    def render(self, root, trailer_extra=""):
        out = bytearray(b"%PDF-1.4\n%\xe2\xe3\xcf\xd3\n")
        offs = {}
        for num in sorted(self.objs):
            offs[num] = len(out)
            out += f"{num} 0 obj\n".encode() + self.objs[num] + b"\nendobj\n"
        xref = len(out)
        size = max(self.objs) + 1
        out += f"xref\n0 {size}\n".encode() + b"0000000000 65535 f \n"
        for num in range(1, size):
            out += f"{offs[num]:010d} 00000 n \n".encode()
        out += f"trailer\n<< /Size {size} /Root {root} 0 R {trailer_extra} >>\nstartxref\n{xref}\n%%EOF\n".encode()
        return bytes(out)


def esc(s):
    return s.replace("\\", "\\\\").replace("(", "\\(").replace(")", "\\)")


def text_page_content(title, lines):
    ops = ["BT", "/F1 20 Tf", "72 720 Td", f"({esc(title)}) Tj", "/F1 12 Tf", "0 -36 Td", "18 TL"]
    ops += [f"({esc(line)}) '" for line in lines]
    ops.append("ET")
    return "\n".join(ops).encode("latin-1")


def build_text_pdf(encrypt=None, enc_dict="", trailer_extra=""):
    pdf = Pdf()
    catalog, pages = pdf.reserve(), pdf.reserve()
    font = pdf.add("<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>")
    page_nums, outline_root = [], pdf.reserve()
    items = [pdf.reserve() for _ in CHAPTERS]
    for i, (title, lines) in enumerate(CHAPTERS):
        content = pdf.stream("", text_page_content(f"Chapter {i + 1}: {title}", lines), encrypt=encrypt)
        page_nums.append(pdf.add(
            f"<< /Type /Page /Parent {pages} 0 R /MediaBox [0 0 612 792] "
            f"/Resources << /Font << /F1 {font} 0 R >> >> /Contents {content} 0 R >>"))
    for i, (title, _) in enumerate(CHAPTERS):
        links = f"/Parent {outline_root} 0 R"
        if i > 0:
            links += f" /Prev {items[i - 1]} 0 R"
        if i < len(items) - 1:
            links += f" /Next {items[i + 1]} 0 R"
        pdf.put(items[i], f"<< /Title ({esc(f'Chapter {i + 1}: {title}')}) {links} /Dest [{page_nums[i]} 0 R /Fit] >>")
    pdf.put(outline_root, f"<< /Type /Outlines /First {items[0]} 0 R /Last {items[-1]} 0 R /Count {len(items)} >>")
    pdf.put(pages, f"<< /Type /Pages /Kids [{' '.join(f'{p} 0 R' for p in page_nums)}] /Count {len(page_nums)} >>")
    pdf.put(catalog, f"<< /Type /Catalog /Pages {pages} 0 R /Outlines {outline_root} 0 R >>")
    extra = trailer_extra
    if enc_dict:
        extra += f" /Encrypt {pdf.add(enc_dict)} 0 R"
    return pdf.render(catalog, extra)


# --------------------------------------------------- password PDF (RC4-40, R2)
_PAD = bytes.fromhex("28BF4E5E4E758A4164004E56FFFA01082E2E00B6D0683E802F0CA9FE6453697A")


def rc4(key, data):
    s = list(range(256))
    j = 0
    for i in range(256):
        j = (j + s[i] + key[i % len(key)]) & 255
        s[i], s[j] = s[j], s[i]
    out, i, j = bytearray(), 0, 0
    for b in data:
        i = (i + 1) & 255
        j = (j + s[i]) & 255
        s[i], s[j] = s[j], s[i]
        out.append(b ^ s[(s[i] + s[j]) & 255])
    return bytes(out)


def build_password_pdf():
    doc_id = hashlib.md5(b"boooookkkss-password-fixture").digest()
    pad = lambda pw: (pw.encode("latin-1") + _PAD)[:32]
    owner_pw = "owner-" + PASSWORD
    o = rc4(hashlib.md5(pad(owner_pw)).digest()[:5], pad(PASSWORD))
    p = -4  # all permissions, 32-bit two's complement
    key = hashlib.md5(pad(PASSWORD) + o + struct.pack("<i", p) + doc_id).digest()[:5]
    u = rc4(key, _PAD)

    def encrypt(num, data):
        k = hashlib.md5(key + struct.pack("<I", num)[:3] + b"\x00\x00").digest()[:10]
        return rc4(k, data)

    hexs = lambda b: "<" + b.hex() + ">"
    enc = f"<< /Filter /Standard /V 1 /R 2 /O {hexs(o)} /U {hexs(u)} /P {p} >>"
    return build_text_pdf(encrypt, enc, f"/ID [{hexs(doc_id)} {hexs(doc_id)}]")


# ----------------------------------------------------- scanned (image-only) PDF
FONT = {
    "A": ".###. #...# #...# ##### #...# #...# #...#", "B": "####. #...# #...# ####. #...# #...# ####.",
    "C": ".#### #.... #.... #.... #.... #.... .####", "D": "####. #...# #...# #...# #...# #...# ####.",
    "E": "##### #.... #.... ####. #.... #.... #####", "F": "##### #.... #.... ####. #.... #.... #....",
    "G": ".#### #.... #.... #..## #...# #...# .###.", "H": "#...# #...# #...# ##### #...# #...# #...#",
    "I": "##### ..#.. ..#.. ..#.. ..#.. ..#.. #####", "J": "..### ...#. ...#. ...#. ...#. #..#. .##..",
    "K": "#...# #..#. #.#.. ##... #.#.. #..#. #...#", "L": "#.... #.... #.... #.... #.... #.... #####",
    "M": "#...# ##.## #.#.# #.#.# #...# #...# #...#", "N": "#...# ##..# #.#.# #..## #...# #...# #...#",
    "O": ".###. #...# #...# #...# #...# #...# .###.", "P": "####. #...# #...# ####. #.... #.... #....",
    "Q": ".###. #...# #...# #...# #.#.# #..#. .##.#", "R": "####. #...# #...# ####. #.#.. #..#. #...#",
    "S": ".#### #.... #.... .###. ....# ....# ####.", "T": "##### ..#.. ..#.. ..#.. ..#.. ..#.. ..#..",
    "U": "#...# #...# #...# #...# #...# #...# .###.", "V": "#...# #...# #...# #...# #...# .#.#. ..#..",
    "W": "#...# #...# #...# #.#.# #.#.# ##.## #...#", "X": "#...# #...# .#.#. ..#.. .#.#. #...# #...#",
    "Y": "#...# #...# .#.#. ..#.. ..#.. ..#.. ..#..", "Z": "##### ....# ...#. ..#.. .#... #.... #####",
    " ": "..... ..... ..... ..... ..... ..... .....",
}
SCANNED_PAGES = [["SCANNED FIXTURE", "PAGE ONE", "NO TEXT LAYER"],
                 ["THE LAMP TURNED SLOWLY", "ABOVE THE GREY HARBOUR"],
                 ["PAGE THREE", "END OF SCAN"]]


def raster(lines, w=600, h=800, scale=4):
    rows = [bytearray(b"\xff" * w) for _ in range(h)]
    for li, line in enumerate(lines):
        y0 = 80 + li * 9 * scale
        for ci, ch in enumerate(line):
            glyph = FONT[ch].split()
            for gy, row in enumerate(glyph):
                for gx, c in enumerate(row):
                    if c == "#":
                        for dy in range(scale):
                            for dx in range(scale):
                                rows[y0 + gy * scale + dy][30 + ci * 6 * scale + gx * scale + dx] = 0x20
    return w, h, b"".join(bytes(r) for r in rows)


def build_scanned_pdf():
    pdf = Pdf()
    catalog, pages = pdf.reserve(), pdf.reserve()
    page_nums = []
    for lines in SCANNED_PAGES:
        w, h, pix = raster(lines)
        img = pdf.stream(f"/Type /XObject /Subtype /Image /Width {w} /Height {h} /ColorSpace /DeviceGray "
                         f"/BitsPerComponent 8 /Filter /FlateDecode", zlib.compress(pix, 9))
        content = pdf.stream("", f"q {w} 0 0 {h} 0 0 cm /Im0 Do Q".encode())
        page_nums.append(pdf.add(f"<< /Type /Page /Parent {pages} 0 R /MediaBox [0 0 {w} {h}] "
                                 f"/Resources << /XObject << /Im0 {img} 0 R >> >> /Contents {content} 0 R >>"))
    pdf.put(pages, f"<< /Type /Pages /Kids [{' '.join(f'{p} 0 R' for p in page_nums)}] /Count {len(page_nums)} >>")
    pdf.put(catalog, f"<< /Type /Catalog /Pages {pages} 0 R >>")
    return pdf.render(catalog)


# ------------------------------------------------------------------- CBZ
def png(w, h, shade):
    def chunk(t, d):
        c = struct.pack(">I", len(d)) + t + d
        return c + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    rows = b"".join(b"\x00" + b"".join(bytes(((x * 255 // w + shade * 40) % 256, y * 255 // h, (shade * 60) % 256))
                                       for x in range(w)) for y in range(h))
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b""))


def zip_write(path, entries):
    with zipfile.ZipFile(path, "w") as z:
        for name, data, method in entries:
            zi = zipfile.ZipInfo(name, (2020, 1, 1, 0, 0, 0))
            zi.compress_type = method
            zi.external_attr = 0o644 << 16
            z.writestr(zi, data)


def build_cbz(path):
    zip_write(path, [(f"page-{i:03d}.png", png(200, 300, i), zipfile.ZIP_STORED) for i in range(1, 6)])


# ------------------------------------------------------------------- FB2
def build_fb2():
    body = "".join(
        f"<section><title><p>Chapter {i + 1}: {t}</p></title>" + "".join(f"<p>{l}</p>" for l in ls) + "</section>"
        for i, (t, ls) in enumerate(CHAPTERS))
    return ('<?xml version="1.0" encoding="utf-8"?>\n'
            '<FictionBook xmlns="http://www.gribuser.ru/xml/fictionbook/2.0">'
            '<description><title-info><genre>prose</genre><author><first-name>Fixture</first-name>'
            '<last-name>Author</last-name></author><book-title>The Lighthouse Keeper</book-title>'
            '<lang>en</lang></title-info><document-info><author><nickname>boooookkkss</nickname></author>'
            '<date>2026-12-12</date><id>boooookkkss-fixture-fb2</id><version>1.0</version></document-info>'
            f'</description><body><title><p>The Lighthouse Keeper</p></title>{body}</body></FictionBook>\n').encode()


# ------------------------------------------------------------------- commands
def write(name, data):
    (FIX / name).write_bytes(data)
    print(f"wrote fixtures/{name} ({len(data)} bytes)")


def generate():
    FIX.mkdir(exist_ok=True)
    write("text-outline.pdf", build_text_pdf())
    write("scanned.pdf", build_scanned_pdf())
    write("password.pdf", build_password_pdf())
    build_cbz(FIX / "comic.cbz")
    print("wrote fixtures/comic.cbz")
    write("story.fb2", build_fb2())


def corrupt():
    src = FIX / "alice-in-wonderland.epub"
    if not src.exists():
        sys.exit("fixtures/alice-in-wonderland.epub missing: run `bash tool/fetch_fixtures.sh` first")
    data = src.read_bytes()
    write("corrupt.epub", data[: len(data) // 2])  # drops the zip central directory


def epub_text(path):
    with zipfile.ZipFile(path) as z:
        if z.read("mimetype").strip() != b"application/epub+zip":
            raise ValueError("bad mimetype")
        parts = [z.read(n).decode("utf-8", "replace") for n in z.namelist() if n.endswith((".xhtml", ".html", ".htm"))]
    text = re.sub(r"<[^>]+>", " ", " ".join(parts))
    text = text.replace("&nbsp;", " ").replace(" ", " ")
    return re.sub(r"\s+", " ", text)


def one_chapter():
    """fixtures/one-chapter.epub: Pride and Prejudice with every spine item joined into ONE XHTML (a book without a
    chapter split, for chapter-text cache and re-anchoring tests). Built from fixtures/pride-and-prejudice.epub."""
    src = FIX / "pride-and-prejudice.epub"
    with zipfile.ZipFile(src) as z:
        container = z.read("META-INF/container.xml").decode()
        opf_path = re.search(r'full-path="([^"]+)"', container).group(1)
        base = opf_path.rsplit("/", 1)[0] + "/" if "/" in opf_path else ""
        opf = z.read(opf_path).decode("utf-8")
        hrefs = {m.group(1): m.group(2) for m in re.finditer(r'<item\b[^>]*\bid="([^"]+)"[^>]*\bhref="([^"]+)"', opf)}
        hrefs.update({m.group(2): m.group(1) for m in re.finditer(r'<item\b[^>]*\bhref="([^"]+)"[^>]*\bid="([^"]+)"', opf)})
        spine = re.findall(r'<itemref\b[^>]*\bidref="([^"]+)"', opf)
        bodies = []
        for idref in spine:
            html = z.read(base + hrefs[idref]).decode("utf-8")
            m = re.search(r"<body[^>]*>(.*)</body>", html, re.S)
            if m:
                body = re.sub(r"<img\b[^>]*>", "", m.group(1))
                bodies.append(re.sub(r'\s(?:id|href)="[^"]*"', "", body))
    xhtml = ('<?xml version="1.0" encoding="utf-8"?>\n<!DOCTYPE html>\n'
             '<html xmlns="http://www.w3.org/1999/xhtml"><head><title>Pride and Prejudice</title></head><body>'
             + "\n".join(bodies) + "</body></html>\n").encode("utf-8")
    opf_out = ('<?xml version="1.0" encoding="utf-8"?>\n'
               '<package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="id">'
               '<metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:identifier id="id">boooookkkss-one-chapter</dc:identifier>'
               '<dc:title>Pride and Prejudice (one chapter)</dc:title><dc:creator>Jane Austen</dc:creator>'
               '<dc:language>en</dc:language><meta property="dcterms:modified">2026-12-15T00:00:00Z</meta></metadata>'
               '<manifest><item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>'
               '<item id="text" href="text.xhtml" media-type="application/xhtml+xml"/></manifest>'
               '<spine><itemref idref="text"/></spine></package>\n').encode()
    nav = ('<?xml version="1.0" encoding="utf-8"?>\n<!DOCTYPE html>\n<html xmlns="http://www.w3.org/1999/xhtml" '
           'xmlns:epub="http://www.idpf.org/2007/ops"><head><title>Contents</title></head><body>'
           '<nav epub:type="toc"><ol><li><a href="text.xhtml">Pride and Prejudice</a></li></ol></nav></body></html>\n').encode()
    container_out = ('<?xml version="1.0"?>\n<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">'
                     '<rootfiles><rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>'
                     '</rootfiles></container>\n').encode()
    out = FIX / "one-chapter.epub"
    zip_write(out, [("mimetype", b"application/epub+zip", zipfile.ZIP_STORED),
                    ("META-INF/container.xml", container_out, zipfile.ZIP_DEFLATED),
                    ("OEBPS/content.opf", opf_out, zipfile.ZIP_DEFLATED),
                    ("OEBPS/nav.xhtml", nav, zipfile.ZIP_DEFLATED),
                    ("OEBPS/text.xhtml", xhtml, zipfile.ZIP_DEFLATED)])
    print(f"wrote fixtures/one-chapter.epub ({out.stat().st_size} bytes, {len(bodies)} spine items joined)")


SHA_LINE = re.compile(r"^([0-9a-f]{64})  (\S+)$")


def recorded_hashes(fix):
    """`<sha256>  <file>` lines (sha256sum format) in fix/SOURCES.md."""
    text = (fix / "SOURCES.md").read_text(encoding="utf-8")
    return {m.group(2): m.group(1) for m in map(SHA_LINE.match, text.splitlines()) if m}


def check(fix=FIX):
    fix = Path(fix)
    expected = json.loads((fix / "expected.json").read_text())["files"]
    hashes = recorded_hashes(fix)
    bad = []
    for name, spec in expected.items():
        path = fix / name
        if not path.exists():
            bad.append(f"{name}: missing")
            continue
        data = path.read_bytes()
        if name not in hashes:
            bad.append(f"{name}: no SHA-256 in SOURCES.md")
        elif hashlib.sha256(data).hexdigest() != hashes[name]:
            bad.append(f"{name}: SHA-256 differs from SOURCES.md (tampered or regenerated?)")
        if len(data) >= MAX_BYTES:
            bad.append(f"{name}: >= 5 MB")
        fmt = spec["format"]
        try:
            if fmt == "epub" and not spec.get("corrupt"):
                text = epub_text(path)
                bad += [f"{name}: phrase not found: {p!r}" for p in spec.get("phrases", []) if p not in text]
            elif fmt == "epub":
                try:
                    zipfile.ZipFile(path).testzip()
                    bad.append(f"{name}: should be unreadable but opens")
                except zipfile.BadZipFile:
                    pass
            elif fmt == "mobi" and data[60:68] not in (b"BOOKMOBI", b"TEXtREAd"):
                bad.append(f"{name}: no MOBI/PalmDB signature (HTML error page?)")
            elif fmt == "pdf":
                if not data.startswith(b"%PDF-"):
                    bad.append(f"{name}: not a PDF")
                has_font = b"/Font" in data
                if not spec.get("password") and has_font != spec["has_text_layer"]:
                    bad.append(f"{name}: has_text_layer mismatch")
            elif fmt == "cbz":
                with zipfile.ZipFile(path) as z:
                    if len(z.namelist()) < 5:
                        bad.append(f"{name}: fewer than 5 pages")
            elif fmt == "fb2":
                text = re.sub(r"<[^>]+>", " ", data.decode())
                bad += [f"{name}: phrase not found: {p!r}" for p in spec.get("phrases", []) if p not in text]
        except Exception as e:  # noqa: BLE001 - report every fixture problem together
            bad.append(f"{name}: {e}")
    for line in bad:
        print("FAIL", line)
    print("fixtures check:", "FAILED" if bad else "OK")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    cmds = {"generate": generate, "corrupt": corrupt, "one-chapter": one_chapter, "check": check}
    if len(sys.argv) == 3 and sys.argv[1] == "check":
        check(sys.argv[2])
    elif len(sys.argv) != 2 or sys.argv[1] not in cmds:
        sys.exit(__doc__)
    else:
        cmds[sys.argv[1]]()
