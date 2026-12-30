import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.WatchUi;

class CockpitView extends WatchUi.DataField {
    // 색은 applyTheme() 에서 정한다. WHITE 는 기본 글자색 (밝은 화면에서는 검정)
    var BG;
    var BOX;
    var WHITE;
    var LABEL;
    var DIM;
    var GRAY;
    var BLUE;
    var GREEN;
    var YELLOW;
    var ORANGE;
    var RED;
    var PURPLE;
    var _light;

    var _m;
    var _dc;
    var _fonts;
    var _hrColors;
    var _pwColors;
    var _cdColors;
    var _cdNames;

    function initialize(model) {
        DataField.initialize();
        _m = model;
        applyTheme(_m.light);
        _cdNames = ["40", "50", "60", "70", "80", "90", "100"];
        _fonts = [
            WatchUi.loadResource(Rez.Fonts.Speed),
            WatchUi.loadResource(Rez.Fonts.Big),
            WatchUi.loadResource(Rez.Fonts.Side),
            WatchUi.loadResource(Rez.Fonts.SideS),
            WatchUi.loadResource(Rez.Fonts.Box),
            WatchUi.loadResource(Rez.Fonts.BoxS),
            WatchUi.loadResource(Rez.Fonts.Avg),
            WatchUi.loadResource(Rez.Fonts.AvgS),
            WatchUi.loadResource(Rez.Fonts.Stat),
            WatchUi.loadResource(Rez.Fonts.Label),
            WatchUi.loadResource(Rez.Fonts.Tiny)
        ];
    }

    function applyTheme(light) {
        _light = light;
        if (light) {
            BG = 0xFFFFFF;
            BOX = 0xE6EAEE;
            WHITE = 0x000000;
            LABEL = 0x2E3841;
            DIM = 0x66717C;
            GRAY = 0x66717C;
            BLUE = 0x1260D6;
            GREEN = 0x07823A;
            YELLOW = 0xB07400;
            ORANGE = 0xE35205;
            RED = 0xD40F0F;
            PURPLE = 0x8526CC;
        } else {
            BG = 0x000000;
            BOX = 0x232B33;
            WHITE = 0xFFFFFF;
            LABEL = 0xE8EDF2;
            DIM = 0xA3ADB7;
            GRAY = 0xA3ADB7;
            BLUE = 0x4F9BFF;
            GREEN = 0x3BD67A;
            YELLOW = 0xFFCB2B;
            ORANGE = 0xFF8A2B;
            RED = 0xFF4A40;
            PURPLE = 0xC282FF;
        }
        _hrColors = [GRAY, BLUE, GREEN, YELLOW, RED];
        _pwColors = [GRAY, BLUE, GREEN, YELLOW, ORANGE, RED, PURPLE];
        _cdColors = [RED, RED, ORANGE, YELLOW, GREEN, GREEN, YELLOW];
    }

    function onShow() {
        _m.loadSlots();
    }

    function onTimerStart() {
        _m.loadProfile();
    }

    function onTimerLap() {
        _m.lap();
    }

    function onTimerReset() {
        _m.reset();
    }

    function compute(info) {
        _m.fieldBg = getBackgroundColor();
        _m.compute(info);
    }

    // 글자의 밑줄(baseline) 위치로 그린다. align: 0 왼쪽, 1 가운데, 2 오른쪽
    function text(x, base, font, s, color, align) {
        var j = Graphics.TEXT_JUSTIFY_LEFT;
        if (align == 1) { j = Graphics.TEXT_JUSTIFY_CENTER; }
        if (align == 2) { j = Graphics.TEXT_JUSTIFY_RIGHT; }
        _dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        _dc.drawText(x, base - FontBase.BASE[font], _fonts[font], s, j);
    }

    function num(v) {
        return v == null ? "--" : Math.round(v).toNumber().toString();
    }

    function dec1(v) {
        return v == null ? "--" : v.format("%.1f");
    }

    function onUpdate(dc) {
        if (_m.light != _light) { applyTheme(_m.light); }
        _dc = dc;
        dc.setColor(BG, BG);
        dc.clear();
        if (dc has :setAntiAlias) { dc.setAntiAlias(true); }

        if (dc.getWidth() < 240 || dc.getHeight() < 316) {
            text(dc.getWidth() / 2, dc.getHeight() / 2, FontBase.STAT, kmh(_m.speed), WHITE, 1);
            return;
        }
        drawStatus();
        drawTop();
        drawPower();
        drawBars();
        drawBoxes();
        _dc = null;
    }

