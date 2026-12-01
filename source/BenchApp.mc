import Toybox.Application;
import Toybox.Attention;
import Toybox.Time;
import Toybox.Timer;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

class BenchApp extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary or Null) as Void { HevyUpload.start(); }
    function onStop(state as Dictionary or Null) as Void { HevyUpload.stop(); }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        var saved = Application.Storage.getValue("pushDay.v1");
        if (!(saved instanceof Dictionary) || saved["idle"] == true ||
            (saved["routine"] == null && saved["sets"].size() == 0 && saved["weight"] == 60 && saved["reps"] == 8 && saved["restUntil"] == 0)) {
            var list = new RoutineList();
            return [list, new RoutineInput(list)];
        }
        var routine = saved["routine"] == null ? legacyRoutine() : saved["routine"];
        var workout = new BenchView(routine, saved);
        if (workout.complete() && workout.archive()) {
            var chooser = new RoutineList();
            return [chooser, new RoutineInput(chooser)];
        }
        return [workout, new BenchInput(workout)];
    }
}

class BenchInput extends WatchUi.BehaviorDelegate {
    private var workout as BenchView;

    function initialize(view as BenchView) {
        BehaviorDelegate.initialize();
        workout = view;
    }

    function onMenu() as Boolean {
        if (!workout.complete()) {
            var confirm = new DiscardView(workout.loggedCount());
            WatchUi.pushView(confirm, new DiscardInput(workout, confirm), WatchUi.SLIDE_UP);
        }
        return true;
    }

    function onTap(event as WatchUi.ClickEvent) as Boolean {
        var point = event.getCoordinates();
        workout.tapControl(point[0], point[1]);
        return true;
    }

    function onKey(event as WatchUi.KeyEvent) as Boolean {
        var key = event.getKey();
        if (key == WatchUi.KEY_MENU) {
            return onMenu();
        }
        if (workout.handleStorageKey(key)) {
            return true;
        }
        if (workout.handleTimedKey(key) || workout.handleRestKey(key) || workout.handleEditKey(key)) {
            return true;
        }
        if (key == WatchUi.KEY_UP) {
            return onMenu();
        }
        if (key == WatchUi.KEY_ENTER) {
            workout.startOrLog();
            return true;
        }
        if (key == WatchUi.KEY_DOWN && workout.undoSet()) {
            return true;
        }
        return BehaviorDelegate.onKey(event);
    }
}

class BenchView extends WatchUi.View {
    private var routine as Dictionary;
    private var plan as Array;
    private const STORAGE_KEY = "pushDay.v1";
    private var resetFailed = false;
    private var saveFailed = false;
    private var archiveFailed = false;
    private const WEIGHT_Y = 86;
    private const REPS_Y = 148;
    private const ROW_HEIGHT = 56;
    private const LOG_Y = 207;
    private var editing as Symbol or Null;
    private const KG_PER_LB = 0.45359237d;
    private var poundExercises as Dictionary = {};
    private var unitsChanged = false;
    private var editPounds = false;

    private var originalWeight as Numeric or Null;
    private var originalReps as Numeric or Null;

    private const REST_SECONDS = 90;
    private const REST_STEP = 15;
    private var restUntil = 0;
    // Older saves use zero for a timed set awaiting confirmation.
    private var setUntil as Number or Null;
    private var ticker = new Timer.Timer();

    private var weight as Numeric or Null;
    private var reps as Numeric or Null;
    private var loggedSets as Array<Dictionary> = [];

    function initialize(selected as Dictionary, saved as Dictionary or Null) {
        View.initialize();
        var preferences = Application.Storage.getValue("poundExercises");
        if (preferences instanceof Dictionary) { poundExercises = preferences; }
        routine = selected;
        plan = routine["plan"];
        if (routine["sessionId"] == null) { routine["sessionId"] = Time.now().value(); }
        if (saved != null) {
            loggedSets = saved["sets"] as Array<Dictionary>;
            weight = saved["weight"];
            reps = saved["reps"];
            restUntil = saved["restUntil"];
            setUntil = saved["setUntil"];
            if (restUntil <= Time.now().value()) { restUntil = 0; }
            if (complete()) { save(); }
        } else {
            suggest();
            routine["revisionId"] = Toybox.System.getTimer();
            save();
        }
    }

