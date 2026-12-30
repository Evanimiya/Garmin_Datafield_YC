"""업힐 검출 테스트.  실행: python3 tests/test_course_tool.py"""
import csv, sys, tempfile, unittest
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tools"))
import course_tool as c

LAT = 1 / 111195
LON = LAT / 0.7986


def track(parts, side=None):
    """parts: [(길이 m, 경사 %)], side: (들르는 위치 m, 편도 m, 경사 %). [(북 m, 동 m, 고도)]"""
    pts, y, ele = [(0, 0, 100.0)], 0, 100.0
    for length, grade in parts:
        for _ in range(length // 25):
            y, ele = y + 25, ele + 25 * grade / 100
            pts.append((y, 0, ele))
            if side and y == side[0]:
                out = [(y, x, ele + x * side[2] / 100) for x in range(25, side[1] + 1, 25)]
                pts += out + out[::-1] + [(y, 0, ele)]
    return pts


class CourseTest(unittest.TestCase):
    def run_course(self, pts, wpt=None, saved=None):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / "t.gpx"
            w = f'<wpt lat="{37 + wpt[0] * LAT}" lon="{127 + wpt[1] * LON}"><name>{wpt[2]}</name></wpt>' if wpt else ""
            p.write_text('<gpx xmlns="http://www.topografix.com/GPX/1/1">' + w + "<trk><trkseg>" + "".join(
                f'<trkpt lat="{37 + y * LAT:.7f}" lon="{127 + x * LON:.7f}"><ele>{e:.1f}</ele></trkpt>'
                for y, x, e in pts) + "</trkseg></trk></gpx>", "utf-8")
            if saved:
                with open(p.with_suffix(".csv"), "w", encoding="utf-8-sig", newline="") as f:
                    csv.writer(f).writerows([["start_km", "end_km", "name"], *saved])
            return c.process(p, True)["climbs"]

    CLIMB = [(1000, 0), (6000, 6), (2000, -6)]

    def test_plain(self):
        self.assertEqual(len(self.run_course(track(self.CLIMB))), 1)

    def test_side_trip_flat(self):
        r = self.run_course(track(self.CLIMB, (4000, 1000, 0)))
        self.assertEqual(len(r), 1)
        self.assertGreater(r[0][1], 8500)      # 정상까지 이어진다

    def test_side_trip_down(self):
        self.assertEqual(len(self.run_course(track(self.CLIMB, (4000, 700, -5)))), 1)

    def test_deep_side_trip_needs_aid_waypoint(self):
        t = track(self.CLIMB, (4000, 1000, -6))
        self.assertEqual(len(self.run_course(t)), 2)
        self.assertEqual(len(self.run_course(t, (4000, 1000, "제1보급소"))), 1)
        self.assertEqual(len(self.run_course(t, (4000, 1000, "전망대"))), 2)
        self.assertEqual(len(self.run_course(t, (500, 0, "보급소"))), 2)   # 다른 곳에 있는 보급소

    def test_dip_on_road(self):
        self.assertEqual(len(self.run_course(track([(1000, 0), (2000, 6), (600, -5), (4000, 6), (2000, -6)]))), 1)

    def test_separate_climbs_stay_separate(self):
        t = track([(1000, 0), (4000, 6), (3000, -6), (4000, 6), (2000, -6)])
        self.assertEqual(len(self.run_course(t)), 2)
        self.assertEqual(len(self.run_course(t, (8000, 0, "보급소"))), 2)

    def test_lower_second_climb_stays_separate(self):
        self.assertEqual(len(self.run_course(track([(1000, 0), (4000, 6), (1000, -6), (900, 5), (3000, -5)]))), 2)

    def test_small_bump_not_joined(self):
        self.assertEqual(len(self.run_course(track([(1000, 0), (700, 5), (2000, 0), (5000, 7), (2000, -6)]))), 2)

    def test_saved_names(self):
        t = track(self.CLIMB, (4000, 1000, 0))
        self.assertEqual(self.run_course(t, saved=[(0.8, 4.15, "아래"), (5.8, 9.0, "정상")])[0][3], "정상")
        self.assertEqual(self.run_course(t, saved=[(0.8, 4.15, "아래"), (5.8, 9.0, "")])[0][3], "아래")


if __name__ == "__main__":
    unittest.main()