    function kmh(v) {
        return v == null ? "--" : dec1(v * 3.6);
    }

    // ---- 상단 바 ----
    // 레이더가 연결되면 540 이 오른쪽 위(약 60x32)에 아이콘을 덮으므로 x 184 까지만 쓴다

    function drawStatus() {
        var c = System.getClockTime();
        text(8, 17, FontBase.STAT, c.hour.format("%02d") + ":" + c.min.format("%02d"), WHITE, 0);
        text(49, 17, FontBase.STAT, num(_m.temperature) + "°C", WHITE, 0);
        battery(134, "G", System.getSystemStats().battery);
        battery(184, "V", _m.radarBatt);
    }

    function battery(right, name, pct) {
        var p = pct == null ? null : pct.toNumber();
        var s = p == null ? "--" : p.toString() + "%";
        var color = WHITE;
        if (p != null && p <= 20) { color = p <= 10 ? RED : ORANGE; }
        text(right, 17, FontBase.STAT, s, color, 2);
        text(right - _dc.getTextWidthInPixels(s, _fonts[FontBase.STAT]) - 4, 17, FontBase.STAT, name, LABEL, 2);
    }

    // ---- 심박 / 속도 / 경사도 ----

    function drawTop() {
        text(8, 48, FontBase.LABEL, "심박", LABEL, 0);
        text(7, 77, FontBase.SIDE, num(_m.hr), zoneColor(_hrColors, _m.hrColor), 0);
        text(8, 97, FontBase.AVGS, "평균 " + num(_m.avgHr), WHITE, 0);

        var sp = kmh(_m.speed);
        if (_m.speed != null && _m.speed * 3.6 >= 99.95) { sp = num(_m.speed * 3.6); }
        text(123, 37, FontBase.LABEL, "속도 km/h", LABEL, 1);
        text(123, 88, FontBase.SPEED, sp, WHITE, 1);
        text(123, 107, FontBase.AVG, "평균 " + kmh(_m.avgSpeed), WHITE, 1);

        var g = _m.grade;
        text(238, 48, FontBase.LABEL, "경사도 %", LABEL, 2);
        var wide = g != null && (g <= -9.95 || g >= 9.95);
        if (g != null && g < 0.05 && g > -0.05) { g = 0.0; }
        text(239, 77, wide ? FontBase.SIDES : FontBase.SIDE, dec1(g), WHITE, 2);
        if (g != null) {
            var a = g < 0 ? -g : g;
            var h = (a > 12 ? 12 : a) + 2;
            _dc.setColor(g < 0 ? BLUE : ORANGE, Graphics.COLOR_TRANSPARENT);
            if (g < 0) {
                _dc.fillPolygon([[198, 97 - h], [238, 97], [198, 97]]);
            } else {
                _dc.fillPolygon([[198, 97], [238, 97], [238, 97 - h]]);
            }
        }
    }

    function zoneColor(colors, z) {
        return z < 0 ? DIM : colors[z];
    }

    // ---- 3초 파워 / 케이던스 ----

    function drawPower() {
        // 세 자리 파워(가장 넓은 444)도 왼쪽이 잘리지 않는 위치
        var p = _m.power3;
        text(68, 154, p != null && p >= 1000 ? FontBase.SIDES : FontBase.BIG, num(p),
             zoneColor(_pwColors, _m.powerColor), 2);
        text(73, 136, FontBase.LABEL, "3초 파워", LABEL, 0);
        text(73, 154, FontBase.AVGS, "평균 " + num(_m.avgPower), WHITE, 0);

        text(183, 154, FontBase.BIG, num(_m.cadence), zoneColor(_cdColors, _m.cadColor), 2);
        text(192, 136, FontBase.LABEL, "케이던스", LABEL, 0);
        text(192, 154, FontBase.AVGS, "평균 " + num(_m.avgCadence), WHITE, 0);
    }

    // ---- 누적 막대 ----

    function drawBars() {
        bars(5, _m.powerMs, _pwColors, null, _m.powerColor);
        bars(132, _m.cadMs, _cdColors, _cdNames, _m.cadColor);
    }

