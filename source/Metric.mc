import Toybox.Lang;

// 하단 박스에 넣을 수 있는 항목 번호. 저장된 설정이 이 번호를 쓰므로 바꾸지 말 것.
module Metric {
    const NONE = 0;
    const DIST_TOTAL = 1;
    const DIST = 2;
    const DIST_LEFT = 3;
    const ETA = 4;
    const CLIMB = 5;
    const CLIMB_NEXT = 6;
    const ASCENT = 7;
    const ASCENT_LEFT = 8;
    const WIND = 9;
    const TURN = 10;
    const TIMER = 11;
    const KJ = 12;
    const NP = 13;
    const IF = 14;
    const TSS = 15;
    const LAP_TIME = 16;
    const LAP_DIST = 17;
    const LAP_POWER = 18;
    const LAP_HR = 19;
    const WKG = 20;
    const VAM = 21;
    const TOP_GAIN = 22;
    const POWER_5M = 23;
    const BEST_20M = 24;
    const ALTITUDE = 25;
    const SUN = 26;
    const COUNT = 27;

    function defaultCourse() {
        return [DIST_TOTAL, DIST, DIST_LEFT, ETA,
                CLIMB, CLIMB_NEXT, ASCENT, ASCENT_LEFT,
                WIND, TURN, TIMER, KJ];
    }

    function defaultFree() {
        return [DIST, TIMER, ASCENT, WIND,
                NP, IF, TSS, KJ,
                POWER_5M, BEST_20M, ALTITUDE, SUN];
    }
}
