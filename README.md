# ATR — Audio Transcription Recorder

A macOS menu bar app that detects calls (Zoom, Teams, Slack, FaceTime,
Google Meet in the browser), asks whether you want to record them, and
generates a plain-text transcript fully locally (nothing is sent over the
internet) using [whisper.cpp](https://github.com/ggml-org/whisper.cpp).

## How it works

1. Lives in the menu bar (microphone icon), with no window and no Dock icon.
2. Detects when you open/activate Zoom, Teams, Slack or FaceTime, or when you
   have an active `meet.google.com` tab in Chrome or Safari.
3. Shows a popup: "Record this call?".
4. If you accept, it records your microphone and (if enabled) the system
   audio (the other person's voice) via ScreenCaptureKit.
5. When the call ends (or you click "Stop and transcribe" in the menu), it
   mixes both tracks, runs them through Whisper locally, and saves a `.txt`
   file in the folder you configured (`YYYY-MM-DD_HH-mm_AppName.txt`).

All processing (recording, mixing, transcription) happens on your Mac.
Nothing is uploaded anywhere.

## Requirements

- macOS 13 or later.
- [Homebrew](https://brew.sh) with `whisper-cpp` installed:
  ```bash
  brew install whisper-cpp
  ```
- A downloaded Whisper model:
  ```bash
  mkdir -p ~/Library/Application\ Support/ATR/models
  curl -L -o ~/Library/Application\ Support/ATR/models/ggml-base.bin \
    https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.bin
  ```
  Larger models (`ggml-small.bin`, `ggml-medium.bin`) are more accurate but
  slower; change the path in Settings if you use a different one.

## Build and run

```bash
./build_app.sh   # builds and packages ATR.app
open ATR.app
```

## macOS permissions (requested the first time)

- **Microphone**: to record your voice.
- **Screen & System Audio Recording** (System Settings → Privacy & Security
  → Screen Recording): to capture the other person's audio during the call.
  If you don't grant it, the app still records your microphone only.
- **Automation / Apple Events**: so it can ask Chrome or Safari whether you
  have a Google Meet tab open.
- **Notifications**: to let you know when a transcript is ready.

If you change the Screen Recording permission and system-audio capture
stops working, fully quit the app and reopen it (macOS sometimes needs a
relaunch to apply the change).

## Launch at login

Already added as a Login Item. To manage it manually: System Settings →
General → Login Items → look for `ATR`.

## In-app settings

From the status bar menu → "Settings…":
- Folder where transcripts are saved.
- Transcription language (auto, Spanish, English).
- Enable/disable system audio capture.
- Which apps to watch for call detection.

## Known limitations

- Google Meet detection relies on being able to ask, via AppleScript, for
  the active tab URL in Chrome/Safari; if you use another browser it won't
  be detected (you can still record manually with "Record now" in the menu).
- No diarization (it doesn't tell who said what), it only transcribes the
  mixed audio.
- whisper-cli runs with the `base` model: a good accuracy/speed balance.
  For higher accuracy, download `ggml-small.bin` or `ggml-medium.bin` and
  update the path in Settings.
- This is an app without an Apple Developer signature (signed ad-hoc
  locally), so it only runs on the Mac where you build it; it isn't meant
  to be distributed as a binary to other people.

## Diagnostic modes

```bash
./ATR.app/Contents/MacOS/ATR --test-record   # records 3s from the mic and transcribes it
./ATR.app/Contents/MacOS/ATR --test-system    # tests mic + system audio capture
```

## Project structure

```
Sources/ATR/            # Swift source code
Package.swift           # Swift package definition
build_app.sh            # builds and packages ATR.app
```
