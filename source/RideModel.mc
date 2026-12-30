import Toybox.Activity;
import Toybox.AntPlus;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.UserProfile;
import Toybox.Weather;

class RideModel {
    const GRADE_N = 40;
    const DEFAULT_FTP = 250;

    // 현재값
    var hr;
    var speed;
    var power3;
    var cadence;
    var grade;
    var avgHr;
    var avgSpeed;
    var avgPower;
    var avgCadence;

    // 존 색
    var hrColor;
    var powerColor;
    var cadColor;
    var hrZones;
    var ftp;
    var ftpFromGarmin;
    var weight;

    // 누적
    var powerMs;
    var cadMs;
    var timer;
    var distance;
    var ascent;
    var joules;
    var _p3;
    var _ring;
    var _ringN;
    var _ringSum;
    var _np4;
    var _npN;
    var power5;
    var best20;
    var _pb;
    var _bSum;
    var _bMs;

    // 랩
    var _lapTimer;
    var _lapDist;
    var _lapPSum;
    var _lapPN;
    var _lapHSum;
    var _lapHN;

    // 경사도
    var _gd;
    var _ga;
    var _gn;
    var _road;
    var _altF;
    var _lastTick;
    var _vamT;
    var _vamA;
    var vam;

    // 코스
    var course;
    var points;
    var nextPoint;
    var courseMode;
    var offCourse;
    var left;
    var turnName;
    var turnDist;
    var _nullSince;
    var _zeroSince;
    var _matchAt;

    // 날씨, 방향, 배터리
    var temperature;
    var altitude;
    var sunIsSet;
    var sunSeconds;
    var _sunAt;
    var _loc;
    var windFrom;
    var windSpeed;
    var heading;
    var radarBatt;
    var _weatherAt;
    var _radar;
    var _radarAt;

    var slotsCourse;
    var slotsFree;
    var light;
    var fieldBg;
    var _theme;
    var _themeAt;

    var _startTime;
    var _restored;

    function initialize() {
        hrColor = -1;
        powerColor = -1;
        cadColor = -1;
        course = new Course();
        points = new PointClimb();
        nextPoint = new PointNext();
        hr = null;
        speed = null;
        power3 = null;
        cadence = null;
        avgHr = null;
        avgSpeed = null;
        avgPower = null;
        avgCadence = null;
        temperature = null;
        altitude = null;
        sunIsSet = true;
        sunSeconds = null;
        _sunAt = null;
        _loc = null;
        windFrom = null;
        windSpeed = null;
        heading = null;
        radarBatt = null;
        _weatherAt = null;
        _radarAt = null;
        _radar = null;
        fieldBg = null;
        _startTime = null;
        _restored = false;
        grade = null;
        _gd = new [GRADE_N];
        _ga = new [GRADE_N];
        _gn = 0;
        _road = 0.0;
        _altF = null;
        _lastTick = null;
        vam = null;
        _vamT = null;
        _vamA = 0.0;
        courseMode = false;
        offCourse = false;
        left = null;
        turnName = null;
        turnDist = null;
        _nullSince = null;
        _zeroSince = null;
        _matchAt = null;
        resetTotals();
        loadSlots();
        loadProfile();
        openRadar();
    }

    function resetTotals() {
        powerMs = [0, 0, 0, 0, 0, 0, 0];
        cadMs = [0, 0, 0, 0, 0, 0, 0];
        timer = 0;
        distance = 0.0;
        ascent = 0.0;
        joules = 0.0d;
        _p3 = [];
        _ring = new [30];
        _ringN = 0;
        _ringSum = 0;
        _np4 = 0.0d;
        _npN = 0;
        power5 = null;
        best20 = null;
        _pb = [];
        _bSum = 0;
        _bMs = 0;
        _lapTimer = 0;
        _lapDist = 0.0;
        resetLapSums();
    }

    function resetLapSums() {
        _lapPSum = 0;
        _lapPN = 0;
        _lapHSum = 0;
        _lapHN = 0;
    }

    // ---- 설정과 프로필 ----

    function loadSlots() {
        slotsCourse = Settings.load(true);
        slotsFree = Settings.load(false);
        _theme = Settings.loadTheme();
        _themeAt = null;
        updateTheme(System.getTimer());
    }

