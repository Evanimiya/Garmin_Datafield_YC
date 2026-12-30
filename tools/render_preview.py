#!/usr/bin/env python3
"""README 용 목업(docs/*.png)을 그린다. CockpitView.mc 의 배치를 옮긴 것이라, 화면 배치를 바꾸면 여기도 함께 고친다.
색과 글꼴 기준선은 소스에서, 글자는 540 에 들어가는 resources/fonts 비트맵에서 그대로 읽는다. 값은 모두 예시다. Pillow 필요."""
import math, re
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
W, H, SS, SCALE = 246, 322, 8, 2
NAMES = ["Speed", "Big", "Side", "SideS", "Box", "BoxS", "Avg", "AvgS", "Stat", "Label", "Tiny"]
SPEED, BIG, SIDE, SIDES, BOX, BOXS, AVG, AVGS, STAT, LABEL, TINY = range(11)
BASE = [int(n) for n in re.search(r"BASE = \[(.*?)\]", (ROOT / "source/FontBase.mc").read_text("utf-8"))[1].split(",")]
VIEW = (ROOT / "source/CockpitView.mc").read_text("utf-8")
_light, _dark = re.search(r"if \(light\) \{(.*?)\} else \{(.*?)\n        \}", VIEW, re.S).groups()
THEMES = [{k: "#" + v for k, v in re.findall(r"(\w+) = 0x(\w{6});", part)} for part in (_light, _dark)]


def load_font(name):
    page = Image.open(ROOT / f"resources/fonts/{name}.png").convert("L")
    glyphs = {}
    for line in (ROOT / f"resources/fonts/{name}.fnt").read_text("utf-8").splitlines():
        if line.startswith("char id"):
            v = {k: int(n) for k, n in re.findall(r"(\w+)=(-?\d+)", line)}
            im = page.crop((v["x"], v["y"], v["x"] + v["width"], v["y"] + v["height"]))
            glyphs[chr(v["id"])] = (im, v["xoffset"], v["yoffset"], v["xadvance"])
    return glyphs


FONTS = [load_font(n) for n in NAMES]


def add_climb_name(name):
    """업힐 이름은 코스를 등록할 때 글꼴에 추가되므로, 예시 이름도 make_fonts.py 와 같은 방식으로 만든다."""
    f = ImageFont.truetype(str(ROOT / "tools/fonts/NotoSansKR-Medium.otf"), 11.5)
    for ch in name:
        l, t, r, b = f.getbbox(ch, anchor="ls")
        l, t, r, b = math.floor(l), math.floor(t), math.ceil(r), math.ceil(b)
        im = Image.new("L", (r - l, b - t), 0)
        ImageDraw.Draw(im).text((-l, -t), ch, font=f, fill=255, anchor="ls")
        FONTS[TINY].setdefault(ch, (im, l, BASE[TINY] + t, round(f.getlength(ch))))


