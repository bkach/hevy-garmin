import Toybox.Lang;

// Store only the prescription and identifiers needed by the local session.
function importRoutine(row as Dictionary) as Dictionary or Null {
    var exercises = row["exercises"];
    if (!(row["id"] instanceof String) || !(row["title"] instanceof String) || !(exercises instanceof Array)) {
        return null;
    }
    var plan = [];
    for (var e = 0; e < exercises.size(); e++) {
        var ex = exercises[e] as Dictionary;
        var sets = ex["sets"];
        if (!(ex["title"] instanceof String) || !(sets instanceof Array) || sets.size() == 0) {
            return null;
        }
        for (var i = 0; i < sets.size(); i++) {
            var set = sets[i] as Dictionary;
            var seconds = set["duration_seconds"], metres = set["distance_meters"];
            var range = set["rep_range"], reps = set["reps"];
            if ((seconds != null && metres != null) ||
                ((seconds != null || metres != null) && (range != null || reps != null))) {
                return null;
            }
            var unit = "reps";
            var value = reps;
            if (seconds != null) {
                unit = "s";
                value = seconds;
            } else if (metres != null) {
                unit = "m";
                value = metres;
            } else if (value == null && range instanceof Dictionary) {
                value = range["start"] != null ? range["start"] : range["end"];
            }
            plan.add({"name"=>ex["title"], "template"=>ex["exercise_template_id"], "exercise"=>e,
                "index"=>i, "count"=>sets.size(), "type"=>set["type"], "kg"=>set["weight_kg"],
                "unit"=>unit, "value"=>value, "range"=>range, "rest"=>ex["rest_seconds"]});
        }
    }
    if (plan.size() == 0) { return null; }
    return {"title"=>row["title"], "id"=>row["id"], "plan"=>plan};
}

// Older builds saved a fixed Push Day without a prescription.
function legacyRoutine() as Dictionary {
    var plan = [];
    var names = ["Bench Press", "Incline DB Press", "Cable Fly"];
    var weights = [60.0f, 24.0f, 15.0f];
    var reps = [8, 10, 12];
    for (var e = 0; e < names.size(); e++) {
        for (var i = 0; i < 3; i++) {
            plan.add({"name"=>names[e], "exercise"=>e, "index"=>i, "count"=>3, "kg"=>weights[e],
                "unit"=>"reps", "value"=>reps[e], "rest"=>90, "type"=>"normal"});
        }
    }
    return {"title"=>"Push Day", "plan"=>plan};
}
