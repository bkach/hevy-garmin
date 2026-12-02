import Toybox.Application;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Timer;
import Toybox.WatchUi;

// The outbox holds immutable completed workouts until Hevy acknowledges them.
module HevyUpload {
    const URL = "https://api.hevyapp.com/v1/workouts";
    const INDEX = "hevy.pending";
    var active as String or Null;
    const DESCRIPTION = "Logged on Garmin Forerunner 955";
    var candidate as String or Null;
    var checkingPage = 1;
    var retryTimer as Timer.Timer or Null;

    function utc(seconds as Number) as String {
        var d = Gregorian.utcInfo(new Time.Moment(seconds), Time.FORMAT_SHORT);
        return Lang.format("$1$-$2$-$3$T$4$:$5$:$6$Z", [d.year, d.month.format("%02d"),
            d.day.format("%02d"), d.hour.format("%02d"), d.min.format("%02d"), d.sec.format("%02d")]);
    }

    function jobKey(routine as Dictionary) as String {
        return "hevy.job." + routine["id"] + "." + routine["sessionId"] + "." + routine["revisionId"];
    }

    function body(routine as Dictionary, sets as Array, endTime as Number) as Dictionary {
        var plan = routine["plan"] as Array;
        var exercises = [];
        var group = [];
        var previous = -1;
        for (var i = 0; i < sets.size(); i++) {
            var planned = plan[i] as Dictionary;
            var logged = sets[i] as Dictionary;
            if (planned["exercise"] != previous) {
                previous = planned["exercise"];
                group = [];
                exercises.add({"exercise_template_id"=>planned["template"], "sets"=>group});
            }
            var unit = logged["unit"];
            var field = unit.equals("s") ? "duration_seconds" : (unit.equals("m") ? "distance_meters" : "reps");
            group.add({"type"=>planned["type"], "weight_kg"=>logged["weightKg"], field=>logged["value"]});
        }
        return {"workout"=>{"title"=>routine["title"], "description"=>DESCRIPTION,
            "start_time"=>utc(routine["sessionId"]), "end_time"=>utc(endTime),
            "is_private"=>false, "exercises"=>exercises}};
    }

    function pending() as Array {
        var ids = Application.Storage.getValue(INDEX);
        return ids instanceof Array ? ids : [];
    }

    function job(id as String) as Dictionary or Null {
        return Application.Storage.getValue(id) as Dictionary or Null;
    }

    function indexJob(id as String, include as Boolean) as Void {
        var ids = pending();
        if (include && ids.indexOf(id) == -1) {
            ids.add(id);
        } else if (!include && ids.indexOf(id) != -1) {
            ids.remove(id);
        } else { return; }
        Application.Storage.setValue(INDEX, ids);
    }

    function enqueueFinished(routine as Dictionary, sets as Array) as Void {
        var plan = routine["plan"] as Array;
        if (routine["id"] == null || sets.size() != plan.size()) { return; }
        var id = jobKey(routine);
        var j = job(id);
        if (j == null) { j = {"title"=>routine["title"], "phase"=>"ready"}; }
        if (j["final"] == true) { return; }
        // A prior build may already have uploaded this exact completed session.
        if (routine["finishedAt"] == null && j["phase"].equals("sent") &&
                j["version"] == routine["revision"]) { return; }
        var endTime = routine["finishedAt"] != null ? routine["finishedAt"] : routine["changedAt"];
        if (endTime == null) { return; }
        j["final"] = true;
        j["body"] = body(routine, sets, endTime);
        if (j["remote"] != null || (!j["phase"].equals("uncertain") && !j["phase"].equals("notFound"))) {
            j["phase"] = "ready";
            j["message"] = null;
        }
        j["nextTry"] = 0;
        indexJob(id, true);
        Application.Storage.setValue(id, j);
        pump();
    }

    function start() as Void {
        // Older versions queued the active workout after each edit. Keep its
        // remote ID for completion, but never dispatch its partial payload.
        var saved = Application.Storage.getValue("pushDay.v1");
        if (saved instanceof Dictionary && saved["routine"] instanceof Dictionary) {
            var routine = saved["routine"] as Dictionary;
            if (routine["revision"] != null) {
                var old = job(jobKey(routine));
                if (old != null && old["final"] != true) { indexJob(jobKey(routine), false); }
            }
        }
        if (retryTimer == null) { retryTimer = new Timer.Timer(); }
        retryTimer.start(new Lang.Method(HevyUpload, :pump), 30000, true);
        pump();
    }