    function loadProfile() {
        ftp = null;
        ftpFromGarmin = false;
        hrZones = null;
        weight = null;
        if (UserProfile has :getFunctionalThresholdPower) {
            ftp = UserProfile.getFunctionalThresholdPower(Activity.SPORT_CYCLING);
            ftpFromGarmin = ftp != null && ftp > 0;
        }
        if (!ftpFromGarmin) {
            // 프로필 FTP 를 읽을 수 없는 기종(530, 830)은 설정 메뉴에서 넣은 값을 쓴다
            ftp = Settings.needsFtp() ? Settings.loadFtp() : DEFAULT_FTP;
        }
        if (UserProfile has :getHeartRateZones2) {
            hrZones = UserProfile.getHeartRateZones2(Activity.SPORT_CYCLING);
        }
        if (hrZones == null) {
            hrZones = UserProfile.getHeartRateZones(UserProfile.HR_ZONE_SPORT_BIKING);
        }
        if (hrZones == null || hrZones.size() < 6) {
            hrZones = [93, 110, 129, 147, 166, 185];
        }
        var p = UserProfile.getProfile();
        if (p != null && p.weight != null && p.weight > 0) {
            weight = p.weight / 1000.0;
        }
    }

    // ---- 존 ----

    function hrZone(v) {
        if (v == null) { return -1; }
        for (var i = 1; i < 5; i++) {
            if (v <= hrZones[i]) { return i - 1; }
        }
        return 4;
    }

    function powerZone(w) {
        if (w == null) { return -1; }
        var r = w * 100.0 / ftp;
        var top = [55.5, 75.5, 90.5, 105.5, 120.5, 150.5];
        for (var i = 0; i < 6; i++) {
            if (r < top[i]) { return i; }
        }
        return 6;
    }

    // 0:~49  1:50대  2:60대  3:70대  4:80대  5:90대  6:100~   (0rpm 은 -1)
    function cadBin(c) {
        if (c == null || c <= 0) { return -1; }
        var b = c / 10 - 4;
        if (b < 0) { b = 0; }
        if (b > 6) { b = 6; }
        return b;
    }

    // ---- 매초 계산 ----

    function compute(info) {
        var now = System.getTimer();

        hr = info.currentHeartRate;
        cadence = info.currentCadence;
        speed = info.currentSpeed;
        avgHr = info.averageHeartRate;
        avgSpeed = info.averageSpeed;
        avgPower = info.averagePower;
        avgCadence = info.averageCadence;
        if (info.elapsedDistance != null) { distance = info.elapsedDistance; }
        if (info.totalAscent != null) { ascent = info.totalAscent; }
        altitude = info.altitude;
        if (info.currentLocation != null) { _loc = info.currentLocation; }

        if (!_restored) {
            restore(info);
        }

        var w = info.currentPower;
        if (w == null) {
            _p3 = [];
            power3 = null;
        } else {
            _p3.add(w);
            if (_p3.size() > 3) { _p3 = _p3.slice(1, null); }
            var s = 0;
            for (var i = 0; i < _p3.size(); i++) { s += _p3[i]; }
            power3 = Math.round(s / _p3.size().toFloat()).toNumber();
        }

        var t = info.timerTime == null ? 0 : info.timerTime;
        var dt = t - timer;
        timer = t;
        if (dt > 0 && dt <= 5000 && info.timerState == Activity.TIMER_STATE_ON) {
            accumulate(w, dt);
        }

        // 색은 화면에 보이는 숫자와 같은 값으로 바로 정한다 (지연 없음)
        hrColor = hrZone(hr);
        powerColor = powerZone(power3);
        cadColor = cadBin(cadence);

        updateGrade(info, now);
        updateHeading(info);
        updateCourse(info, now);
        updateWeather(now);
        updateSun(now);
        updateRadar(now);
        updateTheme(now);
    }

