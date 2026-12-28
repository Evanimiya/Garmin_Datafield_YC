#!/usr/bin/env python3
"""GPX 코스에서 업힐을 찾아 데이터필드에 넣을 코스 데이터를 만든다.

사용법:  courses 폴더에 GPX 를 넣고   python3 tools/course_tool.py
옵션:    --offline  지도에서 고개 이름을 찾지 않음
업힐 목록은 courses/<코스>.csv 에 저장된다. name 칸을 고치고 다시 실행하면 그 이름이 쓰인다.
"""
import argparse, csv, json, math, re, sys, urllib.parse, urllib.request
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GPX_DIR = ROOT / "courses"
RES = ROOT / "resources" / "courses"

GRID = 50            # 고도 계산 간격 m
SMOOTH = 3           # 앞뒤 몇 칸을 평균할지 (3 = 약 350 m 창)
MIN_LEN = 500        # 업힐 최소 길이 m
MIN_GRADE = 3.0      # 업힐 최소 평균 경사 %
MIN_SCORE = 1500     # 길이(m) x 평균경사(%)
STEP = 500           # 코스 표본 간격 m
MAX_NAME = 5


def dist(a, b):
    la = math.radians((a[0] + b[0]) / 2)
    return math.hypot((a[0] - b[0]) * 111195, (a[1] - b[1]) * 111195 * math.cos(la))


def read_gpx(path):
    root = ET.parse(path).getroot()
    tag = lambda e: e.tag.rsplit("}", 1)[-1]
    for want in ("trkpt", "rtept"):
        pts = []
        for e in root.iter():
            if tag(e) == want:
                ele = next((float(c.text) for c in e if tag(c) == "ele" and c.text), None)
                pts.append((float(e.get("lat")), float(e.get("lon")), ele))
        if len(pts) > 1:
            break
    if len(pts) < 2:
        raise SystemExit(f"{path.name}: 경로 점이 없습니다.")
    if all(p[2] is None for p in pts):
        raise SystemExit(f"{path.name}: 고도 정보가 없습니다. 고도가 포함된 GPX 로 다시 내려받아 주세요.")
    last = next(p[2] for p in pts if p[2] is not None)
    out = []
    for la, lo, el in pts:
        last = last if el is None else el
        out.append((la, lo, last))
    return out


def sampler(pts):
    cum = [0.0]
    for a, b in zip(pts, pts[1:]):
        cum.append(cum[-1] + dist(a, b))
    i = 0

    def at(m):
        nonlocal i
        if m < cum[i]:
            i = 0
        while i < len(cum) - 2 and cum[i + 1] < m:
            i += 1
        seg = cum[i + 1] - cum[i]
        t = 0 if seg == 0 else min(1, max(0, (m - cum[i]) / seg))
        return tuple(pts[i][k] + (pts[i + 1][k] - pts[i][k]) * t for k in range(3))
    return at, cum[-1]


def smooth(v, n):
    return [sum(v[max(0, i - n):i + n + 1]) / len(v[max(0, i - n):i + n + 1]) for i in range(len(v))]


def find_climbs(el):
    """el: GRID 간격 고도. [(시작칸, 끝칸)]"""
    res, i, n = [], 0, len(el)
    while i < n - 1:
        if el[i + 1] <= el[i]:
            i += 1
            continue
        lo, top, j = i, i, i + 1
        while j < n:
            if el[j] > el[top]:
                top = j
            drop = el[top] - el[j]
            if drop > max(15, 0.12 * (el[top] - el[lo])) or (j - top) * GRID > 1200:
                break
            if el[j] < el[lo]:
                break
            j += 1
        s, e = lo, top
        # 앞뒤의 완만한 구간(400 m 평균 2% 미만)은 업힐에서 뺀다
        w = 400 // GRID
        while e - s > w and (el[s + w] - el[s]) / (w * GRID) < 0.02:
            s += 1
        while e - s > w and (el[e] - el[e - w]) / (w * GRID) < 0.01:
            e -= 1
        length = (e - s) * GRID
        grade = (el[e] - el[s]) / length * 100 if length else 0
        if length >= MIN_LEN and grade >= MIN_GRADE and length * grade >= MIN_SCORE:
            res.append((s, e))
        i = max(top, i + 1)
    return res