    function title() as String { return routine["title"] as String; }

    private function current() as Dictionary { return plan[loggedSets.size()] as Dictionary; }

    private function suggest() as Void {
        var set = current();
        weight = set["kg"];
        reps = set["value"];
        for (var i = loggedSets.size() - 1; i >= 0; i--) {
            var prior = plan[i] as Dictionary;
            if (prior["exercise"] != set["exercise"]) { break; }
            var priorLoad = prior["kg"] == null ? 0 : prior["kg"];
            var plannedLoad = set["kg"] == null ? 0 : set["kg"];
            if (priorLoad == plannedLoad && prior["type"] == set["type"]) {
                weight = loggedSets[i]["weightKg"];
                break;
            }
        }
    }

    function loggedCount() as Number {
        return loggedSets.size();
    }

    function complete() as Boolean {
        return loggedSets.size() == plan.size();
    }

    private function save() as Void {
        try {
            Application.Storage.setValue(STORAGE_KEY, {
                "routine" => routine, "sets" => loggedSets, "weight" => weight, "reps" => reps, "restUntil" => restUntil,
                "setUntil" => setUntil
            });
            if (unitsChanged) {
                Application.Storage.setValue("poundExercises", poundExercises);
                unitsChanged = false;
            }
            if (complete()) { HevyUpload.enqueueFinished(routine, loggedSets); }
            saveFailed = false;
        } catch (error) {
            saveFailed = true;
        }
    }

    function handleStorageKey(key as Number) as Boolean {
        if (resetFailed) {
            if (key == WatchUi.KEY_ENTER) { resetFailed = false; resetWorkout(); }
            return true;
        }
        if (!saveFailed) {
            return false;
        }
        if (key == WatchUi.KEY_ENTER) {
            save();
            WatchUi.requestUpdate();
        }
        return true;
    }

    function tapControl(x as Number, y as Number) as Void {
        if (!saveFailed && complete() && routine["id"] != null && y >= 134 && y < 161) {
            HevyUpload.showStatus(HevyUpload.jobKey(routine));
            return;
        }
        if (complete() && !saveFailed && x >= 48 && x <= 212 && y >= 161 && y <= 205) {
            if (archive()) { resetWorkout(); }
            return;
        }
        if (saveFailed || setUntil != null || restUntil != 0 || complete()) {
            return;
        }
        if (editing != null) {
            if (editing == :weightField && x >= 35 && x <= 225 && y >= REPS_Y && y < REPS_Y + ROW_HEIGHT) {
                editPounds = !editPounds;
                WatchUi.requestUpdate();
            }
            return;
        }
        if (y >= WEIGHT_Y && y < WEIGHT_Y + ROW_HEIGHT) {
            editPounds = usesPounds();
            editing = :weightField;
        } else if (y >= REPS_Y && y < REPS_Y + ROW_HEIGHT) {
            editing = :repField;
        } else {
            return;
        }
        originalWeight = weight;
        originalReps = reps;
        WatchUi.requestUpdate();
    }

    function archive() as Boolean {
        try {
            if (saveFailed) { return false; }
            Application.Storage.setValue("finished." + routine["sessionId"], {"routine"=>routine, "sets"=>loggedSets});
            Application.Storage.setValue(STORAGE_KEY, {"idle"=>true});
            return true;
        } catch (error) {
            archiveFailed = true;
            WatchUi.requestUpdate();
            return false;
        }
    }