    function stop() as Void {
        if (retryTimer != null) { retryTimer.stop(); }
    }

    function pump() as Void {
        if (active != null) { return; }
        var ids = pending();
        for (var i = 0; i < ids.size(); i++) {
            var id = ids[i] as String;
            var j = job(id);
            if (j == null || j["phase"].equals("sent")) { indexJob(id, false); continue; }
            var phase = j["phase"];
            if (phase.equals("blocked") || phase.equals("notFound") || j["body"] == null) { continue; }
            if (j["nextTry"] != null && j["nextTry"] > Time.now().value()) { continue; }
            var key = Application.Properties.getValue("HevyApiKey");
            if (!(key instanceof String) || key.length() == 0) {
                j["phase"] = phase.equals("uncertain") ? "uncertain" : "blocked";
                j["message"] = "API key needed";
                j["nextTry"] = Time.now().value() + 60;
                Application.Storage.setValue(id, j);
                continue;
            }
            active = id;
            try {
                if (phase.equals("uncertain")) {
                    checkingPage = 1;
                    candidate = null;
                    checkPage(j, key);
                } else if (j["remote"] == null) {
                    // Test reachability before putting the first POST on the wire.
                    request(URL + "/count", null, key, Communications.HTTP_REQUEST_METHOD_GET, new Lang.Method(HevyUpload, :onPreflight));
                } else {
                    request(URL + "/" + j["remote"], j["body"], key,
                        Communications.HTTP_REQUEST_METHOD_PUT, new Lang.Method(HevyUpload, :onWrite));
                }
            } catch (error) {
                fail("Connection error", false);
            }
            return;
        }
    }

    function request(url as String, params as Dictionary or Null, key as String,
            verb as Communications.HttpRequestMethod, callback as Method) as Void {
        Communications.makeWebRequest(url, params, {:method=>verb, :responseType=>Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON,
            :headers=>{"api-key"=>key, "Content-Type"=>Communications.REQUEST_CONTENT_TYPE_JSON, "Accept"=>"application/json"}}, callback);
    }

    function release() as Void {
        active = null;
        WatchUi.requestUpdate();
    }

    function currentJob() as Dictionary or Null {
        return active == null ? null : job(active);
    }

    function fail(message as String, blocked as Boolean) as Void {
        var j = currentJob();
        if (j != null) {
            j["message"] = message;
            if (blocked && !j["phase"].equals("uncertain")) { j["phase"] = "blocked"; }
            j["nextTry"] = Time.now().value() + 60;
            Application.Storage.setValue(active, j);
        }
        release();
    }

    function onPreflight(code as Number, data as Dictionary or String or Null) as Void {
        var j = currentJob();
        if (j == null || j["body"] == null) { release(); return; }
        if (code != 200) { fail("Connection: " + code, code == 401 || code == 403); return; }
        var key = Application.Properties.getValue("HevyApiKey") as String;
        // This MUST reach storage before creating a remote workout.
        j["phase"] = "uncertain";
        j["since"] = Time.now().value() - 86400;
        Application.Storage.setValue(active, j);
        try {
            request(URL, j["body"], key, Communications.HTTP_REQUEST_METHOD_POST, new Lang.Method(HevyUpload, :onWrite));
        } catch (error) { fail("Check Hevy", false); }
    }

    function onWrite(code as Number, data as Dictionary or String or Null) as Void {
        var j = currentJob();
        if (j == null) { release(); return; }
        var created = j["remote"] == null;
        if ((created && code == 201) || (!created && code == 200)) {
            j["phase"] = "sent";
            j["message"] = null;
            j["body"] = null;
            Application.Storage.setValue(active, j);
            indexJob(active, false);
            release();
            pump();
            return;
        }
        if (code == 400 || code == 401 || code == 403 || code == 429) {
            j["phase"] = "ready";
            Application.Storage.setValue(active, j);
            fail("Hevy returned " + code, code != 429);
        } else {
            fail(created ? "Check Hevy" : "Update: " + code, code == 404);
        }
    }

