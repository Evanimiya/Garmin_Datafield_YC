import Toybox.Application;
import Toybox.Lang;

// 정상과 업힐 시작점을 건너뛴 다음 기점(보급소, CP, 컷오프 등)의 짧은 이름과 남은 거리.
// 가민은 바로 다음 기점 하나만 알려 준다. 그래서 한 번 본 기점은 '목적지까지 남은 거리'로 기억하고,
// 업힐 지점에 가려진 기점은 업힐 네이머가 이름 끝에 적은 값을 읽는다.
//   "역구룡령 13.0k 6% 725m @3보급소 20.4k"  = 이 지점에서 3보급소까지 20.4 km
//   "역구룡령 정상 >역살둔재 22.8k@F5 0.4k"  = 이름이 길 때의 짧은 표기, F5 는 5보급소
class PointNext {
    var label;
    var dist;
    var _at;      // 그 기점의 목적지까지 남은 m
    var _raw;
    var _skip;
    var _short;
    var _ahead;   // 이름 끝에서 읽은 [짧은 이름, 거리 m]
    var _first;

    function initialize() {
        clear();
        var s = Application.Storage.getValue("point");
        if (s instanceof Array && s.size() == 3) {
            label = s[0];
            _at = s[1];
            _first = s[2];
        }
    }

    function clear() {
        label = null; dist = null; _at = null;
        _raw = null; _skip = false; _short = null; _ahead = null; _first = null;
    }

    function drop() {
        clear();
        Application.Storage.deleteValue("point");
    }

    function update(left, name, toPoint) {
        // 저장한 때보다 뒤쪽에 있으면 다른 주행의 값이다
        if (_first != null && left > _first + 300) { forget(); }
        _first = null;

        if (name != null && (_raw == null || !_raw.equals(name))) {
            _raw = name;
            _ahead = PointName.ahead(name);
            _short = PointName.brief(PointName.base(name));
            _skip = _short == null;
        }
        if (name != null && toPoint != null && PointName.side(name) == 0) {
            if (!_skip) {
                keep(_short, left - toPoint, left);
            } else if (_ahead != null) {
                keep(_ahead[0], left - toPoint - _ahead[1], left);
            }
        }
        if (_at != null && left <= _at) { forget(); }
        dist = _at == null ? null : left - _at;
    }

    function keep(s, at, left) {
        var moved = _at == null || at - _at > 200 || _at - at > 200 || !s.equals(label);
        label = s;
        _at = at;
        if (moved) { Application.Storage.setValue("point", [s, at, left]); }
    }

    function forget() {
        if (_at != null) { Application.Storage.deleteValue("point"); }
        label = null;
        _at = null;
    }
}

// 기점 이름 읽기
module PointName {
    // 끝에 붙은 " @3보급소 20.4k" 를 뺀 이름
    function base(s) {
        var i = s.find("@");
        return i == null || i == 0 ? s : trim(s.substring(0, i));
    }

    function ahead(s) {
        var i = s.find("@");
        if (i == null) { return null; }
        var t = s.substring(i + 1, s.length());
        var j = t.find(" ");
        var n = t.length();
        // 이름이 길어 잘린 경우에는 끝의 k 가 없으므로 쓰지 않는다
        if (j == null || j == 0 || n - j < 3 || !t.substring(n - 1, n).equals("k")) { return null; }
        var v = t.substring(j + 1, n - 1).toFloat();
        if (v == null) { return null; }
        var p = t.substring(0, j);
        if (p.substring(0, 1).equals("F") && (j == 1 || p.substring(1, j).toNumber() != null)) {
            p = p.substring(1, j) + "보급소";
        }
        return [p, v * 1000];
    }

    // -1 좌회전, 1 우회전, 0 회전 아님
    function side(n) {
        if (n == null) { return 0; }
        var s = n.toLower();
        if (s.find("좌회전") != null || s.find("왼쪽") != null || s.find("left") != null) { return -1; }
        if (s.find("우회전") != null || s.find("오른쪽") != null || s.find("right") != null) { return 1; }
        return 0;
    }

    // 화면에 쓸 짧은 이름. 업힐 시작점과 정상이면 null
    function brief(n) {
        if (isStart(n)) { return null; }
        var r = service(n);
        if (r != null) { return r; }
        if (isTop(n)) { return null; }
        r = other(n.toLower());
        return r != null ? r : plain(n);
    }

    // 업힐 시작점: "역구룡령 13.0k 6% 725m", "벗고개S"
    function isStart(n) {
        var c = n.toCharArray();
        var len = c.size();
        if (len < 2) { return false; }
        if (c[len - 1] == 'S' && c[len - 2].toNumber() > 0x7F) { return true; }
        var i = n.find("% ");
        if (i == null && c[len - 1] == '%') { i = len - 1; }
        if (i == null) { return false; }
        // % 앞의 숫자, 그 앞의 "k " 를 본다
        var k = i - 1;
        while (k >= 0 && (digit(c[k]) || c[k] == '.' || c[k] == '-')) { k -= 1; }
        return k >= 2 && k < i - 1 && c[k] == ' ' && c[k - 1] == 'k' && digit(c[k - 2]);
    }

