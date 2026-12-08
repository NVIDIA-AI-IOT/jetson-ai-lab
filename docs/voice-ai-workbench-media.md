# Voice AI Workbench tutorial media

The tutorial at `/tutorials/voice-ai-workbench/` accompanies the released
Voice AI Workbench 0.2.0 application. Its interactive diagrams are schematic,
not benchmark measurements.

## Walkthroughs

- `public/images/tutorials/voice-ai-workbench/first-conversation.webm`:
  approximately 47 seconds of the actual 0.2.0 browser UI, including the
  development certificate warning, browser permissions, preset and device
  selection, service checks, conversation, and interruption. Both audio
  channels are synthetic: prerecorded Magpie user speech enters the browser
  microphone path, and live Gemma/Kokoro replies play through the application.
  No personal microphone recording is included. English captions are provided
  in `first-conversation.en.vtt`. The recording uses a local demo address;
  readers use their own Jetson address.
- `public/images/tutorials/multi-modal-ai-studio/latency-controls.webm`:
  approximately 8 seconds showing the silence-duration and early-TTS controls.
  This is a silent settings walkthrough, not a measured before/after result.
- `public/images/tutorials/multi-modal-ai-studio/character-prompt.webm`:
  approximately 12 seconds showing system-prompt editing and saving a named
  preset. This is a silent settings walkthrough, not a character audio demo.

PNG posters and settings screenshots accompany these videos. Existing media
URLs under `multi-modal-ai-studio/` are retained independently of the tutorial
page rename.

## Illustrations

The laptop and robot-dog illustrations were generated for this tutorial. The
robot is conceptual; it is not a tested robot platform or a claim that every
model runs on Orin Nano. The separate developer-kit illustration reuses the
existing site asset `public/images/hero/isometric_jon-devkit.png`.

Microphone/speaker icons and green/purple audio paths are SVG overlays. They
appear on hover, keyboard focus, or touch activation. The diagrams explain
browser audio versus Jetson-local audio; inference stays on Jetson in both
cases.

## Downloadable preset

`public/code-samples/voice-ai-workbench/workshop-assistant.yaml` is a tutorial
download, not a preset bundled in the 0.2.0 wheel. Its camera-bracket task card
is fictional and supplied in the system prompt; no manual retrieval or
physical robot control is demonstrated.
