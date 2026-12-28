import Toybox.Application;
import Toybox.Lang;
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