    // 정상: "역구룡령 정상", "역구룡령 정상 >구룡령 9.0k", "버리미기재정상", "벗고개F"
    function isTop(n) {
        var i = n.find(" >");
        var s = trim(i == null ? n : n.substring(0, i));
        var len = s.length();
        if (len < 2) { return false; }
        if (s.substring(len - 2, len).equals("정상") || s.toLower().find("summit") != null) { return true; }
        var c = s.toCharArray();
        return c[len - 1] == 'F' && c[len - 2].toNumber() > 0x7F;
    }

    // 보급소, CP, 컷오프. 이름에 "정상"이 있어도 이쪽이 먼저다. 아니면 null
    function service(n) {
        var s = n.toLower();
        var c = s.toCharArray();
        var r = numbered(s, c, ["보급", "feed", "food"], false);
        if (r == null) { r = numbered(s, c, ["aid"], true); }
        if (r != null) { return r + "보급소"; }
        r = numbered(s, c, ["cp", "checkpoint", "check point", "체크포인트"], true);
        if (r != null) { return "CP" + r; }
        r = numbered(s, c, ["컷오프", "컷", "cutoff", "cut"], false);
        return r != null ? "컷오프" + r : null;
    }

    function other(s) {
        if (s.find("식수") != null || s.find("급수") != null || s.find("water") != null) { return "식수"; }
        if (s.find("합류") != null) { return "합류점"; }
        if (s.find("kom") != null) {
            if (s.find("시작") != null || s.find("start") != null) { return "KOM시작"; }
            if (s.find("종료") != null || s.find("finish") != null) { return "KOM종료"; }
            return "KOM";
        }
        if (s.find("finish") != null || s.find("도착") != null) { return "도착"; }
        if (s.find("start") != null || s.find("출발") != null) { return "출발"; }
        return null;
    }

    // 낱말이 있으면 앞이나 뒤에 붙은 번호("" 가능), 없으면 null
    function numbered(s, c, keys, whole) {
        for (var i = 0; i < keys.size(); i++) {
            var a = s.find(keys[i]);
            if (a == null) { continue; }
            var b = a + keys[i].length();
            if (whole && ((a > 0 && letter(c[a - 1])) || (b < c.size() && letter(c[b])))) { continue; }
            var v = after(c, b);
            return v != null ? v : before(c, a);
        }
        return null;
    }

    function after(c, i) {
        var n = c.size();
        // "보급소 2", "CP-3", "feedzone 2" 의 사이 글자를 건너뛴다
        while (i < n && (letter(c[i]) || c[i] == '소' || c[i] == '존' || c[i] == ' ' || c[i] == '-' || c[i] == '#')) { i += 1; }
        var e = i;
        while (e < n && digit(c[e])) { e += 1; }
        // 거리(14.8km)나 시각(12:30)은 번호가 아니다
        if (e < n && (c[e] == '.' || c[e] == ':' || c[e] == 'k' || c[e] == '시')) { return null; }
        return number(c, i, e);
    }

    function before(c, i) {
        var e = i;
        while (e > 0 && c[e - 1] == ' ') { e -= 1; }
        // "1st(33km) feedzone" 의 괄호를 건너뛴다
        if (e > 0 && c[e - 1] == ')') {
            while (e > 0 && c[e - 1] != '(') { e -= 1; }
            e = e > 0 ? e - 1 : 0;
        }
        while (e > 0 && (c[e - 1] == ' ' || c[e - 1] == '차' || c[e - 1] == '-')) { e -= 1; }
        if (e > 2 && letter(c[e - 1]) && letter(c[e - 2]) && digit(c[e - 3])) {
            var o = c[e - 2].toString() + c[e - 1].toString();
            if (o.equals("st") || o.equals("nd") || o.equals("rd") || o.equals("th")) { e -= 2; }
        }
        var b = e;
        while (b > 0 && digit(c[b - 1])) { b -= 1; }
        if (b > 0 && (c[b - 1] == '.' || c[b - 1] == ':')) { return ""; }
        var v = number(c, b, e);
        return v == null ? "" : v;
    }

    function number(c, b, e) {
        if (e <= b || e - b > 2) { return null; }
        var v = 0;
        for (var i = b; i < e; i++) { v = v * 10 + c[i].toNumber() - 48; }
        return v < 1 || v > 20 ? null : v.toString();
    }

    // 종류를 모르는 기점은 괄호 앞까지의 이름을 그대로 쓴다
    function plain(n) {
        var i = n.find("(");
        var s = trim(i == null || i == 0 ? n : n.substring(0, i));
        return s.length() == 0 ? "기점" : s;
    }

    function trim(s) {
        while (s.length() > 0 && s.substring(0, 1).equals(" ")) { s = s.substring(1, s.length()); }
        while (s.length() > 0 && s.substring(s.length() - 1, s.length()).equals(" ")) { s = s.substring(0, s.length() - 1); }
        return s;
    }

    function digit(ch) { var v = ch.toNumber(); return v >= 48 && v <= 57; }
    function letter(ch) { var v = ch.toNumber(); return v >= 97 && v <= 122; }
}