    function bars(x0, ms, colors, names, current) {
        var max = 1;
        for (var i = 0; i < 7; i++) {
            if (ms[i] > max) { max = ms[i]; }
        }
        for (var i = 0; i < 7; i++) {
            var x = x0 + i * 16;
            var h = (ms[i] * 10.0 / max + 0.5).toNumber();
            if (h < 1) { h = 1; }
            _dc.setColor(colors[i], Graphics.COLOR_TRANSPARENT);
            _dc.fillRectangle(x, 187 - h, 14, h);
            text(x + 7, 185 - h, FontBase.TINY, (ms[i] / 60000).toString(), WHITE, 1);
            var name = names == null ? "Z" + (i + 1).toString() : names[i];
            text(x + 7, 198, FontBase.TINY, name, i == current ? WHITE : LABEL, 1);
        }
    }

    // ---- 하단 박스 ----

    function drawBoxes() {
        var slots = _m.courseMode ? _m.slotsCourse : _m.slotsFree;
        for (var i = 0; i < 12; i++) {
            var x = 5 + (i % 4) * 60;
            var y = 207 + (i / 4) * 38;
            _dc.setColor(BOX, Graphics.COLOR_TRANSPARENT);
            _dc.fillRoundedRectangle(x, y, 57, 35, 4);
            drawMetric(x, y, slots[i]);
        }
    }

    function cell(x, y, label, value) {
        cellColor(x, y, label, value, LABEL, WHITE);
    }

    function cellColor(x, y, label, value, lc, vc) {
        var lx = _dc.getTextWidthInPixels(label, _fonts[FontBase.TINY]) > 51 ? x + 1 : x + 5;
        text(lx, y + 11, FontBase.TINY, label, lc, 0);
        var f = FontBase.BOX;
        if (_dc.getTextWidthInPixels(value, _fonts[f]) > 51) { f = FontBase.BOXS; }
        text(x + 5, y + 31, f, value, vc, 0);
    }

    function km(v) {
        return v == null ? "--" : dec1(v / 1000.0);
    }

    function hms(ms) {
        var s = ms / 1000;
        var h = s / 3600;
        var m = s / 60 % 60;
        var r = s % 60;
        if (h == 0) { return m.format("%02d") + ":" + r.format("%02d"); }
        if (h >= 10) { return h.toString() + ":" + m.format("%02d"); }
        return h.toString() + ":" + m.format("%02d") + ":" + r.format("%02d");
    }

    function eta() {
        var s = _m.etaSeconds();
        if (s == null) { return "--"; }
        var c = System.getClockTime();
        var t = (c.hour * 60 + c.min + (s + 30) / 60) % 1440;
        return (t / 60).format("%02d") + ":" + (t % 60).format("%02d");
    }