    function resetWorkout() as Void {
        try {
            Application.Storage.setValue(STORAGE_KEY, {"idle"=>true});
        } catch (error) {
            resetFailed = true;
            WatchUi.requestUpdate();
            return;
        }
        endRest();
        var list = new RoutineList();
        WatchUi.switchToView(list, new RoutineInput(list), WatchUi.SLIDE_DOWN);
    }

    function handleEditKey(key as Number) as Boolean {
        if (editing == null) {
            return false;
        }
        if (key == WatchUi.KEY_ENTER || key == WatchUi.KEY_ESC) {
            if (key == WatchUi.KEY_ESC) {
                weight = originalWeight;
                reps = originalReps;
            } else {
                if (editing == :weightField && editPounds != (poundExercises[exerciseKey()] == true)) {
                    if (editPounds) { poundExercises[exerciseKey()] = true; }
                    else { poundExercises.remove(exerciseKey()); }
                    unitsChanged = true;
                }
                save();
            }
            editing = null;
        } else if (key == WatchUi.KEY_UP || key == WatchUi.KEY_DOWN) {
            adjust(key == WatchUi.KEY_UP ? 1 : -1);
        } else {
            return false;
        }
        WatchUi.requestUpdate();
        return true;
    }

    private function adjust(direction as Number) as Void {
        if (editing == :weightField) {
            var step = editPounds ? 5.0d : 2.5d;
            var value = displayedWeight();
            var next = direction > 0 ? Math.floor(value / step) + 1 : Math.ceil(value / step) - 1;
            var load = next > 0 ? next * step : 0;
            weight = editPounds ? load * KG_PER_LB : load;
        } else {
            reps = (reps == null ? 0 : reps) + direction;
            if (reps < 1) { reps = 1; }
        }
    }

    function handleTimedKey(key as Number) as Boolean {
        if (setUntil == null) { return false; }
        if (key == WatchUi.KEY_ESC) {
            ticker.stop();
            setUntil = null;
            save();
            WatchUi.requestUpdate();
        } else if (key == WatchUi.KEY_ENTER) {
            finishTimedSet(Time.now().value());
        }
        return true;
    }

    function startOrLog() as Void {
        if (!complete() && current()["unit"].equals("s") && reps != null && reps > 0) {
            setUntil = Time.now().value() + reps.toNumber();
            save();
            ticker.start(method(:tick), 1000, true);
            WatchUi.requestUpdate();
        } else {
            logSet(Time.now().value());
        }
    }

    private function finishTimedSet(finishedAt as Number) as Void {
        ticker.stop();
        setUntil = null;
        logSet(finishedAt);
    }

    private function logSet(finishedAt as Number) as Void {
        if (complete()) { return; }
        if (reps == null) {
            editing = :repField;
            originalWeight = weight;
            originalReps = reps;
            WatchUi.requestUpdate();
            return;
        }
        var set = current();
        loggedSets.add({"weightKg"=>bodyweight() ? null : weight, "value"=>reps, "unit"=>set["unit"]});
        if (complete()) {
            routine["finishedAt"] = finishedAt;
        } else {
            suggest();
            var rest = set["rest"] == null ? REST_SECONDS : set["rest"];
            if (finishedAt + rest > Time.now().value()) {
                restUntil = finishedAt + rest;
                ticker.start(method(:tick), 1000, true);
            }
        }
        save();
        WatchUi.requestUpdate();
    }

    function handleRestKey(key as Number) as Boolean {
        if (restUntil == 0) {
            return false;
        }
        if (key == WatchUi.KEY_ENTER) {
            endRest();
        } else if (key == WatchUi.KEY_ESC) {
            return undoSet();
        } else if (key == WatchUi.KEY_UP) {
            restUntil += REST_STEP;
        } else if (key == WatchUi.KEY_DOWN) {
            restUntil -= REST_STEP;
            if (restUntil <= Time.now().value()) {
                tick();
                return true;
            }
        } else {
            return false;
        }
        save();
        WatchUi.requestUpdate();
        return true;
    }

