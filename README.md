# Clone Sign

Cross your index + middle fingers of both hands in front of the webcam and — *poof* — copies of you appear around you, in a cloud of smoke. Runs entirely in the browser; nothing is uploaded.

## Run it

The camera only works from `localhost` or HTTPS, so serve the folder:

```bash
python3 -m http.server 8765
```

Then open <http://localhost:8765> in Chrome and click **Start camera**.

## How to use

| Key | What it does |
|---|---|
| hand sign / `Space` | summon or dismiss clones |
| `M` | record a 5 s move — clones replay it on their own |
| `1` `2` `4` `6` | number of clones (`1` = Stand-in: a clone sits exactly where you are) |
| `E` | echo: clones lag further behind you |
| `T` | edge tightness (Tight / Normal / Soft) |
| `S` | GPU edge snapping on/off |
| `H` | show the hand tracking |
| `R` | record a video (with sound) |
| `U` | hide all controls (clean output for OBS) |

**HD** toggles the more accurate body-cutout model — turn it off if the frame time (shown with `H`) goes above ~33 ms.

## Use it as a camera in Teams / Zoom / Meet

1. Run `./start-clone-window.sh` (macOS) — opens the page in its own Chrome window that keeps rendering when covered.
2. In OBS: add a **Window Capture** of that window (crop the title bar with a Crop/Pad filter), then **Start Virtual Camera**.
3. In your meeting app, pick **OBS Virtual Camera**.
4. In the Clone Sign window, pick your real webcam (the page skips virtual cameras so it doesn't film itself), press `U`.

Don't minimize the Clone Sign window — macOS stops capturing minimized windows.

## Built with

[MediaPipe Tasks Vision](https://ai.google.dev/edge/mediapipe) (hand landmarks + selfie segmentation, loaded from a CDN), WebGL2 for edge refinement, Web Audio for the poof sound. Single file, no build step.
