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
        workout.openMenu();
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
    private const EDIT_COLOR = 0x55AAFF;
    private const ATTENTION_COLOR = 0xFFAA55;
    private var routine as Dictionary;
    private var plan as Array;
    private const STORAGE_KEY = "pushDay.v1";
    private var resetFailed = false;
    private var saveFailed = false;
    private var archiveFailed = false;
    private const WEIGHT_Y = 86;
    private const REPS_Y = 148;
    private const ROW_HEIGHT = 56;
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

    function openMenu() as Void {
        if (complete() || editing != null || setUntil != null || restUntil != 0 || saveFailed || resetFailed) { return; }
        var menu = new WatchUi.Menu2({:title=>"Workout menu"});
        menu.addItem(new WatchUi.MenuItem("View workout", null, :overview, null));
        menu.addItem(new WatchUi.MenuItem("Discard workout", null, :discard, null));
        WatchUi.pushView(menu, new WorkoutMenuInput(self), WatchUi.SLIDE_UP);
    }

    function openOverview() as Void {
        var overview = new WatchUi.Menu2({:title=>title()});
        overview.addItem(new WatchUi.MenuItem(loggedCount() + " / " + plan.size() + " sets", "Workout progress", :progress, null));
        for (var i = 0; i < plan.size();) {
            var set = plan[i] as Dictionary;
            var count = set["count"] as Number;
            var prescription = overviewTarget(set);
            var detail = count + " x " + prescription;
            for (var n = 1; n < count; n++) {
                if (!prescription.equals(overviewTarget(plan[i+n]))) {
                    detail = count + " sets / varied";
                    break;
                }
            }
            var label = set["name"] as String;
            if (i + count <= loggedCount()) { label = "Done: " + label; }
            else if (i <= loggedCount()) {
                label = "Now: " + label;
                detail = "Set " + (loggedCount() - i + 1) + "/" + count + " / " + overviewTarget(plan[loggedCount()]);
            }
            overview.addItem(new WatchUi.MenuItem(label, detail, i, null));
            i += count;
        }
        WatchUi.pushView(overview, new OverviewInput(), WatchUi.SLIDE_UP);
    }

    private function overviewTarget(set as Dictionary) as String {
        var value = set["value"] == null ? "?" : set["value"].toString();
        var range = set["range"];
        if (range instanceof Dictionary && range["start"] != null && range["end"] != null) {
            value = range["start"] + "-" + range["end"];
        }
        var key = set["template"] == null ? set["name"] : set["template"];
        return value + " " + set["unit"] + " / " + formatLoad(set["kg"], poundExercises[key] == true);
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
        var weightY = primaryQuantity() ? REPS_Y : WEIGHT_Y;
        var targetY = primaryQuantity() ? WEIGHT_Y : REPS_Y;
        if (y >= weightY && y < weightY + ROW_HEIGHT) {
            editPounds = usesPounds();
            editing = :weightField;
        } else if (y >= targetY && y < targetY + ROW_HEIGHT) {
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
        var middle = align | Graphics.TEXT_JUSTIFY_VCENTER;
        if (saveFailed || resetFailed) {
            dc.setColor(ATTENTION_COLOR, Graphics.COLOR_BLACK);
            dc.drawText(center, 84, Graphics.FONT_MEDIUM, "Save failed", align);
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
            dc.drawText(center, 130, Graphics.FONT_SMALL, "Retry save", align);
            buttonCue(dc, :enter, :retry);
            return;
        }
        if (setUntil != null) {
            drawName(dc, 45, current()["name"]);
            dc.drawText(center, 130, Graphics.FONT_NUMBER_HOT, countdown(setUntil), middle);
            buttonCue(dc, :enter, :check);
            buttonCue(dc, :back, :cancel);
            return;
        }
        if (restUntil != 0) {
            dc.drawText(center, 39, Graphics.FONT_SMALL, "Rest", align);
            dc.drawText(center, 122, Graphics.FONT_NUMBER_HOT, countdown(restUntil), middle);
            drawName(dc, 154, current()["name"]);
            dc.drawText(center, 203, Graphics.FONT_XTINY, bodyweight() ? quantityText() : weightText() + " x " + quantityText(), align);
            buttonCue(dc, :up, :plus);
            buttonCue(dc, :down, :minus);
            buttonCue(dc, :enter, :skip);
            buttonCue(dc, :back, :undo);
            return;
        }
        if (complete()) {
            drawName(dc, 30, title());
            dc.drawText(center, 77, Graphics.FONT_LARGE, "Complete", align);
            dc.drawText(center, 115, Graphics.FONT_SMALL, loggedSets.size() == 1 ? "1 set" : loggedSets.size() + " sets", align);
            if (routine["id"] != null) {
                var job = HevyUpload.job(HevyUpload.jobKey(routine));
                if (HevyUpload.needsAttention(job)) { dc.setColor(ATTENTION_COLOR, Graphics.COLOR_BLACK); }
                dc.drawText(center, 139, Graphics.FONT_XTINY, HevyUpload.status(job), align);
                dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
            }
            dc.drawRoundedRectangle(53, 166, 154, 39, 8);
            if (archiveFailed) { dc.setColor(ATTENTION_COLOR, Graphics.COLOR_BLACK); }
            dc.drawText(center, 170, Graphics.FONT_SMALL, archiveFailed ? "Retry archive" : "New workout", align);
            return;
        }
        var set = current();
        if (editing != null) {
            var isWeight = editing == :weightField;
            dc.drawText(center, 58, Graphics.FONT_SMALL, isWeight ? "Weight" : (set["unit"].equals("reps") ? "Reps" : (set["unit"].equals("s") ? "Duration" : "Distance")), align);
            dc.setColor(EDIT_COLOR, Graphics.COLOR_BLACK);
            dc.drawText(center, 130, Graphics.FONT_LARGE, isWeight ? weightText() : quantityText(), middle);
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
            if (isWeight) {
                dc.drawRoundedRectangle(61, REPS_Y + 14, 138, 42, 8);
                dc.drawText(center, REPS_Y + 20, Graphics.FONT_SMALL, editPounds ? "Use kg" : "Use lb", align);
            }
            buttonCue(dc, :up, :plus);
            buttonCue(dc, :down, :minus);
            buttonCue(dc, :enter, :check);
            buttonCue(dc, :back, :cancel);
            return;
        }
        drawName(dc, 15, set["name"]);
        var counter = "Set " + (set["index"] + 1) + " of " + set["count"];
        if (set["type"] != null && !set["type"].equals("normal")) { counter += " " + set["type"]; }
        dc.drawText(center, 61, Graphics.FONT_XTINY, counter, align);
        dc.drawText(center, 126, Graphics.FONT_LARGE, primaryQuantity() ? quantityText() : weightText(), middle);
        dc.drawText(center, 178, Graphics.FONT_MEDIUM, primaryQuantity() ? weightText() : quantityText(), middle);
        var range = set["range"];
        if (range instanceof Dictionary && range["start"] != null && range["end"] != null) {
            dc.drawText(center, 201, Graphics.FONT_XTINY, range["start"] + "-" + range["end"] + " reps", align);
        }
        buttonCue(dc, :up, :menu);
        buttonCue(dc, :enter, set["unit"].equals("s") ? :play : :check);
        if (loggedSets.size() > 0) { buttonCue(dc, :down, :undo); }
    }

    private function primaryQuantity() as Boolean {
        return !current()["unit"].equals("reps") || bodyweight();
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
        return visibleLoad(weight, usesPounds());
    }

    private function visibleLoad(load as Numeric or Null, pounds as Boolean) as Double {
        var kg = load == null ? 0.0d : load.toDouble();
        var value = pounds ? kg / KG_PER_LB : kg;
        // Step from the visible hundredth, including 45.00 lb from a converted Hevy load.
        return Math.round(value * 100).toDouble() / 100;
    }

    private function weightText() as String {
        return formatLoad(weight, usesPounds());
    }

    private function formatLoad(load as Numeric or Null, pounds as Boolean) as String {
        if (load == null || load == 0) { return "Bodyweight"; }
        var value = visibleLoad(load, pounds);
        var format = value == value.toNumber() ? "%.0f" : (value * 10 == Math.round(value * 10) ? "%.1f" : "%.2f");
        return value.format(format) + (pounds ? " lb" : " kg");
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

}