    // 0 자동: 540 의 낮/밤 색상을 따른다, 1 밝게, 2 어둡게
    function updateTheme(now) {
        if (_theme != 0) {
            light = _theme == 1;
            return;
        }
        if (_themeAt != null && now - _themeAt < 5000) { return; }
        _themeAt = now;
        var ds = System.getDeviceSettings();
        if (ds has :isNightModeEnabled) {
            light = !ds.isNightModeEnabled;
        } else {
            // 530, 830: 데이터필드 배경색으로 낮/밤을 안다. 아직 모르면 밝게
            light = fieldBg != Graphics.COLOR_BLACK;
        }
    }

    function accumulate(w, dt) {
        var b = cadBin(cadence);
        if (b >= 0) { cadMs[b] += dt; }
        if (hr != null) {
            _lapHSum += hr;
            _lapHN += 1;
        }
        if (w == null) { return; }
        powerMs[powerZone(power3)] += dt;
        joules += w * dt / 1000.0;
        _lapPSum += w;
        _lapPN += 1;

        addBucket(w, dt);

        // NP: 30초 이동평균의 4제곱 평균
        var k = _ringN % 30;
        if (_ringN >= 30) { _ringSum -= _ring[k]; }
        _ring[k] = w;
        _ringSum += w;
        _ringN += 1;
        if (_ringN >= 30) {
            var a = _ringSum / 30.0d;
            _np4 += a * a * a * a;
            _npN += 1;
        }
    }

    // 10초 평균을 최대 120칸(20분) 보관해 최근 5분 파워와 20분 최고 파워를 낸다
    function addBucket(w, dt) {
        _bSum += w * dt;
        _bMs += dt;
        if (_bMs < 10000) { return; }
        _pb.add(_bSum / _bMs.toFloat());
        _bSum = 0;
        _bMs = 0;
        if (_pb.size() > 120) { _pb = _pb.slice(1, null); }
        if (_pb.size() >= 30) { power5 = tailAverage(30); }
        if (_pb.size() >= 120) {
            var a = tailAverage(120);
            if (best20 == null || a > best20) { best20 = a; }
        }
    }

    function tailAverage(n) {
        var s = 0.0;
        var size = _pb.size();
        for (var i = size - n; i < size; i++) { s += _pb[i]; }
        return s / n;
    }

    function np() {
        if (_npN == 0) { return null; }
        return Math.pow(_np4 / _npN, 0.25).toFloat();
    }

    function intensity() {
        var n = np();
        return n == null ? null : n / ftp;
    }

    function tss() {
        var i = intensity();
        return i == null ? null : _npN / 3600.0 * i * i * 100.0;
    }

    function wkg() {
        return power3 == null || weight == null ? null : power3 / weight;
    }

    // ---- 랩 ----

    function lap() {
        _lapTimer = timer;
        _lapDist = distance;
        resetLapSums();
    }

    function lapTime() { return timer - _lapTimer; }
    function lapDist() { return distance - _lapDist; }
    function lapPower() { return _lapPN == 0 ? null : _lapPSum / _lapPN; }
    function lapHr() { return _lapHN == 0 ? null : _lapHSum / _lapHN; }

    // ---- 경사도: 최근 약 40m 구간의 고도 기울기 ----

    function updateGrade(info, now) {
        var alt = info.altitude;
        var dt = _lastTick == null ? 0 : now - _lastTick;
        _lastTick = now;
        if (alt == null || speed == null || dt <= 0 || dt > 5000) { return; }
        _altF = _altF == null ? alt : _altF + (alt - _altF) * 0.5;

        if (_vamT == null) {
            _vamT = now;
            _vamA = _altF;
        } else if (now - _vamT >= 30000) {
            vam = (_altF - _vamA) * 3600000.0 / (now - _vamT);
            if (vam < 0) { vam = 0.0; }
            _vamT = now;
            _vamA = _altF;
        }

        if (speed < 1.0) { return; }
        _road += speed * dt / 1000.0;
        if (_gn == GRADE_N) {
            for (var i = 1; i < GRADE_N; i++) {
                _gd[i - 1] = _gd[i];
                _ga[i - 1] = _ga[i];
            }
            _gn -= 1;
        }
        _gd[_gn] = _road;
        _ga[_gn] = _altF;
        _gn += 1;

        // 최소 5개, 40m 까지 거슬러 올라가 직선 맞춤
        var first = _gn - 1;
        while (first > 0 && (_gn - first < 5 || _road - _gd[first] < 40.0)) { first -= 1; }
        var n = _gn - first;
        if (n < 4 || _road - _gd[first] < 10.0) { return; }
        var mx = 0.0;
        var my = 0.0;
        for (var i = first; i < _gn; i++) {
            mx += _gd[i];
            my += _ga[i];
        }
        mx /= n;
        my /= n;
        var sxy = 0.0;
        var sxx = 0.0;
        for (var i = first; i < _gn; i++) {
            var dx = _gd[i] - mx;
            sxy += dx * (_ga[i] - my);
            sxx += dx * dx;
        }
        if (sxx <= 0) { return; }
        var g = sxy / sxx * 100.0;
        if (g > 40) { g = 40.0; }
        if (g < -40) { g = -40.0; }
        grade = grade == null ? g : grade + (g - grade) * 0.5;
    }

