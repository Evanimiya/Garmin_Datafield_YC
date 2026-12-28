import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

// tools/course_tool.py 가 GPX 에서 만든 코스 데이터.
// {"n":이름, "len":m, "step":m, "pos":[위도*1e5,경도*1e5,...], "asc":[누적상승m,...], "climbs":[[시작m,끝m,상승m,이름],...]}
class Course {
    var data;
    var length;
    var progress;

    var climbCount;
    var climbNo;
    var climbName;
    var onClimb;
    var climbDist;
    var climbGain;
    var ascentLeft;

    function initialize() {
        clear();
    }

    function clear() {
        data = null;
        length = 0;
        progress = 0.0;
        climbCount = 0;
        climbNo = 0;
        climbName = null;
        onClimb = false;
        climbDist = null;
        climbGain = null;
        ascentLeft = null;
    }

    // 남은 거리와 현재 위치가 맞는 코스를 고른다.
    function match(left, lat, lon) {
        clear();
        var ids = CourseIndex.ids();
        var best = 1500.0;
        for (var i = 0; i < ids.size(); i++) {
            var d = WatchUi.loadResource(ids[i]);
            var p = d["len"] - left;
            if (p > -1000 && p <= d["len"]) {
                var gap = distanceAt(d, p, lat, lon);
                if (gap < best) {
                    best = gap;
                    data = d;
                }
            }
            d = null;
        }
        if (data != null) {
            length = data["len"];
            update(left);
            return true;
        }
        return false;
    }

    function distanceAt(d, p, lat, lon) {
        var pos = d["pos"];
        var last = pos.size() / 2 - 1;
        var f = p.toFloat() / d["step"];
        if (f < 0) { f = 0.0; }
        if (f > last) { f = last.toFloat(); }
        var i = f.toNumber();
        var j = i < last ? i + 1 : i;
        var t = f - i;
        var la = (pos[i * 2] + (pos[j * 2] - pos[i * 2]) * t) / 100000.0;
        var lo = (pos[i * 2 + 1] + (pos[j * 2 + 1] - pos[i * 2 + 1]) * t) / 100000.0;
        var dy = (lat - la) * 111195.0;
        var dx = (lon - lo) * 111195.0 * Math.cos(la * Math.PI / 180.0);
        return Math.sqrt(dx * dx + dy * dy);
    }

    function ascentAt(m) {
        var asc = data["asc"];
        var last = asc.size() - 1;
        var f = m.toFloat() / data["step"];
        if (f <= 0) { return asc[0].toFloat(); }
        if (f >= last) { return asc[last].toFloat(); }
        var i = f.toNumber();
        return asc[i] + (asc[i + 1] - asc[i]) * (f - i);
    }

    function update(left) {
        if (data == null) { return; }
        progress = length - left.toFloat();
        if (progress < 0) { progress = 0.0; }

        var asc = data["asc"];
        ascentLeft = asc[asc.size() - 1] - ascentAt(progress);

        var cl = data["climbs"];
        climbCount = cl.size();
        climbName = null;
        onClimb = false;
        climbDist = null;
        climbGain = null;
        climbNo = climbCount;
        for (var i = 0; i < climbCount; i++) {
            var c = cl[i];
            if (progress < c[1]) {
                climbNo = i + 1;
                climbName = c[3];
                onClimb = progress >= c[0];
                climbDist = onClimb ? c[1] - progress : c[0] - progress;
                climbGain = c[2].toFloat();
                if (onClimb) {
                    var g = ascentAt(c[1]) - ascentAt(progress);
                    climbGain = g < climbGain ? g : climbGain;
                }
                break;
            }
        }
    }
}