def osm_names(tops):
    q = "".join(f'node(around:500,{la:.5f},{lo:.5f})[name][~"^(natural|mountain_pass)$"~"^(saddle|yes|peak)$"];'
                for la, lo in tops)
    req = urllib.request.Request("https://overpass-api.de/api/interpreter",
                                 data=urllib.parse.urlencode({"data": f"[out:json][timeout:40];({q});out;"}).encode(),
                                 headers={"User-Agent": "Cockpit540-course-tool"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return pick_names(tops, json.load(r)["elements"])


def pick_names(tops, nodes):
    names = []
    for top in tops:
        best = None
        for nd in nodes:
            tg = nd.get("tags", {})
            nm = tg.get("name:ko") or tg.get("name", "")
            d = dist(top, (nd["lat"], nd["lon"]))
            if not nm or d > 500:
                continue
            is_pass = tg.get("mountain_pass") == "yes" or tg.get("natural") == "saddle"
            key = (0 if is_pass else 1, d)
            if best is None or key < best[0]:
                best = (key, nm)
        names.append(re.sub(r"\s*\(.*?\)|\s+", "", best[1]) if best else "")
    return names


def process(path, offline):
    at, total = sampler(read_gpx(path))
    n = int(total // GRID) + 1
    el = smooth([at(i * GRID)[2] for i in range(n)], SMOOTH)
    climbs = find_climbs(el)
    tops = [at(e * GRID)[:2] for _, e in climbs]

    sheet = path.with_suffix(".csv")
    saved = []
    if sheet.exists():
        with open(sheet, encoding="utf-8-sig", newline="") as f:
            saved = [(float(r["start_km"]), float(r["end_km"]), r["name"].strip()) for r in csv.DictReader(f)]
    names = [""] * len(climbs)
    if saved:
        for k, (s, e) in enumerate(climbs):
            hit = min(saved, key=lambda r: abs(r[1] - e * GRID / 1000))
            if abs(hit[1] - e * GRID / 1000) < 0.5:
                names[k] = hit[2]
    elif climbs and not offline:
        try:
            names = osm_names(tops)
        except Exception as ex:
            print(f"  지도에서 이름을 가져오지 못했습니다 ({ex}). csv 에 직접 적어 주세요.")
    with open(sheet, "w", encoding="utf-8-sig", newline="") as f:
        w = csv.writer(f)
        w.writerow(["no", "start_km", "end_km", "length_km", "gain_m", "grade_pct", "name"])
        for k, (s, e) in enumerate(climbs):
            g, L = el[e] - el[s], (e - s) * GRID
            w.writerow([k + 1, f"{s*GRID/1000:.2f}", f"{e*GRID/1000:.2f}", f"{L/1000:.2f}", round(g), f"{g/L*100:.1f}", names[k]])

    # 누적 상승: 1.5 m 넘게 오를 때만 더해 고도 잡음을 거른다
    asc, cum, ref = [], 0.0, el[0]
    for v in el:
        if v > ref + 1.5:
            cum += v - ref
            ref = v
        elif v < ref:
            ref = v
        asc.append(cum)
    marks = list(range(0, int(total), STEP)) + [int(math.ceil(total / STEP)) * STEP]
    pos, up = [], []
    for m in marks:
        la, lo, _ = at(min(m, total))
        pos += [round(la * 1e5), round(lo * 1e5)]
        up.append(round(asc[min(m // GRID, n - 1)]))
    short = [x[:MAX_NAME] for x in names]
    print(f"\n{path.stem}: {total/1000:.1f} km, 상승 {up[-1]} m, 업힐 {len(climbs)}개")
    for k, (s, e) in enumerate(climbs):
        L = (e - s) * GRID
        print(f"  {k+1}. {s*GRID/1000:6.1f} km 부터 {L/1000:4.1f} km  {(el[e]-el[s])/L*100:4.1f}%  +{el[e]-el[s]:.0f} m  {names[k] or '(이름 없음)'}")
    return {"n": path.stem, "len": round(total), "step": STEP, "pos": pos, "asc": up,
            "climbs": [[s * GRID, e * GRID, round(el[e] - el[s]), nm] for (s, e), nm in zip(climbs, short)]}


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--offline", action="store_true")
    a = ap.parse_args()
    files = sorted(GPX_DIR.glob("*.gpx")) + sorted(GPX_DIR.glob("*.GPX"))
    files = list(dict.fromkeys(f.resolve() for f in files))
    RES.mkdir(parents=True, exist_ok=True)
    for old in RES.glob("*"):
        old.unlink()
    data = [process(f, a.offline) for f in files]
    for i, d in enumerate(data):
        (RES / f"course{i}.json").write_text(json.dumps(d, ensure_ascii=False, separators=(",", ":")), "utf-8")
    if data:
        (RES / "courses.xml").write_text("<resources>\n" + "".join(
            f'  <jsonData id="course{i}" filename="course{i}.json"/>\n' for i in range(len(data))) + "</resources>\n", "utf-8")
    ids = ", ".join(f"Rez.JsonData.course{i}" for i in range(len(data)))
    (ROOT / "source" / "CourseIndex.mc").write_text(
        "import Toybox.Lang;\n\n// tools/course_tool.py 가 자동으로 다시 쓰는 파일\nmodule CourseIndex {\n"
        f"    function ids() {{\n        return [{ids}];\n    }}\n}}\n", "utf-8")
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    import make_fonts
    make_fonts.build([c[3] for d in data for c in d["climbs"]])
    print(f"\n코스 {len(data)}개를 넣었습니다. 이제 ./build.sh 를 실행하세요.")


if __name__ == "__main__":
    main()
