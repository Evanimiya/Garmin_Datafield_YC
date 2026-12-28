import Toybox.Lang;

// 존이 바뀌어도 일정 시간 머물러야 색을 바꾼다 (경계에서 깜빡임 방지).
class ZoneLatch {
    var zone;
    var _next;
    var _since;
    var _hold;

    function initialize(holdMs) {
        zone = -1;
        _next = -1;
        _since = 0;
        _hold = holdMs;
    }

    function update(z, now) {
        if (z == zone) {
            _next = z;
            return zone;
        }
        if (zone < 0 || z < 0) {
            zone = z;
            _next = z;
            return zone;
        }
        if (z != _next) {
            _next = z;
            _since = now;
        } else if (now - _since >= _hold) {
            zone = z;
        }
        return zone;
    }
}