    // ---- 진행 방향: 느릴 때는 마지막 값을 유지 ----

    function updateHeading(info) {
        if (speed != null && speed > 1.5) {
            var h = info.track;
            if (h == null) { h = info.currentHeading; }
            if (h != null) { heading = Math.toDegrees(h); }
        }
    }

    // ---- 코스 ----
    // 남은 거리: 코스 없음 = null, 코스 위 = 남은 m, 이탈 = 0 (또는 null)

    function updateCourse(info, now) {
        var d = info.distanceToDestination;
        turnDist = info.distanceToNextPoint;
        turnName = info.nameOfNextPoint;

        if (d != null && d > 0) {
            left = d;
            courseMode = true;
            offCourse = false;
            _nullSince = null;
            _zeroSince = null;
            nextPoint.update(d, turnName, turnDist);
            // "3보급소 유명산 정상" 같은 보급소 이름을 업힐로 읽지 않게 한다
            var cn = turnName == null ? null : PointName.base(turnName);
            if (cn != null && !PointName.isStart(cn) && PointName.service(cn) != null) { cn = null; }
            points.update(d, cn, turnDist, info.elevationAtNextPoint, info.altitude);
            if (course.data != null) {
                course.update(d);
            } else if (info.currentLocation != null && (_matchAt == null || now - _matchAt >= 15000)) {
                _matchAt = now;
                var ll = info.currentLocation.toDegrees();
                course.match(d, ll[0], ll[1]);
            }
            return;
        }
        if (!courseMode) { return; }

        if (d == null) {
            if (_nullSince == null) { _nullSince = now; }
            if (now - _nullSince >= 10000) {
                leaveCourse();
                return;
            }
        } else {
            _nullSince = null;
        }
        if (_zeroSince == null) { _zeroSince = now; }
        if (now - _zeroSince >= 3000) {
            if (left != null && left < 200) {
                if (now - _zeroSince >= 10000) { leaveCourse(); }
            } else {
                offCourse = true;
            }
        }
    }

    function leaveCourse() {
        courseMode = false;
        offCourse = false;
        left = null;
        _nullSince = null;
        _zeroSince = null;
        _matchAt = null;
        course.clear();
        points.drop();
        nextPoint.drop();
    }

    function totalDistance() {
        if (left == null) { return null; }
        return course.data != null ? course.length : distance + left;
    }

    // 도착 예정까지 남은 초
    function etaSeconds() {
        if (left == null || avgSpeed == null || avgSpeed < 1.0) { return null; }
        return (left / avgSpeed).toNumber();
    }

    // ---- 날씨 ----

    function updateWeather(now) {
        if (_weatherAt != null && now - _weatherAt < 60000) { return; }
        _weatherAt = now;
        if (!(Toybox has :Weather)) { return; }
        var c = Weather.getCurrentConditions();
        if (c == null) { return; }
        temperature = c.temperature;
        windFrom = c.windBearing;
        windSpeed = c.windSpeed;
        if (_loc == null && c.observationLocationPosition != null) { _loc = c.observationLocationPosition; }
    }

    // ---- 일몰/일출: 지금 이후 가장 가까운 쪽까지 남은 시간 ----

