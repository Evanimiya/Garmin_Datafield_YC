import Toybox.Application;
import Toybox.Lang;

// 업힐 네이머가 코스에 넣은 기점 이름에서 업힐을 읽는다.
//   시작점 "역구룡령 13.0k 6% 725m"  = 이름, 길이, 평균 경사, 상승
//   정상   "역구룡령 정상"
//          "살둔재 정상 >큰깊은고개 14.8k"  = 사이에 보급소가 있을 때만, 다음 업힐과 시작점까지 거리
// 정상 위치를 '목적지까지 남은 거리'로 바꿔 기억한다. 그래서 오르는 중에
// 보급소나 회전 기점이 다음 기점으로 끼어들어도 정상까지 거리는 이어진다.
class PointClimb {
    // [이름, 시작 left, 정상 left, 시작 해발, 상승, 경사]  (left = 목적지까지 남은 m)
    // 정상 이름에서 미리 읽은 다음 업힐은 시작 left 까지만 있고 나머지는 null
    var cur;
    var next;
    var dist;
    var gain;
    var _name;
    var _off;

    function initialize() {
        clear();
        var s = Application.Storage.getValue("climb");
        if (s instanceof Array && s.size() == 2) { cur = s[0]; next = s[1]; }
    }

    function clear() {
        cur = null; next = null; dist = null; gain = null; _name = null; _off = null;
    }

    function drop() {
        clear();
        Application.Storage.deleteValue("climb");
    }

    function save() {
        if (cur == null && next == null) {
            Application.Storage.deleteValue("climb");
        } else {
            Application.Storage.setValue("climb", [cur, next]);
        }
    }

    function onClimb() { return cur != null; }
    function shown() { return cur != null ? cur : next; }

    function update(left, name, toPoint, elev, alt) {
        // 저장해 둔 업힐이 지금 위치와 맞지 않으면 버린다
        if (cur != null && (left > cur[1] + 300 || left <= cur[2])) { finish(); }

        // 이름을 읽기 전에 시작점부터 처리한다. 정상 이름에 적힌 다음 업힐이 지금 업힐을 덮지 않게
        start(left);
        if (name != null && toPoint != null && (_name == null || !_name.equals(name))) {
            _name = name;
            read(name, left - toPoint, elev);
        }
        start(left);

        var c = shown();
        if (c == null) { dist = null; gain = null; return; }
        dist = cur != null ? left - cur[2] : left - next[1];
        gain = c[4];
        if (cur != null && gain != null && cur[3] != null && alt != null) {
            // 기압 고도의 오차는 시작점의 코스 고도에 맞춰 없앤다
            if (_off == null) { _off = cur[1] - left < 100 ? alt - cur[3] : 0; }
            var g = cur[3] + cur[4] - (alt - _off);
            gain = g < 0 ? 0 : (g > cur[4] ? cur[4] : g);
        }
    }

    // 다음 업힐의 시작점을 지났으면 오르는 중으로 바꾼다
    function start(left) {
        if (next == null || left > next[1]) { return; }
        if (next[2] != null) {
            cur = next;
            _off = null;
        }
        next = null;
        save();
    }

    function finish() {
        cur = null;
        _off = null;
        save();
    }

    function read(name, at, elev) {
        var top = name.find(" 정상");
        if (top != null && (top + 3 == name.length() || name.substring(top + 3, top + 4).equals(" "))) {
            var n = name.substring(0, top);
            // 기기가 시작점을 조금 일찍 지난 것으로 본 경우
            if (cur == null && next != null && next[2] != null && next[0].equals(n)) { start(next[1]); }
            if (cur != null && cur[0].equals(n)) {
                cur[2] = at;                       // 정상이 다음 기점이면 정확한 값으로 맞춘다
                if (cur[3] != null && elev != null) { cur[4] = elev - cur[3]; }
            } else if (cur == null && (next == null || next[2] == null)) {
                cur = [n, at + 100000, at, null, null, null]; // 업힐 중간에서 출발
            }
            ahead(name.substring(top + 3, name.length()), at);
            save();
            return;
        }
        var w = words(name);
        var k = -1;
        for (var i = 1; i < w.size(); i++) {
            if (value(w[i], "k") != null) { k = i; }
        }
        // 이름 없는 기점, 보급소, 회전은 업힐이 아니므로 무시한다
        if (k < 0 || k + 1 >= w.size()) { return; }
        var m = value(w[k], "k") * 1000;
        var p = value(w[k + 1], "%");
        if (p == null || m <= 0) { return; }
        var g = k + 2 < w.size() ? value(w[k + 2], "m") : null;
        if (g == null) { g = m * p / 100.0; }
        var label = w[0];
        for (var i = 1; i < k; i++) { label += " " + w[i]; }
        next = [label, at, at - m, elev, g, p];
        save();
    }

    // 정상 이름 뒤의 " >큰깊은고개 14.8k" 에서 다음 업힐을 미리 읽는다
    function ahead(s, at) {
        if (s.find(" >") != 0) { return; }
        var w = words(s.substring(2, s.length()));
        var n = w.size() - 1;
        if (n < 1) { return; }
        var m = value(w[n], "k");
        if (m == null) { return; }
        var label = w[0];
        for (var i = 1; i < n; i++) { label += " " + w[i]; }
        next = [label, at - m * 1000, null, null, null, null];
    }

    // "13.0k" 처럼 단위가 붙은 숫자를 읽는다. 형식이 다르면 null
    function value(s, unit) {
        var n = s.length();
        if (n < 2 || !s.substring(n - 1, n).equals(unit)) { return null; }
        return s.substring(0, n - 1).toFloat();
    }

    function words(s) {
        var out = [];
        var rest = s;
        var i = rest.find(" ");
        while (i != null) {
            if (i > 0) { out.add(rest.substring(0, i)); }
            rest = rest.substring(i + 1, rest.length());
            i = rest.find(" ");
        }
        if (rest.length() > 0) { out.add(rest); }
        return out;
    }
}
