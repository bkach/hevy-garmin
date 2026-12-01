# Hevy Bench

Log a Hevy strength routine on a Garmin Forerunner 955. Choose your routine on the watch, press the upper-right button after each set, and put your phone back in your gym bag. The watch handles rest timers and sends one private workout to your Hevy history when you log the final set.

## A workout on the watch

| Choose a routine | Log a set |
| --- | --- |
| ![Routine chooser with Push Day selected and Pull Day below](docs/screenshots/routines.png) | ![Dumbbell Press, set 1 of 2, with 20.41 kg and 8 reps](docs/screenshots/set.png) |
| **Adjust the weight** | **Rest between sets** |
| ![Weight editor showing 50 lb, Switch to kg, and START to save](docs/screenshots/weight.png) | ![Rest countdown showing 1 minute 30 seconds and the upcoming set](docs/screenshots/rest.png) |

Screenshots from the Garmin Forerunner 955 simulator using a sample routine.

1. **Choose a routine.** Open **Hevy Bench** from the watch’s activity list. Scroll with UP/DOWN on the left, then press START (upper right). The chooser loads your existing Hevy routines through Garmin Connect on your paired phone. Once selected, the routine is saved on the watch.
2. **Log what you lifted.** If the weight and reps look right, press START once. To change either value, tap it, adjust with UP/DOWN, and press START to save. Press START again after doing the set to log it. BACK (lower right) cancels an edit.
3. **Match the equipment.** Tap the weight, then **Switch to lb** or **Switch to kg**. For example, 20.41 kg displays as 45 lb. Switching preserves the load. UP/DOWN move to the next 5 lb or 2.5 kg increment, and START remembers the unit for that exercise. Zero or blank weight means bodyweight.
4. **Rest, then continue.** Rest starts automatically when prescribed. UP/DOWN add or remove 15 seconds, START skips rest, and BACK undoes the set you just logged. The watch vibrates when rest ends. For a timed exercise, START begins the set timer. At zero it logs automatically. Pressing START early logs the full displayed duration.
5. **Finish in Hevy.** Logging the final set completes the workout and starts the upload. If offline, the watch keeps the completed session and retries while the app is open. Tap the upload status on the completion screen or **Check upload** in the routine chooser.

To leave mid-workout, press BACK from the normal set screen. Reopening the app resumes your session. DOWN on that screen undoes the previous set. To abandon the session, press UP, choose **Discard workout**, and confirm with START.

## Install on a Forerunner 955

Hevy Bench is a personal sideload built with Garmin Connect IQ and Monkey C. Setup requires a USB data cable, Garmin Connect paired with your watch, and a **Hevy Pro** account with at least one saved routine. There are two files to install: the watch app (`.prg`) and your private Hevy settings (`.SET`).

### 1. Build the watch app

Install the Garmin Connect IQ SDK and the **Forerunner 955** device profile with SDK Manager. Generate a developer signing key using the Monkey C extension in VS Code, or use your existing key. The project has been built with SDK 8.4.1 for the `fr955` target. [Garmin setup and signing-key guide](https://developer.garmin.com/connect-iq/connect-iq-basics/getting-started/)

From the repository root on macOS, set these paths to your installed SDK directory and signing key. Compiling produces `bin/HEVYBNCH.prg`. Then start the simulator and load the app to configure it.

```sh
sdk="/path/to/connectiq-sdk"
key="/path/to/developer_key.der"
mkdir -p bin
"$sdk/bin/monkeyc" -f monkey.jungle -d fr955 -y "$key" -o bin/HEVYBNCH.prg -w -r
"$sdk/bin/connectiq"
# Run after the simulator window opens
"$sdk/bin/monkeydo" bin/HEVYBNCH.prg fr955
```

### 2. Connect your Hevy account

Generate a personal API key in Hevy’s web **Settings → Developer**. With HEVYBNCH loaded in the simulator, open the **App Settings Editor**, enter the key in **Hevy API key**, and save. The editor writes `HEVYBNCH.SET` under the simulator’s `GARMIN/APPS/SETTINGS` folder. On macOS, look in `$TMPDIR/com.garmin.connectiq/GARMIN/APPS/SETTINGS/`. Keep this file private because it contains your API key. [Hevy’s API key guide](https://help.hevyapp.com/hc/en-us/articles/44834585028375-How-to-Access-and-Use-the-Hevy-API)

### 3. Copy both files to the watch

Connect the 955 over USB. Open its internal storage with an MTP file manager and copy the files to these locations.

| File | Watch folder |
| --- | --- |
| `bin/HEVYBNCH.prg` | `GARMIN/Apps/` |
| `HEVYBNCH.SET` from the simulator | `GARMIN/Apps/SETTINGS/` |

Disconnect the watch, wait for the installation message, then press START from the watch face and select **Hevy Bench**. If the chooser says **API key needed**, check the settings filename and folder. If it reports a connection error, check that the paired phone has internet access and Garmin Connect can reach the watch.

## Current scope

The app targets the standard Forerunner 955 and supports sets prescribed in reps, seconds or metres. Distance is entered manually. Routines with empty exercises or sets that combine multiple quantity types are marked unsupported. The watch records strength sets and workout start and end times. Heart rate and Garmin activity recording are outside the current scope.

The next field check is to finish a workout offline, reopen the app after reconnecting, and verify that one complete entry appears in Hevy history.
