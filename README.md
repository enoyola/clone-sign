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

## How it works

**In short:** One AI model works out which pixels of the camera image are you, and cuts you out of the background. A second one tracks your fingers. When it sees your fingers crossed in the sign, the app pastes copies of your cut-out around the screen in a puff of smoke. Each copy shows you from a few frames earlier, so they follow your movements a moment later, or replays a move you recorded so it acts on its own.

The details, for developers:

Everything is in `index.html`: plain HTML, CSS and JavaScript (ES modules), no framework and no build step. The machine-learning models come from Google's [MediaPipe Tasks Vision](https://ai.google.dev/edge/mediapipe) (`@mediapipe/tasks-vision` 0.10.14, loaded from a CDN). They run locally in the browser on WebAssembly, using the GPU when available, so no video leaves the computer.

```mermaid
flowchart LR
  cam[Webcam 1080p] --> seg[Segmenter<br/>who is the person?]
  cam --> hands[Hand landmarker<br/>21 points per hand]
  seg --> mask[Mask cleanup<br/>downsample · smooth · threshold]
  mask --> snap[WebGL2 edge snapping]
  cam --> snap
  snap --> cut[Cut-out of you]
  cut --> ring[Ring buffer<br/>recent frames]
  cut --> moves[Recorded moves]
  hands --> sign[Sign detector] --> clones[Summon / dismiss]
  ring --> draw[Compositor]
  moves --> draw
  clones --> draw
  draw --> out[Canvas → screen / recording / OBS]
```

Each camera frame goes through `processFrame()`, and `loop()` (driven by `requestAnimationFrame`) draws the result.

### 1. Cutting you out of the background

- **Segmentation.** MediaPipe's `ImageSegmenter` returns a confidence mask: for every pixel, how likely it is to be a person. **HD** uses `selfie_multiclass_256x256` (its channel 0 is "background", so person = 1 − background). **Fast** uses `selfie_segmenter`. The frame is fed at 640 px wide because the model works at 256 px internally anyway.
- **Mask cleanup.** The model's blocky 256 px output is box-averaged down to a 320 px-wide grid (`MASK_W`), blended with the previous frame (`0.3 × old + 0.7 × new`) to stop flicker, then pushed through a `smoothstep` between two thresholds. The **Edge** setting (`EDGES`) chooses the thresholds: Tight cuts deeper into the soft border, Soft keeps more of it. The same pass also computes your bounding box and centre, which the clones and smoke use.
- **Edge snapping (WebGL2).** Scaling a 320 px mask up to 1080p gives blurry edges, so a fragment shader (`initGL()` / `snapCut()`) does a **joint bilateral upsample**. Each output pixel looks at the 6×6 nearby mask cells and weights each one by distance and by how similar its colour in the camera image is to the pixel's own colour. A blurred copy of the video (from mipmaps) supplies those colours. The result is that the mask edge snaps to the real colour edge of your hair or shoulder. Without WebGL2, `cpuCut()` falls back to a smooth canvas upscale and applies the mask twice (alpha²) to pull the soft rim inward.
- The image is mirrored once at input, like a selfie camera, so everything after that point works in screen coordinates.

### 2. Detecting the hand sign

`HandLandmarker` tracks up to 2 hands and returns 21 landmarks each. `analyzeHand()` / `analyzeSign()` then check three conditions with plain geometry:

1. **Fingers.** A finger counts as extended if its tip is more than 1.08× as far from the wrist as its middle joint. One hand must show index + middle with the ring and pinky down. The other hand, often half hidden behind the first, only needs its index visible.
2. **Crossing.** The index and middle finger segments of the two hands must intersect or come within 0.35 × palm size of each other, or the finger midpoints must be within 1.2 × palm size.
3. **Angle.** The two hands' finger directions must be at least 35° apart. That's a cross, not two parallel hands.

To make it robust, the sign must be held for 0.4 s while a charge ring fills. Tracking dropouts shorter than 0.35 s are ignored, and you must release the sign before it can fire again. The `H` key shows the landmarks and a live checklist of the three conditions.

### 3. The clones

- **Mirror mode.** Every cut-out frame goes into a ring buffer of full-resolution canvases (10 frames, or 38 with Echo). Each clone slot draws an older frame (3, 6 or 9 frames back, ×4 with Echo), so the clones copy you with a delay that grows toward the outer slots. Slots are defined in `SLOTS` (horizontal offset, scale, delay), and back rows are drawn first.
- **Recorded moves (`M`).** After a 3-2-1 countdown, the cut-out is cropped to your bounding box and saved at 60% scale, 20 fps, for up to 5 s (`captureMoveFrame()`). Clones in **Act** mode play a move back ping-pong (forward then backward, so the loop never jumps), each from a random start offset and at 0.85–1.15× speed so they don't move in sync. **Mix** mode mixes acting clones with mirroring ones.
- **Stand-in (`1`).** A single clone placed exactly where you are, playing your latest move on a loop. You can walk out of frame and "you" stay in the chair.
- **Pop-in.** Clones appear in a staggered order with an overshoot ease (`easeOutBack`) and a smoke puff.

### 4. Smoke, sound and recording

- **Smoke.** It's a simple particle system: each puff spawns 34 soft radial-gradient sprites that expand, slow down from drag, drift upward and fade.
- **Sound.** The "poof" is synthesized with Web Audio: white noise through a sweeping low-pass filter, plus a low sine "thump" for the big puff. There are no audio files.
- **Recording (`R`).** `MediaRecorder` records `canvas.captureStream(30)` at 16 Mbps, plus the poof audio routed through a `MediaStreamDestination`. Countdown beeps go to the speakers only, so they don't end up in the video.

### 5. Camera handling

The app asks for 1920×1080 at 30 fps. It skips virtual cameras (OBS, NDI, Syphon, mmhmm …) by label, so it doesn't film its own output and create an infinite mirror. It remembers the camera you picked in `localStorage`.

### Code map

| Section in `index.html` | Key functions |
|---|---|
| Setup | `init()`, `openCamera()`, `attachStream()`, `switchCamera()` |
| Segmentation & cut-out | `loadSegmenter()`, `processFrame()`, `initGL()`, `snapCut()`, `cpuCut()` |
| Gesture | `analyzeHand()`, `analyzeSign()`, `segDist()` |
| Clones | `summon()`, `dismiss()`, `setCount()`, `cloneVis()`, `drawClone()` |
| Recorded moves | `toggleMove()`, `captureMoveFrame()`, `takeFrame()`, `finishMove()` |
| Effects | `puff()`, `stepParts()`, `drawParts()`, `poof()`, `beep()` |
| Main loop & UI | `loop()`, `updateHud()`, `toggleRec()`, `toggleUi()` |

Tunable constants (thresholds, timings, clone slots) are grouped at the top of the script.