    function drawMetric(x, y, id) {
        var c = _m.course;
        // 코스를 벗어나면 코스 값은 마지막 값을 흐리게 보여준다
        var vc = _m.offCourse ? DIM : WHITE;
        if (id == Metric.DIST_TOTAL) {
            cellColor(x, y, "전체 km", km(_m.totalDistance()), LABEL, vc);
        } else if (id == Metric.DIST) {
            cell(x, y, "주행 km", km(_m.distance));
        } else if (id == Metric.DIST_LEFT) {
            cellColor(x, y, "잔여 km", km(_m.left), LABEL, vc);
        } else if (id == Metric.ETA) {
            cellColor(x, y, "ETA", eta(), LABEL, vc);
        } else if (id == Metric.CLIMB) {
            if (c.data == null) {
                drawPointClimb(x, y, vc);
            } else {
                var named = c.climbName != null && c.climbName.length() > 0;
                cellColor(x, y, named ? c.climbName : "업힐",
                          c.climbNo.toString() + "/" + c.climbCount.toString(), named ? YELLOW : LABEL, vc);
            }
        } else if (id == Metric.CLIMB_NEXT) {
            var pt = c.data == null;
            cellColor(x, y, (pt ? _m.points.onClimb() : c.onClimb) ? "정상 km" : "다음 km",
                      km(pt ? _m.points.dist : c.climbDist), LABEL, vc);
        } else if (id == Metric.TOP_GAIN) {
            cellColor(x, y, "정상 m", num(c.data == null ? _m.points.gain : c.climbGain), LABEL, vc);
        } else if (id == Metric.ASCENT) {
            cell(x, y, _m.courseMode ? "누적 m" : "상승 m", num(_m.ascent));
        } else if (id == Metric.ASCENT_LEFT) {
            if (c.data == null && _m.points.onClimb()) {
                cellColor(x, y, "정상 m", num(_m.points.gain), LABEL, vc);
            } else {
                cellColor(x, y, "잔여 m", num(c.ascentLeft), LABEL, vc);
            }
        } else if (id == Metric.WIND) {
            drawWind(x, y);
        } else if (id == Metric.TURN) {
            // 호출이 깊어지면 스택이 넘치므로 여기서 바로 나눈다
            if (_m.offCourse) {
                cellColor(x, y, "코스 이탈", "--", RED, DIM);
            } else if (_m.courseMode && _m.turnDist != null && PointName.side(_m.turnName) != 0) {
                drawTurn(x, y);
            } else {
                drawPoint(x, y);
            }
        } else if (id == Metric.TIMER) {
            cell(x, y, "운동시간", hms(_m.timer));
        } else if (id == Metric.KJ) {
            cell(x, y, "소모 kJ", num(_m.joules / 1000.0));
        } else if (id == Metric.NP) {
            cell(x, y, "NP W", num(_m.np()));
        } else if (id == Metric.IF) {
            var i = _m.intensity();
            cell(x, y, "IF", i == null ? "--" : i.format("%.2f"));
        } else if (id == Metric.TSS) {
            cell(x, y, "TSS", num(_m.tss()));
        } else if (id == Metric.LAP_TIME) {
            cell(x, y, "랩 시간", hms(_m.lapTime()));
        } else if (id == Metric.LAP_DIST) {
            cell(x, y, "랩 km", km(_m.lapDist()));
        } else if (id == Metric.LAP_POWER) {
            cell(x, y, "랩 파워 W", num(_m.lapPower()));
        } else if (id == Metric.LAP_HR) {
            cell(x, y, "랩 심박", num(_m.lapHr()));
        } else if (id == Metric.WKG) {
            cell(x, y, "W/kg", dec1(_m.wkg()));
        } else if (id == Metric.VAM) {
            cell(x, y, "VAM m/h", num(_m.vam));
        } else if (id == Metric.POWER_5M) {
            cell(x, y, "5분 파워", num(_m.power5));
        } else if (id == Metric.BEST_20M) {
            cell(x, y, "20분 최고", num(_m.best20));
        } else if (id == Metric.ALTITUDE) {
            cell(x, y, "해발 m", num(_m.altitude));
        } else if (id == Metric.SUN) {
            var q = _m.sunSeconds;
            cell(x, y, _m.sunIsSet ? "일몰까지" : "일출까지",
                 q == null ? "--" : (q / 3600).toString() + ":" + (q / 60 % 60).format("%02d"));
        }
    }

    // 코스 기점에서 읽은 업힐: 이름과 평균 경사
    function drawPointClimb(x, y, vc) {
        var p = _m.points.shown();
        if (p == null) { cell(x, y, "업힐", "--"); return; }
        var lc = _m.points.onClimb() ? YELLOW : LABEL;
        cellColor(x, y, title(x, y, p[0], lc), p[5] == null ? "--" : p[5].toNumber().toString() + "%", lc, vc);
    }

    // 코스 파일에서 온 이름을 칸 제목에 맞게 줄인다.
    // 글꼴에 없는 글자가 있으면 540 기본 글꼴로 바로 그리고 빈 제목을 돌려준다
    function title(x, y, name, color) {
        if (known(name)) { return fit(name); }
        _dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        _dc.drawText(x + 1, y - 2, Graphics.FONT_XTINY, name.substring(0, 4), Graphics.TEXT_JUSTIFY_LEFT);
        return "";
    }

    function known(s) {
        var c = s.toCharArray();
        for (var i = 0; i < c.size(); i++) {
            if (c[i].toNumber() > 0x7F && FontBase.KO.find(c[i].toString()) == null) { return false; }
        }
        return true;
    }

    function fit(s) {
        while (s.length() > 1 && _dc.getTextWidthInPixels(s, _fonts[FontBase.TINY]) > 55) {
            s = s.substring(0, s.length() - 1);
        }
        return s;
    }

