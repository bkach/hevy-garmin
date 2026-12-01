import Toybox.Application;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// Fetch one routine at a time to bound the network response size.
class RoutineList extends WatchUi.Menu2 {
    private var choices as Array = [];
    private var page = 1;
    private var closed = false;
    private var titleCount = 0;
    private var pendingCount = 0;

    function initialize() {
        Menu2.initialize({:title => "Choose routine"});
        var ids = HevyUpload.pending();
        for (var i = 0; i < ids.size(); i++) {
            var j = HevyUpload.job(ids[i]);
            if (j != null) {
                addItem(new WatchUi.MenuItem(j["title"], "Check upload", ids[i], null));
                pendingCount++;
            }
        }
        loadPage(1);
    }

    function closeList() as Void {
        closed = true;
    }

    function loadPage(number as Number) as Void {
        page = number;
        var key = Application.Properties.getValue("HevyApiKey");
        if (!(key instanceof String) || key.length() == 0) {
            addItem(new WatchUi.MenuItem("API key needed", "Configure on Mac", :retry, null));
            return;
        }
        addItem(new WatchUi.MenuItem("Loading...", null, :loading, null));
        Communications.makeWebRequest("https://api.hevyapp.com/v1/routines",
            {"page" => number, "pageSize" => 1},
            {:method => Communications.HTTP_REQUEST_METHOD_GET,
             :headers => {"api-key" => key, "Accept" => "application/json"},
             :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON},
            method(:onPage));
    }

    function onPage(code as Number, data as Dictionary or String or Null) as Void {
        if (closed) {
            return;
        }
        deleteItem(pendingCount + titleCount);
        WatchUi.requestUpdate();
        var message = "Request failed " + code;
        if (code == 200 && data instanceof Dictionary) {
            var rows = data["routines"];
            var pages = data["page_count"];
            if (rows instanceof Array && pages instanceof Number && data["page"] == page) {
                if (rows.size() == 0 && page == 1) {
                    addItem(new WatchUi.MenuItem("No routines", null, :empty, null));
                    return;
                }
                var routine = rows.size() == 1 ? rows[0] : null;
                if (routine instanceof Dictionary && routine["title"] instanceof String) {
                    var choice = importRoutine(routine);
                    choices.add(choice);
                    addItem(new WatchUi.MenuItem(routine["title"], choice == null ? "Unsupported sets" : null, titleCount, null));
                    titleCount++;
                    if (page < pages) {
                        loadPage(page + 1);
                    }
                    return;
                }
            }
            message = "Unexpected response";
        } else if (code == 401 || code == 403) {
            message = "Check API key";
        } else if (code < 0) {
            message = "Connection error " + code;
        }
        addItem(new WatchUi.MenuItem(message, "START to retry", :retry, null));
    }

    function selectItem(id as Object) as Void {
        if (id instanceof String) { HevyUpload.showStatus(id); return; }
        if (id instanceof Number && choices[id] != null) {
            closed = true;
            var workout = new BenchView(choices[id], null);
            WatchUi.switchToView(workout, new BenchInput(workout), WatchUi.SLIDE_UP);
        } else if (id == :retry) {
            deleteItem(pendingCount + titleCount);
            loadPage(page);
        }
    }
}

class RoutineInput extends WatchUi.Menu2InputDelegate {
    private var list as RoutineList;

    function initialize(view as RoutineList) {
        Menu2InputDelegate.initialize();
        list = view;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        list.selectItem(item.getId());
    }

    function onBack() as Void {
        list.closeList();
        System.exit();
    }
}
