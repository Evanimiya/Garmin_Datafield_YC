#!/usr/bin/env python3
"""화면에 쓰는 글자만 골라 가민용 비트맵 폰트(.fnt/.png)를 만든다. course_tool.py 가 자동으로 부른다."""
import math, re, sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parent.parent
SRC = Path(__file__).resolve().parent / "fonts"
OUT = ROOT / "resources" / "fonts"
SEMI600, SEMI700, COND = "BarlowSemiCondensed-600.ttf", "BarlowSemiCondensed-700.ttf", "BarlowCondensed-600.ttf"
NUM = "0123456789.-"
LATIN = "".join(chr(c) for c in range(0x20, 0x7F)) + "°"

# (상수명, 리소스명, 라틴 폰트, 크기, 글자)
FONTS = [
    ("SPEED", "Speed", SEMI700, 68, NUM),
    ("BIG", "Big", SEMI700, 41, NUM),
    ("SIDE", "Side", SEMI700, 32, NUM),
    ("SIDES", "SideS", SEMI700, 26, NUM),
    ("BOX", "Box", COND, 23.5, NUM + ":/%"),
    ("BOXS", "BoxS", COND, 18.5, NUM + ":/%"),
    ("AVG", "Avg", SEMI600, 17, NUM + " 평균"),
    ("AVGS", "AvgS", SEMI600, 14, NUM + " 평균"),
    ("STAT", "Stat", SEMI600, 15, NUM + ":%°CGV "),
    ("LABEL", "Label", SEMI600, 12, None),
    ("TINY", "Tiny", SEMI600, 11.5, None),
]


def used_hangul(names):
    text = "".join("".join(re.findall(r'"([^"\n]*)"', p.read_text("utf-8")))
                   for p in sorted((ROOT / "source").glob("*.mc")))
    return "".join(sorted({c for c in text + "".join(names) if ord(c) > 0x7F and c != "°"}))


def build(names=()):
    OUT.mkdir(parents=True, exist_ok=True)
    # 코스 기점의 고개 이름에 자주 나오는 글자도 넣는다
    extra = used_hangul([*names, (Path(__file__).resolve().parent / "names.txt").read_text("utf-8")])
    kr_cmap = TTFont(SRC / "NotoSansKR-Medium.otf").getBestCmap()
    xml, consts, bases = [], [], []
    for idx, (const, name, latin, size, chars) in enumerate(FONTS):
        chars = LATIN + extra if chars is None else chars
        la = ImageFont.truetype(str(SRC / latin), size)
        kr = ImageFont.truetype(str(SRC / "NotoSansKR-Medium.otf"), size)
        cmap = TTFont(SRC / latin).getBestCmap()
        base = math.ceil(size * 0.92)
        height = base + math.ceil(size * 0.24)
        glyphs = []
        for ch in dict.fromkeys(chars):
            if ord(ch) in cmap:
                f = la
            elif ord(ch) in kr_cmap:
                f = kr
            else:
                print(f"  글꼴에 없는 글자는 건너뜁니다: {ch}")
                continue
            l, t, r, b = f.getbbox(ch, anchor="ls")
            l, t, r, b = math.floor(l), math.floor(t), math.ceil(r), math.ceil(b)
            w, h = max(1, r - l), max(1, b - t)
            im = Image.new("L", (w, h), 0)
            ImageDraw.Draw(im).text((-l, -t), ch, font=f, fill=255, anchor="ls")
            glyphs.append((ch, im, l, base + t, round(f.getlength(ch))))
        width = 256
        x = y = 1
        row = 0
        pos = []
        for ch, im, xo, yo, adv in glyphs:
            if x + im.width + 1 > width:
                x, y, row = 1, y + row + 1, 0
            pos.append((x, y))
            x += im.width + 1
            row = max(row, im.height)
        page = Image.new("L", (width, y + row + 1), 0)
        lines = [f'info face="{name}" size={math.ceil(size)} bold=0 italic=0 unicode=1',
                 f'common lineHeight={height} base={base} scaleW={page.width} scaleH={page.height} pages=1 packed=0',
                 f'page id=0 file="{name}.png"', f"chars count={len(glyphs)}"]
        for (ch, im, xo, yo, adv), (px, py) in sorted(zip(glyphs, pos), key=lambda g: ord(g[0][0])):
            page.paste(im, (px, py))
            lines.append(f"char id={ord(ch)} x={px} y={py} width={im.width} height={im.height} "
                         f"xoffset={xo} yoffset={yo} xadvance={adv} page=0 chnl=15")
        page.save(OUT / f"{name}.png")
        (OUT / f"{name}.fnt").write_text("\n".join(lines) + "\n", "utf-8")
        xml.append(f'  <font id="{name}" filename="{name}.fnt" antialias="true"/>')
        consts.append(f"    const {const} = {idx};")
        bases.append(str(base))
    (OUT / "fonts.xml").write_text("<fonts>\n" + "\n".join(xml) + "\n</fonts>\n", "utf-8")
    (ROOT / "source" / "FontBase.mc").write_text(
        "import Toybox.Lang;\n\n// tools/make_fonts.py 가 자동으로 다시 쓰는 파일\nmodule FontBase {\n"
        + "\n".join(consts) + f"\n    const BASE = [{', '.join(bases)}];\n    const KO = \"{extra}\";\n}}\n", "utf-8")


if __name__ == "__main__":
    build(sys.argv[1:])
    print("폰트를 만들었습니다.")