    function checkPage(j as Dictionary, key as String) as Void {
        request(URL + "/events", {"since"=>utc(j["since"]), "pageSize"=>1, "page"=>checkingPage},
            key, Communications.HTTP_REQUEST_METHOD_GET, new Lang.Method(HevyUpload, :onEvents));
    }

    function matchesWorkout(j as Dictionary, row as Dictionary) as Boolean {
        var description = row["description"];
        if (!(description instanceof String)) { return false; }
        // Earlier versions wrote a unique session marker into the description.
        if (j["marker"] != null && description.equals(j["marker"])) { return true; }
        var payload = j["body"] as Dictionary;
        var sent = payload["workout"] as Dictionary;
        if (!description.equals(DESCRIPTION) || !j["title"].equals(row["title"])) { return false; }
        var start = sent["start_time"] as String;
        return start.equals(row["start_time"]) ||
            (start.substring(0, start.length() - 1) + ".000Z").equals(row["start_time"]);
    }

    function onEvents(code as Number, data as Dictionary or String or Null) as Void {
        var j = currentJob();
        if (j == null) { release(); return; }
        if (code != 200 || !(data instanceof Dictionary) || !(data["events"] instanceof Array)
                || data["page"] != checkingPage || !(data["page_count"] instanceof Number)) {
            fail("Check failed: " + code, false); return;
        }
        var events = data["events"] as Array;
        for (var i = 0; i < events.size(); i++) {
            var event = events[i] as Dictionary;
            var row = event["workout"];
            if (row instanceof Dictionary && row["id"] instanceof String && matchesWorkout(j, row)) {
                if (candidate != null && !candidate.equals(row["id"])) {
                    j["phase"] = "notFound";
                    j["message"] = "Multiple matches";
                    Application.Storage.setValue(active, j);
                    release();
                    return;
                }
                candidate = row["id"];
            }
        }
        if (checkingPage < data["page_count"]) {
            checkingPage++;
            checkPage(j, Application.Properties.getValue("HevyApiKey") as String);
            return;
        }
        if (candidate != null) {
            j["remote"] = candidate;
            j["phase"] = "ready";
            j["message"] = null;
            j["nextTry"] = 0;
            Application.Storage.setValue(active, j);
            release();
            pump();
            return;
        }
        j["phase"] = "notFound";
        j["message"] = "Check Hevy history";
        Application.Storage.setValue(active, j);
        release(); // No second POST without an explicit user decision.
    }

    function retry(id as String) as Void {
        var j = job(id);
        if (j == null || active != null || j["phase"].equals("sent")) { return; }
        if (j["phase"].equals("notFound")) {
            j["phase"] = "uncertain";
        } else if (!j["phase"].equals("uncertain")) { j["phase"] = "ready"; }
        j["nextTry"] = 0;
        j["message"] = null;
        Application.Storage.setValue(id, j);
        pump();
    }

    function showStatus(id as String) as Void {
        var j = job(id);
        if (j == null) { return; }
        var menu = new WatchUi.Menu2({:title=>status(j)});
        if (!j["phase"].equals("sent")) {
            menu.addItem(new WatchUi.MenuItem("Check / retry", null, :retry, null));
        }
        menu.addItem(new WatchUi.MenuItem("Back", null, :back, null));
        WatchUi.pushView(menu, new HevyStatusInput(id), WatchUi.SLIDE_UP);
    }

    function needsAttention(j as Dictionary or Null) as Boolean {
        return j != null && (j["phase"].equals("blocked") || j["phase"].equals("notFound") ||
            "API key needed".equals(j["message"]));
    }

    function status(j as Dictionary or Null) as String {
        if (j == null) { return "Local only"; }
        if (j["phase"].equals("sent")) { return "Uploaded to Hevy"; }
        if (j["message"] != null) { return j["message"]; }
        if (j["phase"].equals("uncertain")) { return "Checking Hevy"; }
        return "Upload pending";
    }
}

class HevyStatusInput extends WatchUi.Menu2InputDelegate {
    private var id as String;
    function initialize(key as String) { Menu2InputDelegate.initialize(); id = key; }
    function onSelect(item as WatchUi.MenuItem) as Void {
        if (item.getId() == :retry) { HevyUpload.retry(id); }
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}
