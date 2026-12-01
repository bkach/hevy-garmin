import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

class DiscardView extends WatchUi.View {
    private var count as Number;
    var discardSelected = false;

    function initialize(logged as Number) {
        View.initialize();
        count = logged;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        var center = dc.getWidth() / 2;
        var align = Graphics.TEXT_JUSTIFY_CENTER;
        dc.drawText(center, 28, Graphics.FONT_SMALL, "Current workout", align);
        var detail = count == 1 ? "1 logged set" : count + " logged sets";
        dc.drawText(center, 64, Graphics.FONT_SMALL, "Discard workout?", align);
        dc.drawText(center, 92, Graphics.FONT_SMALL, detail, align);
        drawChoice(dc, 127, "Keep workout", !discardSelected);
        drawChoice(dc, 167, "Discard workout", discardSelected);
        dc.drawText(center, 208, Graphics.FONT_XTINY, "START to confirm", align);
    }

    private function drawChoice(dc as Graphics.Dc, y as Number, label as String, selected as Boolean) as Void {
        if (selected) {
            dc.fillRoundedRectangle(40, y, 180, 36, 7);
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        }
        dc.drawText(130, y + 18, Graphics.FONT_SMALL, label,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
    }
}

class DiscardInput extends WatchUi.BehaviorDelegate {
    private var workout as BenchView;
    private var view as DiscardView;

    function initialize(parent as BenchView, confirmation as DiscardView) {
        BehaviorDelegate.initialize();
        workout = parent;
        view = confirmation;
    }

    function onKey(event as WatchUi.KeyEvent) as Boolean {
        var key = event.getKey();
        if (key == WatchUi.KEY_UP || key == WatchUi.KEY_DOWN) {
            view.discardSelected = key == WatchUi.KEY_DOWN;
            WatchUi.requestUpdate();
            return true;
        }
        if (key == WatchUi.KEY_ENTER) {
            if (view.discardSelected) {
                WatchUi.popView(WatchUi.SLIDE_DOWN);
                workout.resetWorkout();
                return true;
            }
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            return true;
        }
        return BehaviorDelegate.onKey(event);
    }
}
