import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class CockpitApp extends Application.AppBase {
    var model;

    function initialize() {
        AppBase.initialize();
        model = null;
    }

    function getInitialView() {
        model = new RideModel();
        return [new CockpitView(model)];
    }

    // 540 기기 안의 데이터필드 설정 메뉴
    function getSettingsView() {
        return [Settings.buildMain(), new MainMenuDelegate()];
    }

    function onStop(state) {
        if (model != null) {
            model.save();
        }
    }

    function ftpChanged() {
        if (model != null) {
            model.loadProfile();
        }
    }

    function slotsChanged() {
        if (model != null) {
            model.loadSlots();
        }
    }
}
