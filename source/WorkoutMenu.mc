import Toybox.WatchUi;

class WorkoutMenuInput extends WatchUi.Menu2InputDelegate {
    private var workout as BenchView;

    function initialize(parent as BenchView) {
        Menu2InputDelegate.initialize();
        workout = parent;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        if (item.getId() == :overview) {
            workout.openOverview();
        } else if (item.getId() == :discard) {
            var view = new DiscardView(workout.loggedCount());
            WatchUi.pushView(view, new DiscardInput(workout, view), WatchUi.SLIDE_UP);
        }
    }
}

class OverviewInput extends WatchUi.Menu2InputDelegate {
    function initialize() { Menu2InputDelegate.initialize(); }
    // Read-only list. Native menu scrolling and BACK handle navigation.
    function onSelect(item as WatchUi.MenuItem) as Void {}
}