    // ---- 풍향: 위쪽이 진행 방향, 빨간 점이 북쪽, 화살표는 바람이 가는 쪽 ----

    function drawWind(x, y) {
        var from = _m.windFrom;
        var names = ["북풍", "북동풍", "동풍", "남동풍", "남풍", "남서풍", "서풍", "북서풍"];
        var label = "바람 m/s";
        if (from != null) {
            label = names[((from + 22.5) / 45.0).toNumber() % 8];
        }
        var v = _m.windSpeed;
        cell(x, y, label, v != null && v >= 9.95 ? num(v) : dec1(v));
        if (from == null || _m.heading == null) { return; }

        var cx = x + 45;
        var cy = y + 22;
        _dc.setColor(DIM, Graphics.COLOR_TRANSPARENT);
        _dc.drawCircle(cx, cy, 9);
        var n = Math.toRadians(-_m.heading);
        _dc.setColor(RED, Graphics.COLOR_TRANSPARENT);
        _dc.fillCircle(cx + 9.0 * Math.sin(n), cy - 9.0 * Math.cos(n), 2);

        var rel = from - _m.heading;
        while (rel > 180) { rel -= 360; }
        while (rel < -180) { rel += 360; }
        var a = rel < 0 ? -rel : rel;
        var color = LABEL;
        if (a < 60) { color = ORANGE; }
        if (a > 120) { color = GREEN; }
        _dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        _dc.fillPolygon(rotate([[0, 7], [-5, 0], [-2, 0], [-2, -6], [2, -6], [2, 0], [5, 0]], Math.toRadians(rel), cx, cy));
    }

    function rotate(pts, r, cx, cy) {
        var s = Math.sin(r);
        var c = Math.cos(r);
        var out = new [pts.size()];
        for (var i = 0; i < pts.size(); i++) {
            out[i] = [cx + pts[i][0] * c - pts[i][1] * s, cy + pts[i][0] * s + pts[i][1] * c];
        }
        return out;
    }

    // ---- 다음 기점 ----

    function drawTurn(x, y) {
        var d = _m.turnDist;
        var side = PointName.side(_m.turnName);
        var label = side < 0 ? "좌회전" : "우회전";
        if (d >= 1000) {
            cell(x, y, label + " km", dec1(d / 1000.0));
        } else {
            var r = d >= 100 ? (d / 10.0 + 0.5).toNumber() * 10 : d.toNumber();
            if (r >= 1000) { r = 990; }
            cell(x, y, label + " m", r.toString());
        }
        var cx = x + 47;
        _dc.setColor(GREEN, Graphics.COLOR_TRANSPARENT);
        _dc.setPenWidth(3);
        _dc.drawLine(cx - 4 * side, y + 31, cx - 4 * side, y + 22);
        _dc.drawLine(cx - 4 * side, y + 22, cx + 3 * side, y + 22);
        _dc.setPenWidth(1);
        _dc.fillPolygon([[cx + 2 * side, y + 17], [cx + 7 * side, y + 22], [cx + 2 * side, y + 27]]);
    }

    // 정상이 아닌 다음 기점의 이름과 남은 km
    function drawPoint(x, y) {
        var p = _m.nextPoint;
        var d = _m.courseMode ? p.dist : null;
        // 이름 없는 기점은 거리만 보여준다
        if (d == null && _m.courseMode && _m.turnName == null) { d = _m.turnDist; }
        if (d == null) { cell(x, y, "기점 km", "--"); return; }
        var v = km(d);
        var name = p.dist == null ? "기점" : title(x, y, p.label, LABEL);
        cellColor(x, y, name, "", LABEL, WHITE);
        // 두 자리 km 는 2px 왼쪽에서 시작해 단위까지 넣고, 100 km 이상은 단위를 뺀다
        var w = _dc.getTextWidthInPixels(v, _fonts[FontBase.BOX]);
        var all = w + 1 + _dc.getTextWidthInPixels("km", _fonts[FontBase.TINY]);
        var vx = all > 50 && all <= 53 ? x + 3 : x + 5;
        text(vx, y + 31, FontBase.BOX, v, WHITE, 0);
        if (all <= 53) { text(vx + w + 1, y + 31, FontBase.TINY, "km", LABEL, 0); }
    }
}
