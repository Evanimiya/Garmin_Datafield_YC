import Toybox.Application;
import Toybox.Lang;
import Toybox.UserProfile;
import Toybox.WatchUi;

module Settings {
    function key(course) {
        return course ? "slotsCourse" : "slotsFree";
    }

    function load(course) {
        var v = Application.Storage.getValue(key(course));
        if (v == null || v.size() != 12) {
            v = course ? Metric.defaultCourse() : Metric.defaultFree();
        }
        return v;
    }

    function store(course, slots) {
        Application.Storage.setValue(key(course), slots);
        Application.getApp().slotsChanged();
    }

    function loadTheme() {
        var v = Application.Storage.getValue("theme");
        return v == null ? 0 : v;
    }

    function themeText() {
        return text([Rez.Strings.themeAuto, Rez.Strings.themeLight, Rez.Strings.themeDark][loadTheme()]);
    }

    function nextTheme() {
        Application.Storage.setValue("theme", (loadTheme() + 1) % 3);
        Application.getApp().slotsChanged();
    }

    // ---- FTP: 프로필 FTP 를 읽을 수 없는 기종에서만 메뉴에 나온다 ----

    function needsFtp() {
        return !(UserProfile has :getFunctionalThresholdPower);
    }

    function loadFtp() {
        var v = Application.Storage.getValue("ftp");
        return v == null ? 250 : v;
    }

    function addFtp(d) {
        var v = loadFtp() + d;
        if (v < 50) { v = 50; }
        if (v > 600) { v = 600; }
        Application.Storage.setValue("ftp", v);
        Application.getApp().ftpChanged();
    }

    function ftpText() {
        return loadFtp().toString() + " W";
    }

    function buildFtp() {
        var menu = new WatchUi.Menu2({:title => "FTP " + ftpText()});
        var steps = [10, 1, -1, -10];
        for (var i = 0; i < 4; i++) {
            var d = steps[i];
            menu.addItem(new WatchUi.MenuItem((d > 0 ? "+" : "") + d.toString() + " W", null, d, {}));
        }
        return menu;
    }

    function text(id) {
        return WatchUi.loadResource(id);
    }

    function metricNames() {
        return [Rez.Strings.m0, Rez.Strings.m1, Rez.Strings.m2, Rez.Strings.m3, Rez.Strings.m4,
                Rez.Strings.m5, Rez.Strings.m6, Rez.Strings.m7, Rez.Strings.m8, Rez.Strings.m9,
                Rez.Strings.m10, Rez.Strings.m11, Rez.Strings.m12, Rez.Strings.m13, Rez.Strings.m14,
                Rez.Strings.m15, Rez.Strings.m16, Rez.Strings.m17, Rez.Strings.m18, Rez.Strings.m19,
                Rez.Strings.m20, Rez.Strings.m21, Rez.Strings.m22, Rez.Strings.m23, Rez.Strings.m24,
                Rez.Strings.m25, Rez.Strings.m26];
    }

    function buildMain() {
        var menu = new WatchUi.Menu2({:title => Rez.Strings.AppName});
        menu.addItem(new WatchUi.MenuItem(text(Rez.Strings.theme), themeText(), :theme, {}));
        if (needsFtp()) {
            menu.addItem(new WatchUi.MenuItem("FTP", ftpText(), :ftp, {}));
        }
        menu.addItem(new WatchUi.MenuItem(text(Rez.Strings.courseScreen), null, :course, {}));
        menu.addItem(new WatchUi.MenuItem(text(Rez.Strings.freeScreen), null, :free, {}));
        menu.addItem(new WatchUi.MenuItem(text(Rez.Strings.restore), null, :restore, {}));
        return menu;
    }

    function buildSlots(course) {
        var slots = load(course);
        var names = metricNames();
        var menu = new WatchUi.Menu2({:title => course ? Rez.Strings.courseScreen : Rez.Strings.freeScreen});
        for (var i = 0; i < 12; i++) {
            var label = (i / 4 + 1).toString() + "-" + (i % 4 + 1).toString();
            menu.addItem(new WatchUi.MenuItem(label, text(names[slots[i]]), i, {}));
        }
        return menu;
    }

    function buildMetrics() {
        var names = metricNames();
        var menu = new WatchUi.Menu2({:title => Rez.Strings.pick});
        for (var i = 0; i < names.size(); i++) {
            menu.addItem(new WatchUi.MenuItem(text(names[i]), null, i, {}));
        }
        return menu;
    }
}

class MainMenuDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item) {
        var id = item.getId();
        if (id == :theme) {
            Settings.nextTheme();
            item.setSubLabel(Settings.themeText());
            WatchUi.requestUpdate();
            return;
        }
        if (id == :ftp) {
            var ftpMenu = Settings.buildFtp();
            WatchUi.pushView(ftpMenu, new FtpMenuDelegate(ftpMenu, item), WatchUi.SLIDE_LEFT);
            return;
        }
        if (id == :restore) {
            Settings.store(true, Metric.defaultCourse());
            Settings.store(false, Metric.defaultFree());
            item.setSubLabel(Settings.text(Rez.Strings.done));
            WatchUi.requestUpdate();
            return;
        }
        var course = id == :course;
        var menu = Settings.buildSlots(course);
        WatchUi.pushView(menu, new SlotMenuDelegate(course), WatchUi.SLIDE_LEFT);
    }
}

class FtpMenuDelegate extends WatchUi.Menu2InputDelegate {
    var _menu;
    var _item;

    function initialize(menu, item) {
        Menu2InputDelegate.initialize();
        _menu = menu;
        _item = item;
    }

    // 누를 때마다 바로 저장한다. 뒤로 가기는 기본 동작
    function onSelect(item) {
        Settings.addFtp(item.getId());
        _menu.setTitle("FTP " + Settings.ftpText());
        _item.setSubLabel(Settings.ftpText());
        WatchUi.requestUpdate();
    }
}

class SlotMenuDelegate extends WatchUi.Menu2InputDelegate {
    var _course;

    function initialize(course) {
        Menu2InputDelegate.initialize();
        _course = course;
    }

    function onSelect(item) {
        WatchUi.pushView(Settings.buildMetrics(), new MetricMenuDelegate(_course, item), WatchUi.SLIDE_LEFT);
    }
}

class MetricMenuDelegate extends WatchUi.Menu2InputDelegate {
    var _course;
    var _slotItem;

    function initialize(course, slotItem) {
        Menu2InputDelegate.initialize();
        _course = course;
        _slotItem = slotItem;
    }

    function onSelect(item) {
        var slots = Settings.load(_course);
        slots[_slotItem.getId()] = item.getId();
        Settings.store(_course, slots);
        _slotItem.setSubLabel(item.getLabel());
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}
