# Hevy Bench

Log Hevy routines on a Garmin Forerunner 955. Press **START** (upper right) to log a set. Rest starts automatically, and the final set uploads one private workout to Hevy. Offline workouts stay on the watch and retry while the app is open.

| Choose a routine | Log a set | Edit weight | Rest |
| --- | --- | --- | --- |
| ![Routine chooser](docs/screenshots/routines.png) | ![Dumbbell press set](docs/screenshots/set.png) | ![Weight editor in pounds](docs/screenshots/weight.png) | ![Rest countdown](docs/screenshots/rest.png) |

*Forerunner 955 simulator*

- **Edit:** Tap weight or reps, adjust with UP/DOWN, then press START to save. Switch between kg and lb in the weight editor.
- **Rest:** UP/DOWN adjust by 15 seconds. START skips rest. BACK undoes the last set.
- **Resume:** Press BACK from the set screen to leave. Reopen the app to continue.

## Install

You need a saved Hevy routine, a Hevy Pro API key, and a watch paired with Garmin Connect. Install the Connect IQ SDK and `fr955` device profile, then generate a developer signing key. [Garmin setup guide](https://developer.garmin.com/connect-iq/connect-iq-basics/getting-started/)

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