    function undoSet() as Boolean {
        var count = loggedSets.size();
        if (count == 0 || complete()) {
            return false;
        }
        var last = loggedSets[count - 1];
        loggedSets = loggedSets.slice(0, count - 1);
        weight = last["weightKg"];
        reps = last.hasKey("value") ? last["value"] : last["reps"];
        editing = null;
        endRest();
        archiveFailed = false;
        save();
        WatchUi.requestUpdate();
        return true;
    }

    private function endRest() as Void {
        restUntil = 0;
        ticker.stop();
    }

    function tick() as Void {
        if (setUntil != null && Time.now().value() >= setUntil) {
            finishTimedSet(setUntil == 0 ? Time.now().value() : setUntil);
            Attention.vibrate([new Attention.VibeProfile(90, 500)]);
        } else if (restUntil != 0 && Time.now().value() >= restUntil) {
            endRest();
            save();
            Attention.vibrate([new Attention.VibeProfile(80, 400)]);
        }
        WatchUi.requestUpdate();
    }

    function onHide() as Void {
        ticker.stop();
    }

    private function counting() as Boolean {
        return restUntil != 0 || setUntil != null;
    }

    function onShow() as Void {
        if (counting()) {
            tick();
            if (counting()) {
                ticker.start(method(:tick), 1000, true);
            }
        }
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        var center = dc.getWidth() / 2;
        var align = Graphics.TEXT_JUSTIFY_CENTER;
        if (saveFailed || resetFailed) {
            dc.drawText(center, 84, Graphics.FONT_MEDIUM, "Save failed", align);
            dc.drawText(center, 133, Graphics.FONT_SMALL, "START to retry", align);
            return;
        }
        if (setUntil != null) {
            drawName(dc, 24, current()["name"]);
            dc.drawText(center, 89, Graphics.FONT_LARGE,
                countdown(setUntil), align);
            dc.drawText(center, 146, Graphics.FONT_SMALL,
                "START to log now", align);
            dc.drawText(center, 193, Graphics.FONT_XTINY, "BACK to cancel", align);
            return;
        }
        if (restUntil != 0) {
            dc.drawText(center, 14, Graphics.FONT_SMALL, "REST", align);
            dc.drawText(center, 42, Graphics.FONT_LARGE, countdown(restUntil), align);
            drawName(dc, 82, current()["name"]);
            var target = weightText() + " x " + quantityText();
            dc.drawText(center, 123, Graphics.FONT_SMALL, target, align);
            dc.drawText(center, 161, Graphics.FONT_XTINY, "UP +15s   DOWN -15s", align);
            dc.drawText(center, 196, Graphics.FONT_XTINY, "START skip   BACK undo", align);
            return;
        }
        if (complete()) {
            drawName(dc, 24, title());
            dc.drawText(center, 64, Graphics.FONT_LARGE, "Complete", align);
            dc.drawText(center, 112, Graphics.FONT_SMALL, loggedSets.size() == 1 ? "1 set logged" : loggedSets.size() + " sets logged", align);
            if (routine["id"] != null) {
                dc.drawText(center, 139, Graphics.FONT_XTINY, HevyUpload.status(HevyUpload.job(HevyUpload.jobKey(routine))), align);
            }
            dc.drawRoundedRectangle(48, 161, 164, 44, 8);
            dc.drawText(center, 167, Graphics.FONT_SMALL, archiveFailed ? "Retry new workout" : "New workout", align);
            return;
        }

        var set = current();
        drawName(dc, 12, set["name"]);
        var counter = Lang.format("Set $1$ of $2$", [set["index"] + 1, set["count"]]);
        if (set["type"] != null && !set["type"].equals("normal")) { counter += " " + set["type"]; }
        var range = set["range"];
        if (range instanceof Dictionary && range["start"] != null && range["end"] != null) {
            counter += "  (" + range["start"] + "-" + range["end"] + ")";
        }
        dc.drawText(center, 54, Graphics.FONT_SMALL, counter, align);
        drawRow(dc, WEIGHT_Y, weightText(), editing == :weightField);
        if (editing == :weightField) {
            dc.drawRoundedRectangle(35, REPS_Y, 190, ROW_HEIGHT, 10);
            dc.drawText(center, REPS_Y + ROW_HEIGHT / 2, Graphics.FONT_SMALL, editPounds ? "Switch to kg" : "Switch to lb",
                align | Graphics.TEXT_JUSTIFY_VCENTER);
        } else {
            drawRow(dc, REPS_Y, quantityText(), editing == :repField);
        }
        var hint = set["unit"].equals("s") ? "START timer" : "START to log";
        dc.drawText(center, LOG_Y, Graphics.FONT_SMALL, editing == null ? hint : "START to save", align);
    }

