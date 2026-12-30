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
DROP = 0.12          # 오른 높이의 이 비율까지 내려가는 것은 같은 업힐로 본다
JOIN_GAP = 2000      # 두 업힐 사이가 이 거리(m) 이하이면 하나로 이을 수 있다
AID_DROP = 0.20      # 사이에 보급소 웨이포인트가 있을 때의 비율
AID_GAP = 3000       # 사이에 보급소 웨이포인트가 있을 때의 거리 m
AID_NEAR = 300       # 보급소가 경로에서 이 거리(m) 안에 있어야 한다
AID = re.compile(r"보급|급수|휴게소|편의점|매점|\bCP ?\d*\b|check ?point|\baid\b|\bfeed|\bwater\b|\bfood\b|rest (area|stop)", re.I)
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


def read_aid(path):
    """GPX 웨이포인트 가운데 보급소로 보이는 것의 [(위도, 경도)]"""
    tag = lambda e: e.tag.rsplit("}", 1)[-1]
    out = []
    for e in ET.parse(path).getroot().iter():
        if tag(e) == "wpt":
            text = " ".join(c.text for c in e if tag(c) in ("name", "desc", "cmt", "sym", "type") and c.text)
            if AID.search(text):
                out.append((float(e.get("lat")), float(e.get("lon"))))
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
            if drop > max(15, DROP * (el[top] - el[lo])) or (j - top) * GRID > 1200:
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


def join_climbs(el, climbs, has_aid=lambda a, b: False):
    """보급소에 들르는 길이나 짧은 내리막, 평지 때문에 나뉜 업힐을 하나로 잇는다.

    find_climbs 는 그 지점까지 오른 높이만 보고 끊으므로, 여기서 앞뒤를 합친 높이로 다시 판단한다.
    has_aid(시작칸, 끝칸): 그 사이에 보급소가 있는지
    """
    res = list(climbs)
    k = 0
    while k < len(res) - 1:
        (s1, e1), (s2, e2) = res[k], res[k + 1]
        aid = has_aid(e1, s2)
        gap = (s2 - e1) * GRID
        drop = el[e1] - min(el[e1:s2 + 1])
        gain = el[e2] - el[s1]
        if (el[e2] > el[e1]                                     # 뒤쪽이 더 높이 올라간다
                and gap <= (AID_GAP if aid else JOIN_GAP)
                and gap <= min(e1 - s1, e2 - s2) * GRID         # 짧은 언덕을 먼 업힐에 붙이지 않는다
                and drop <= max(15, (AID_DROP if aid else DROP) * gain)
                and gain / ((e2 - s1) * GRID) * 100 >= MIN_GRADE):
            res[k:k + 2] = [(s1, e2)]
            k = max(0, k - 1)
        else:
            k += 1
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
    aid = read_aid(path)

    def has_aid(a, b):
        return any(dist(at(i * GRID), w) <= AID_NEAR for i in range(a, b + 1) for w in aid)

    climbs = join_climbs(el, find_climbs(el), has_aid)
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
            if not names[k]:
                # 전에 나뉘어 저장된 업힐이 하나로 이어졌으면 그 안에서 가장 긴 구간의 이름을 쓴다
                inside = [r for r in saved if r[2] and r[0] >= s * GRID / 1000 - 0.5 and r[1] <= e * GRID / 1000 + 0.5]
                if inside:
                    names[k] = max(inside, key=lambda r: r[1] - r[0])[2]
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
