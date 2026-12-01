# Hevy Bench

Create your routines in Hevy. At the gym, choose a saved routine on your watch and follow it set by set. Press **START** (upper right) to log a set. Rest starts automatically, and the final set uploads one private workout to Hevy. Offline workouts stay on the watch and retry while the app is open.

| Choose a routine | Log a set | Adjust the weight |
| --- | --- | --- |
| ![Push Day selected in the routine chooser](docs/screenshots/routines.png) | ![Bench Press at 60 kg for 8 reps](docs/screenshots/set.png) | ![Weight editor with 62.5 kg highlighted in blue and a button to switch to pounds](docs/screenshots/weight.png) |
| **Rest between sets** | **Open the workout menu** | **Review progress** |
| ![Rest timer at 1:30 before Cable Fly](docs/screenshots/rest.png) | ![Workout menu with View workout and Discard workout](docs/screenshots/menu.png) | ![Exercise overview with Bench Press done and Cable Fly on set 1 of 2](docs/screenshots/overview.png) |

*Sample routine in the Garmin Forerunner 955 simulator.*

- **Edit:** Tap weight or reps, adjust with UP/DOWN, then press START to save. Switch between kg and lb in the weight editor.
- **Rest:** UP/DOWN adjust by 15 seconds. START skips rest. BACK undoes the last set.
- **Workout menu:** Press UP from the set screen to review exercise targets and progress, or discard with confirmation. BACK returns one screen.
- **Resume:** Press BACK from the set screen to leave. Reopen the app to continue.

## Prerequisites

- **Garmin Forerunner 955 or 955 Solar only**, paired with Garmin Connect. Both use the same build. Tested on the standard 955.
- **Hevy Pro** with a personal API key and at least one saved routine.

## Install

Install the Connect IQ SDK and `fr955` device profile, then generate a developer signing key. [Garmin setup guide](https://developer.garmin.com/connect-iq/connect-iq-basics/getting-started/)

With the SDK tools on your PATH, run from the repository root:

```sh
mkdir -p bin
monkeyc -f monkey.jungle -d fr955 -y /path/to/developer_key.der -o bin/HEVYBNCH.prg -r
connectiq
monkeydo bin/HEVYBNCH.prg fr955
```

1. In the simulator’s **App Settings Editor**, enter your Hevy API key and save. [Get a Hevy API key](https://help.hevyapp.com/hc/en-us/articles/44834585028375-How-to-Access-and-Use-the-Hevy-API)
2. Over USB, copy `bin/HEVYBNCH.prg` to `GARMIN/Apps/`. Copy the simulator’s `GARMIN/APPS/SETTINGS/HEVYBNCH.SET` to the same settings folder on the watch. Keep this file private.
3. Disconnect, press START from the watch face, and open **Hevy Bench**.