    private function countdown(deadline as Number) as String {
        var remaining = deadline - Time.now().value();
        if (remaining < 0) { remaining = 0; }
        return (remaining / 60).toString() + ":" + (remaining % 60).format("%02d");
    }

    private function bodyweight() as Boolean {
        return weight == null || weight == 0;
    }

    private function exerciseKey() as String {
        var set = current();
        return (set["template"] == null ? set["name"] : set["template"]) as String;
    }

    private function usesPounds() as Boolean {
        return editing == :weightField ? editPounds : poundExercises[exerciseKey()] == true;
    }

    private function displayedWeight() as Double {
        var kg = weight == null ? 0.0d : weight.toDouble();
        var value = usesPounds() ? kg / KG_PER_LB : kg;
        // Step from the visible hundredth, including 45.00 lb from a converted Hevy load.
        return Math.round(value * 100).toDouble() / 100;
    }

    private function weightText() as String {
        if (bodyweight()) { return "Bodyweight"; }
        var value = displayedWeight();
        var format = value == value.toNumber() ? "%.0f" : (value * 10 == Math.round(value * 10) ? "%.1f" : "%.2f");
        return value.format(format) + (usesPounds() ? " lb" : " kg");
    }

    private function quantityText() as String {
        var set = current();
        var result = (reps == null ? "Add" : reps.toString()) + " " + set["unit"];
        return result;
    }

    private function drawName(dc as Graphics.Dc, y as Number, name as String) as Void {
        var font = Graphics.FONT_XTINY;
        if (dc.getTextWidthInPixels(name, Graphics.FONT_SMALL) <= 165) {
            dc.drawText(130, y + 9, Graphics.FONT_SMALL, name, Graphics.TEXT_JUSTIFY_CENTER);
            return;
        }
        var words = [];
        var cursor = 0;
        for (var n = 0; n <= name.length(); n++) {
            if (n == name.length() || name.substring(n,n+1).equals(" ")) {
                words.add(name.substring(cursor,n));
                cursor = n + 1;
            }
        }
        var first = "", second = "";
        for (var i = 0; i < words.size(); i++) {
            var candidate = first.length() == 0 ? words[i] : first + " " + words[i];
            if (second.length() == 0 && dc.getTextWidthInPixels(candidate, font) <= 158) {
                first = candidate;
            } else {
                second += (second.length() == 0 ? "" : " ") + words[i];
            }
        }
        dc.drawText(130, y, font, first, Graphics.TEXT_JUSTIFY_CENTER);
        if (second.length() > 0) { dc.drawText(130, y + 20, font, second, Graphics.TEXT_JUSTIFY_CENTER); }
    }

    private function drawRow(dc as Graphics.Dc, y as Number, value as String, selected as Boolean) as Void {
        if (selected) {
            dc.fillRoundedRectangle(35, y, 190, ROW_HEIGHT, 10);
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        } else {
            dc.drawRoundedRectangle(35, y, 190, ROW_HEIGHT, 10);
        }
        dc.drawText(dc.getWidth() / 2, y + ROW_HEIGHT / 2, Graphics.FONT_LARGE, value,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
    }
}
