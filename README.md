# Hevy Bench

Open **Hevy Bench**. An active workout resumes immediately, including an interrupted Push Day from an older build. Otherwise the watch fetches your Hevy routines via Garmin Connect. Scroll with UP/DOWN and press START on the routine you want. Choosing a routine saves its prescription on the watch before the first set.

Press START to log a rep or distance set. Tap weight or quantity, adjust with UP/DOWN, confirm with START or cancel with BACK. While editing weight, tap **Switch to lb** or **Switch to kg**. UP/DOWN move to the next 5 lb or 2.5 kg increment. START remembers the unit for that exercise. Switching units alone preserves the original load. The second row shows reps, seconds or metres as prescribed. For a timed set, START begins the countdown. At zero the watch vibrates, logs the set and advances. START during the countdown immediately logs the full displayed duration. BACK cancels the attempt. Reopening resumes the countdown or logs an expired set. Distance is manually confirmed. Blank weight and 0 kg both mean bodyweight. UP from bodyweight selects the first increment. Rep ranges display in parentheses and start at the lower bound when no fixed count is prescribed. Rest follows the exercise prescription (90 seconds if unspecified, none if zero).

During rest, UP/DOWN add or remove 15 seconds, START skips and BACK undoes the previous set. From the set screen DOWN undoes and BACK exits for later recovery. To discard, press UP from an unselected set screen, select **Discard workout** with DOWN and confirm with START. **Keep workout** is the default. Discard returns to the chooser.

The final set finishes the session and automatically submits one private workout to Hevy. Until then, logging, editing, undo and discard are local. The completion screen shows the upload status. Tap **New workout** or reopen to archive the session and choose again. Offline uploads remain queued and retry while the app is open. Tap the completion status or **Check upload** in the chooser to retry. If a submission may have succeeded, the watch checks Hevy history before writing again. A routine containing an empty exercise or a set with multiple quantity types is marked unsupported.

## Hevy settings

The routine chooser reads the official HTTPS API using the configured Hevy Pro personal key. [Hevy API schema](https://developers.hevy.com/openapi.json)

For a fresh sideload, set **Hevy API key** in the Connect IQ simulator’s App Settings Editor for HEVYBNCH, then copy its generated **HEVYBNCH.SET** from the simulator’s GARMIN/APPS/SETTINGS folder to the same folder on the watch. The phone settings editor requires a store installation. The settings file contains the key; keep it private and remove temporary copies after transfer. [Garmin sideload settings guidance](https://forums.garmin.com/developer/connect-iq/f/discussion/253496/is-there-any-way-to-change-settings-in-sideloaded-app)

## Build and simulate on this Mac

Run from the project directory with Java available on PATH. A private DER signing key was generated at the location below for this project. Keep it outside source control.

```sh
sdk="$HOME/Library/Application Support/Garmin/ConnectIQ/Sdks/connectiq-sdk-mac-8.4.1-2026-02-03-e9f77eeaa"
key="$HOME/.config/hevy-garmin/developer_key.der"
mkdir -p bin
"$sdk/bin/monkeyc" -f monkey.jungle -d fr955 -y "$key" -o bin/HEVYBNCH.prg -w -r
"$sdk/bin/connectiq"
# Once the simulator is open
"$sdk/bin/monkeydo" bin/HEVYBNCH.prg fr955
```

Recovery check: select a routine, log a set, skip any rest, exit with BACK, and reopen. Verify the same exercise and next set appear. Discard the session to return to the routine chooser.

## Install over USB

Connect the 955 with a data cable. Using an MTP file manager, copy `bin/HEVYBNCH.prg` to **Internal Storage → GARMIN → Apps**. On this Mac, the equivalent command for a fresh install is:

```sh
mtp-sendfile bin/HEVYBNCH.prg /GARMIN/Apps
```

Wait for the transfer to finish and disconnect the watch. From the watch face, press START and select **Hevy Bench**. The 955 on firmware 29.52 rejected the original SDK 7.2.1 signature. The replacement built with SDK 8.4.1 was copied to the watch and verified byte-for-byte over USB. The owner confirmed installation, launched the app on a standard Forerunner 955, and logged all three sets with the upper-right button.

## Feasibility notes

- The installed `fr955` profile covers 955 / Solar, with API 5.0.0, 768 KiB watch-app memory, a 260 × 260 round touch display and START mapped to Enter. The hardware has five buttons. Garmin currently lists API 5.2 and a 64-colour MIP panel for the pair. [Garmin device table](https://developer.garmin.com/connect-iq/compatible-devices/)
- Workouts for Hevy (MIT) couples its set editor to a richer workout session. RepFlow (GPL-3.0) includes offline sync and recovery. A one-screen original implementation keeps this milestone smaller. Routines for Hevy provided a store UX reference. Its listing does not identify a source licence or include the 955 among its listed Forerunner additions. [Workouts for Hevy](https://github.com/zweihochzehn/garmin-hevy-app) · [RepFlow](https://github.com/cyuss/repflow) · [Routines for Hevy](https://apps.garmin.com/en-US/apps/fe6d90db-a65f-467c-8852-5af21fd7d754)

Next check is an end-to-end workout on the 955, including finishing offline and reconnecting.
