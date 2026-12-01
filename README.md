# Hevy Bench

I built Hevy Bench so I could leave my phone in my gym bag between sets. You plan your routine in Hevy as usual, then open it on your Garmin to log the workout.

## At the gym

Pick a routine on your watch. If the weight and reps look right, do the set and press **START** (top right). Your rest timer starts and you can see what’s next. After the last set, the watch sends the whole workout to Hevy as a private entry. If you finish offline, open the app once you’re connected and it’ll retry.

| Choose a routine | Log a set | Adjust the weight |
| --- | --- | --- |
| ![Push Day selected in the routine chooser](docs/screenshots/routines.png) | ![Bench Press at 60 kg for 8 reps](docs/screenshots/set.png) | ![Weight editor with 62.5 kg highlighted in blue and a button to switch to pounds](docs/screenshots/weight.png) |
| **Rest between sets** | **Open the workout menu** | **Review progress** |
| ![Rest timer at 1:30 before Cable Fly](docs/screenshots/rest.png) | ![Workout menu with View workout and Discard workout](docs/screenshots/menu.png) | ![Exercise overview with Bench Press done and Cable Fly on set 1 of 2](docs/screenshots/overview.png) |

*A sample workout on the Forerunner 955 simulator.*

- **Lifting a different weight?** Tap the weight, use UP or DOWN to adjust it, then press START to save. Reps work the same way. You can also switch between kg and lb while editing a weight.
- **Need more rest?** UP adds 15 seconds and DOWN takes 15 off. START skips the timer. If you logged a set by mistake, press BACK during rest to undo it.
- **Want to see the rest of the workout?** Press UP (middle left) from the set screen. The menu shows your progress under **View workout** and lets you discard the session. To pause and come back later, press BACK from the set screen. The app remembers your place.

## Prerequisites

- A **Forerunner 955 or 955 Solar** paired with Garmin Connect. Both use the same build. I’ve tested it on the standard 955.
- A **Hevy Pro** account with a saved routine and a personal API key. [How to get your Hevy key](https://help.hevyapp.com/hc/en-us/articles/44834585028375-How-to-Access-and-Use-the-Hevy-API)

## Install

For now, you build the app on your computer and copy it to the watch over USB.

1. Install the Connect IQ SDK and the `fr955` device profile. Generate a developer signing key and add the SDK tools to your PATH. [Garmin’s setup guide](https://developer.garmin.com/connect-iq/connect-iq-basics/getting-started/)
2. From the project folder, run these commands with the path to your signing key.

   ```sh
   mkdir -p bin
   monkeyc -f monkey.jungle -d fr955 -y /path/to/developer_key.der -o bin/HEVYBNCH.prg -r
   connectiq
   monkeydo bin/HEVYBNCH.prg fr955
   ```

3. In the simulator’s **App Settings Editor**, enter your Hevy API key and save. This creates `HEVYBNCH.SET` in the simulator’s `GARMIN/APPS/SETTINGS/` folder. Keep that file private.
4. Plug in the watch. Copy `bin/HEVYBNCH.prg` to `GARMIN/Apps/` and `HEVYBNCH.SET` to `GARMIN/Apps/SETTINGS/`. Unplug it, press START from the watch face, and choose **Hevy Bench**.