class Screen:
    def __init__(self, light, ride):
        self.c, self.r = THEMES[0 if light else 1], ride
        self.im = Image.new("RGB", (W, H), self.c["BG"])
        c = self.c
        self.hr = [c[k] for k in ("GRAY", "BLUE", "GREEN", "YELLOW", "RED")]
        self.pw = [c[k] for k in ("GRAY", "BLUE", "GREEN", "YELLOW", "ORANGE", "RED", "PURPLE")]
        self.cd = [c[k] for k in ("RED", "RED", "ORANGE", "YELLOW", "GREEN", "GREEN", "YELLOW")]
        self.status(), self.top(), self.power(), self.bars_all(), self.boxes()

    def width(self, s, font):
        return sum(FONTS[font][ch][3] for ch in s)

    def text(self, x, base, font, s, color, align=0):
        x -= [0, self.width(s, font) // 2, self.width(s, font)][align]
        for ch in s:
            im, xo, yo, adv = FONTS[font][ch]
            self.im.paste(color, (x + xo, base - BASE[font] + yo), im)
            x += adv

    def shape(self, color, draw):
        """기기의 안티에일리어싱처럼 크게 그린 뒤 줄여서 얹는다."""
        m = Image.new("L", (W * SS, H * SS), 0)
        draw(ImageDraw.Draw(m))
        self.im.paste(color, (0, 0), m.resize((W, H), Image.BOX))

    def poly(self, color, pts):
        self.shape(color, lambda d: d.polygon([(x * SS, y * SS) for x, y in pts], fill=255))

    def rect(self, color, x, y, w, h, r=0):
        self.shape(color, lambda d: d.rounded_rectangle((x * SS, y * SS, (x + w) * SS - 1, (y + h) * SS - 1), r * SS, fill=255))

    def circle(self, color, x, y, r, line=None):
        x, y = x + .5, y + .5
        box = [(x - r) * SS, (y - r) * SS, (x + r) * SS, (y + r) * SS]
        self.shape(color, lambda d: d.ellipse(box, outline=255, width=line * SS) if line else d.ellipse(box, fill=255))

    def status(self):
        c, r = self.c, self.r
        self.text(8, 17, STAT, r["clock"], c["WHITE"])
        self.text(49, 17, STAT, f"{r['temp']}°C", c["WHITE"])
        for right, name, pct in ((134, "G", r["g"]), (184, "V", r["v"])):
            s = f"{pct}%"
            self.text(right, 17, STAT, s, c["WHITE"], 2)
            self.text(right - self.width(s, STAT) - 4, 17, STAT, name, c["LABEL"], 2)

    def top(self):
        c, r = self.c, self.r
        self.text(8, 48, LABEL, "심박", c["LABEL"])
        self.text(7, 77, SIDE, str(r["hr"]), self.hr[r["hr_zone"]])
        self.text(8, 97, AVGS, f"평균 {r['avg_hr']}", c["WHITE"])
        self.text(123, 37, LABEL, "속도 km/h", c["LABEL"], 1)
        self.text(123, 88, SPEED, f"{r['speed']:.1f}", c["WHITE"], 1)
        self.text(123, 107, AVG, f"평균 {r['avg_speed']:.1f}", c["WHITE"], 1)
        self.text(238, 48, LABEL, "경사도 %", c["LABEL"], 2)
        g = r["grade"]
        self.text(239, 77, SIDES if abs(g) >= 9.95 else SIDE, f"{g:.1f}", c["WHITE"], 2)
        h = min(abs(g), 12) + 2
        if g < 0:
            self.poly(c["BLUE"], [(198, 97 - h), (238, 97), (198, 97)])
        else:
            self.poly(c["ORANGE"], [(198, 97), (238, 97), (238, 97 - h)])

    def power(self):
        c, r = self.c, self.r
        self.text(68, 154, BIG, str(r["p3"]), self.pw[r["p_zone"]], 2)
        self.text(73, 136, LABEL, "3초 파워", c["LABEL"])
        self.text(73, 154, AVGS, f"평균 {r['avg_p']}", c["WHITE"])
        self.text(183, 154, BIG, str(r["cad"]), self.cd[r["cad"] // 10 - 4], 2)
        self.text(192, 136, LABEL, "케이던스", c["LABEL"])
        self.text(192, 154, AVGS, f"평균 {r['avg_cad']}", c["WHITE"])

    def bars_all(self):
        r = self.r
        self.bars(5, r["p_min"], self.pw, [f"Z{i}" for i in range(1, 8)], r["p_zone"])
        self.bars(132, r["cad_min"], self.cd, ["40", "50", "60", "70", "80", "90", "100"], r["cad"] // 10 - 4)

    def bars(self, x0, mins, colors, names, current):
        for i in range(7):
            x, h = x0 + i * 16, max(1, int(mins[i] * 10 / max(mins) + .5))
            self.rect(colors[i], x, 187 - h, 14, h)
            self.text(x + 7, 185 - h, TINY, str(mins[i]), self.c["WHITE"], 1)
            self.text(x + 7, 198, TINY, names[i], self.c["WHITE" if i == current else "LABEL"], 1)

    def boxes(self):
        for i, cell in enumerate(self.r["cells"]):
            x, y = 5 + i % 4 * 60, 207 + i // 4 * 38
            self.rect(self.c["BOX"], x, y, 57, 35, 4)
            label, value = cell[:2]
            extra = cell[2] if len(cell) > 2 else None
            self.text(x + (1 if self.width(label, TINY) > 51 else 5), y + 11, TINY, label,
                      self.c["YELLOW" if extra == "climb" else "LABEL"])
            total = self.width(value, BOX) + 1 + self.width("km", TINY)
            vx = x + 3 if extra == "km" and 50 < total <= 53 else x + 5
            self.text(vx, y + 31, BOXS if self.width(value, BOX) > 51 else BOX, value, self.c["WHITE"])
            if extra == "wind":
                self.wind(x + 45, y + 22)
            elif extra == "km":
                if total <= 53:
                    self.text(vx + self.width(value, BOX) + 1, y + 31, TINY, "km", self.c["LABEL"])
            elif extra == "right":
                self.turn_right(x + 47, y)

    def wind(self, cx, cy):
        c, heading = self.c, self.r["heading"]
        self.circle(c["DIM"], cx, cy, 9.5, 1)
        n = math.radians(-heading)
        self.circle(c["RED"], cx + 9 * math.sin(n), cy - 9 * math.cos(n), 2.5)
        rel = (self.r["wind_from"] - heading + 180) % 360 - 180
        color = c["ORANGE"] if abs(rel) < 60 else c["GREEN"] if abs(rel) > 120 else c["LABEL"]
        s, k = math.sin(math.radians(rel)), math.cos(math.radians(rel))
        self.poly(color, [(cx + .5 + px * k - py * s, cy + .5 + px * s + py * k)
                          for px, py in ((0, 7), (-5, 0), (-2, 0), (-2, -6), (2, -6), (2, 0), (5, 0))])

    def turn_right(self, cx, y):
        g = self.c["GREEN"]
        self.rect(g, cx - 5, y + 21, 3, 10)
        self.rect(g, cx - 5, y + 21, 8, 3)
        self.poly(g, [(cx + 2, y + 17), (cx + 7, y + 22.5), (cx + 2, y + 28)])


COURSE = dict(
    clock="08:58", temp=18, g=76, v=75, hr=160, hr_zone=3, avg_hr=146, speed=10.3, avg_speed=27.7, grade=6.6,
    p3=255, p_zone=3, avg_p=183, cad=66, avg_cad=77, heading=0, wind_from=315,
    p_min=[10, 27, 6, 27, 5, 0, 0], cad_min=[0, 0, 22, 13, 21, 9, 0],
    cells=[("전체 km", "95.7"), ("주행 km", "35.5"), ("잔여 km", "60.2"), ("ETA", "11:08"),
           ("구룡령", "3/7", "climb"), ("정상 km", "2.9"), ("누적 m", "432"), ("잔여 m", "841"),
           ("북서풍", "3.2", "wind"), ("3보급소", "8.4", "km"), ("운동시간", "1:16:55"), ("소모 kJ", "845")])
FREE = dict(
    clock="16:20", temp=8, g=68, v=60, hr=134, hr_zone=2, avg_hr=138, speed=31.4, avg_speed=27.0, grade=0.4,
    p3=175, p_zone=1, avg_p=176, cad=86, avg_cad=82, heading=0, wind_from=315,
    p_min=[22, 48, 31, 26, 8, 2, 0], cad_min=[0, 2, 9, 24, 61, 28, 3],
    cells=[("주행 km", "62.4"), ("운동시간", "2:18:40"), ("상승 m", "540"), ("북서풍", "3.2", "wind"),
           ("NP W", "205"), ("IF", "0.82"), ("TSS", "155"), ("소모 kJ", "1464"),
           ("5분 파워", "214"), ("20분 최고", "221"), ("해발 m", "128"), ("일몰까지", "1:02")])
NIGHT = {**FREE, "clock": "19:45", "temp": 2,
         "cells": FREE["cells"][:11] + [("일출까지", "11:59")]}

if __name__ == "__main__":
    add_climb_name("구룡령")
    out = ROOT / "docs"
    out.mkdir(exist_ok=True)
    for name, light, ride in (("course-day", True, COURSE), ("free-day", True, FREE), ("free-night", False, NIGHT)):
        im = Screen(light, ride).im
        im.resize((W * SCALE, H * SCALE), Image.NEAREST).save(out / f"{name}.png", optimize=True)
        print(f"docs/{name}.png")