    function updateSun(now) {
        if (_loc == null || (_sunAt != null && now - _sunAt < 30000)) { return; }
        _sunAt = now;
        if (!(Toybox has :Weather) || !(Weather has :getSunset)) { return; }
        var cur = Time.now();
        var best = null;
        // 날짜 경계의 시간대 차이를 피하려고 어제, 오늘, 내일을 모두 본다
        for (var d = -1; d <= 1; d++) {
            var day = new Time.Moment(cur.value() + d * 86400);
            var ev = [Weather.getSunset(_loc, day), Weather.getSunrise(_loc, day)];
            for (var k = 0; k < 2; k++) {
                if (ev[k] != null) {
                    var left0 = ev[k].value() - cur.value();
                    if (left0 > 0 && (best == null || left0 < best)) {
                        best = left0;
                        sunIsSet = k == 0;
                    }
                }
            }
        }
        sunSeconds = best;
    }

    // ---- 바리아 ----

    function openRadar() {
        if (!(Toybox has :AntPlus) || !(AntPlus has :BikeRadar)) { return; }
        try {
            _radar = new AntPlus.BikeRadar(null);
        } catch (e) {
            _radar = null;
        }
    }

    function updateRadar(now) {
        if (_radar == null || (_radarAt != null && now - _radarAt < 10000)) { return; }
        _radarAt = now;
        try {
            var st = _radar.getDeviceState();
            if (st == null || st.state != AntPlus.DEVICE_STATE_TRACKING) {
                radarBatt = null;
                return;
            }
            var b = _radar.getBatteryStatus(null);
            var pct = radarPercent(b);
            if (pct != null) { radarBatt = pct; }
        } catch (e) {
            radarBatt = null;
        }
    }

    // 바리아는 퍼센트를 주지 않는다. 전압이 있으면 리튬 전지 곡선으로, 없으면 등급으로 추정 (5% 단위).
    function radarPercent(b) {
        if (b == null) { return null; }
        var v = b.batteryVoltage;
        if (v != null && v >= 3.0 && v <= 4.4) {
            var volts = [3.30, 3.60, 3.70, 3.75, 3.80, 3.90, 4.00, 4.15];
            var pcts = [0, 10, 25, 40, 55, 72, 86, 100];
            var p = 100.0;
            if (v <= volts[0]) {
                p = 0.0;
            } else {
                for (var i = 1; i < 8; i++) {
                    if (v < volts[i]) {
                        p = pcts[i - 1] + (pcts[i] - pcts[i - 1]) * (v - volts[i - 1]) / (volts[i] - volts[i - 1]);
                        break;
                    }
                }
            }
            return (p / 5.0 + 0.5).toNumber() * 5;
        }
        var st = b.batteryStatus;
        if (st == null || st < 1 || st > 5) { return null; }
        return [100, 80, 50, 20, 5][st - 1];
    }

    // ---- 라이딩 중 재시작 대비 저장/복원 ----

    function save() {
        if (_startTime == null || timer <= 0) { return; }
        Application.Storage.setValue("ride", [
            _startTime, timer, powerMs, cadMs, joules, _np4, _npN,
            _lapTimer, _lapDist, _lapPSum, _lapPN, _lapHSum, _lapHN,
            _pb, best20]);
    }

    function restore(info) {
        if (info.startTime == null) { return; }
        _restored = true;
        _startTime = info.startTime.value();
        var s = Application.Storage.getValue("ride");
        var t = info.timerTime == null ? 0 : info.timerTime;
        if (s == null || s.size() != 15 || s[0] != _startTime || s[1] > t) {
            timer = t;
            return;
        }
        timer = t;
        powerMs = s[2];
        cadMs = s[3];
        joules = s[4];
        _np4 = s[5];
        _npN = s[6];
        _lapTimer = s[7];
        _lapDist = s[8];
        _lapPSum = s[9];
        _lapPN = s[10];
        _lapHSum = s[11];
        _lapHN = s[12];
        _pb = s[13];
        best20 = s[14];
        if (_pb.size() >= 30) { power5 = tailAverage(30); }
    }

    function reset() {
        resetTotals();
        _startTime = null;
        _restored = false;
        vam = null;
        Application.Storage.deleteValue("ride");
        points.drop();
        nextPoint.drop();
    }
}
