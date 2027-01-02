---
title: "Full-Duplex Omni Models on Jetson AGX Orin with DuplexRT"
description: "Serve Qwen2.5-Omni-3B and Qwen3-Omni-30B-A3B locally on Jetson AGX Orin with DuplexRT—bounded visual KV memory, 24 kHz streaming speech, and instant barge-in rollback."
category: "VLM"
section: "Vision Language Models"
order: 3
tags: ["vlm", "omni", "duplexrt", "qwen3-omni", "qwen2.5-omni", "jetson-orin", "full-duplex", "speech", "int4"]
authors:
  - name: "Wei Duan"
    github: "darthjaja6"
---

[DuplexRT](https://github.com/duplexrt-project/duplexrt) is an open-source real-time inference and serving engine for full-duplex omni models—taking continuous camera video, microphone audio, and text while streaming back text and 24 kHz voice (such as [Qwen2.5-Omni-3B](https://huggingface.co/Qwen/Qwen2.5-Omni-3B) and [Qwen3-Omni-30B-A3B-Instruct](https://huggingface.co/Qwen/Qwen3-Omni-30B-A3B-Instruct)). It pairs a C++/CUDA streaming runtime with an OpenAI-compatible HTTP/SSE server and Python API.

Standard LLM engines are designed around discrete, turn-by-turn prompts. Connect a live camera and microphone to a turn-based loop on edge hardware and three bottlenecks appear right away:

1. **Visual KV memory grows every second.** At 5 FPS, each 720p frame appends ~900 visual tokens to the KV cache (`+12.6 GB/min`), exhausting unified memory within minutes.
2. **Incoming frames stall ongoing speech.** Encoding a new frame blocks the GPU for seconds, freezing live audio or token output.
3. **Interruptions leave "ghost" context.** When a user interrupts mid-sentence, the GPU has already generated tokens ahead of the speaker. Without rewinding to what actually played, the model retains words the user never heard.

Below, we look at how DuplexRT solves these three bottlenecks, review measured performance on **Jetson AGX Orin 64GB**, and run both the **3B** and **30B** Qwen Omni models locally with stateful vision updates and mid-sentence `barge_in`.

---

## How DuplexRT Works

![Full-duplex omni serving pipeline](/code-samples/duplexrt-on-orin/fig1_architecture_overview.svg)

- **In-place 2D spatial-tile KV cache:** Live video mostly shows a static background with localized motion. Instead of appending every frame as new tokens, DuplexRT maps the camera view onto fixed spatial KV tiles, reusing unchanged tiles directly and overwriting only changed regions in place.
- **2 ms sliced execution:** Heavy vision and prefill passes are split into ~2 ms slices so urgent token decode and 50 Hz speech steps (20 ms audio frames) interleave between slices instead of stalling behind a full-frame pass.
- **Playback-synced rollback (`barge_in`):** The client tracks how many output chunks physically played (`played_steps`). On interruption, `barge_in` rewinds model state to that playback position in microseconds, discarding unplayed lookahead tokens without re-encoding history.
- **Hybrid 4-bit / 8-bit precision:** In sparse MoE models like `Qwen3-Omni-30B-A3B`, over 90% of weights sit in routed experts while under 5% sit in attention and output projections. Quantizing experts to 4-bit (`INT4`) and keeping dense projections in 8-bit (`INT8`) shrinks the 30B model from 65 GB to 21.3 GB (including its 24 kHz speech decoder) without losing visual Q&A accuracy.

---

## Performance on Jetson AGX Orin 64GB

Measured on Jetson AGX Orin 64GB (`JetPack 7.2.1`, `MAXN` power mode with `jetson_clocks` enabled; benchmark script: [`benchmarks/bench_vs_mainstream.py`](https://github.com/duplexrt-project/duplexrt/blob/main/benchmarks/bench_vs_mainstream.py)).

### 1. Comparison with Hugging Face PyTorch (`Qwen2.5-Omni-3B`)

On `Qwen2.5-Omni-3B`, both Hugging Face PyTorch (`SDPA`) and DuplexRT fit comfortably on Orin—making it a clean baseline for streaming memory and latency.

![Memory stability and starting footprint under live 720p video](/code-samples/duplexrt-on-orin/fig2_vram_and_kv_timeline.svg)

![Latency and streaming jitter vs. Hugging Face PyTorch](/code-samples/duplexrt-on-orin/fig3_latency_and_jitter.svg)

When a new 720p frame arrives mid-stream, DuplexRT cuts the output stall from 3.1 seconds down to `10.8 ms`. On an 8-scene geometric visual Q&A check, both DuplexRT `BF16` (`0.993` mean logit cosine vs. PyTorch) and `4-bit` match Hugging Face PyTorch on `8 / 8` first-token argmax predictions and `8 / 8` answers while holding visual KV growth at `0.00 MB/min`.

### 2. Running `Qwen3-Omni-30B-A3B` with Live 24 kHz Voice

`Qwen3-Omni-30B-A3B-Instruct` runs the full vision + 30B MoE + 24 kHz speech decoder (`Talker` + vocoder) inside a single process on Orin 64GB rather than splitting VLM and TTS across separate servers (`25.7 / 61.4 GiB` peak unified RAM including Linux). With localized scene motion (>95% static background), spatial tile reuse cuts consecutive 720p frame TTFT nearly in half (`1,884 ms` → `1,016 ms`), 24 kHz speech synthesizes faster than real time (`RTF = 0.976`), and `barge_in` rewinds both text and voice states together in `150 µs`.

![Qwen3-Omni-30B-A3B incremental frame reuse and real-time 24 kHz voice synthesis on Jetson AGX Orin 64GB](/code-samples/duplexrt-on-orin/fig4_orin_64gb_30b_profile.svg)

| Model (`4-bit`) | Single-Session GPU Memory | System Peak (`tegrastats`, incl. OS) | Text Decode | 24 kHz Speech | Target Orin Module |
| :--- | ---: | ---: | ---: | ---: | :--- |
| **`Qwen/Qwen2.5-Omni-3B`** | `4.85 GB` | `13.25 / 61.41 GiB` | `37.7 tok/s` (`26.5 ms/tok`) | Text only | Orin NX 16 GB, AGX Orin 32 / 64 GB |
| **`Qwen/Qwen3-Omni-30B-A3B-Instruct`** | `18.83 GB` *(+2.49 GB voice)* | **`25.66 / 61.41 GiB`** | `14.7 tok/s` (`68.0 ms/tok`) | **`RTF = 0.976`** | **AGX Orin 64 GB** |

---

## Running DuplexRT on Jetson AGX Orin

The steps below assume a **Jetson AGX Orin 64GB** running **JetPack 7.2.1 (`L4T R39.2`)** with Docker and NVIDIA Container Toolkit. Run them from an NVMe drive with ~25 GB free for `Qwen2.5-Omni-3B`, or ~95 GB free if adding the 30B model.

### Step 1: Build and Enter the Container

Clone DuplexRT, build the container (`TORCH_CUDA_ARCH_LIST="8.7"` targets Orin's GPU architecture and compiles in ~3 minutes), and start an interactive shell with local `cache/` and `results/` folders mounted:

```bash
mkdir -p duplexrt-orin/{cache,results}
cd duplexrt-orin

git clone https://github.com/duplexrt-project/duplexrt.git
docker build -f duplexrt/Dockerfile.jetson \
  --build-arg TORCH_CUDA_ARCH_LIST="8.7" \
  -t duplexrt-jetson:orin-jp7.2 duplexrt

docker run --rm -it --device nvidia.com/gpu=all --ipc=host \
  -p 8000:8000 \
  -v "$PWD/cache:/cache" \
  -v "$PWD/results:/results" \
  -e DUPLEXRT_CACHE_DIR=/cache/duplexrt \
  -e HF_HOME=/cache/huggingface \
  duplexrt-jetson:orin-jp7.2 bash
```

All commands in Steps 2–4 run directly inside this container shell (default working directory `/opt/duplexrt`), and downloaded weights persist in `duplexrt-orin/cache/`.

### Step 2: Run 3B and 30B Inference

The first run downloads the Hugging Face checkpoint into `/cache` (~11 GB for 3B, ~65 GB for 30B) and quantizes weights on load.

**`Qwen2.5-Omni-3B` (Vision + Text):** `--demo-image` generates a synthetic frame (a red square on the left and a blue circle on the right):

```bash
duplexrt run Qwen/Qwen2.5-Omni-3B \
  --backend cuda --quantization 4bit --demo-image --max-tokens 48 \
  --prompt "Describe the two colored shapes and their positions in one short sentence."
```

```text
A red square is to the left and a blue circle is to the right.
```

**`Qwen3-Omni-30B-A3B-Instruct` (Vision + Text + 24 kHz Voice):** On AGX Orin 64GB, pass `--speech-out` to save a 24 kHz WAV reply alongside text:

```bash
duplexrt run Qwen/Qwen3-Omni-30B-A3B-Instruct \
  --backend cuda --quantization 4bit --demo-image --max-tokens 36 \
  --speech-out /results/reply_30b.wav \
  --prompt "Greet the Jetson developer and name the objects in the image in one short sentence."
```

```text
Hello Jetson developer! The image contains a red square and a blue circle.
[DuplexRT] Saved 4.30s of 24 kHz speech to /results/reply_30b.wav | first audio 3061.9 ms
```

Play `duplexrt-orin/results/reply_30b.wav` on the host with `aplay` or copy it to your workstation. To pass your own media, replace `--demo-image` with `--image /results/frame.jpg` or `--audio /results/question.wav`.

### Step 3: Try Live Frame Updates and Mid-Sentence Barge-In

Single-turn CLI calls are handy for quick checks, while live camera and voice apps keep a persistent session open so frames update in place and users can interrupt mid-sentence.

![Playback-synced barge-in timeline](/code-samples/duplexrt-on-orin/fig5_barge_in_timeline.svg)

Run the bundled [`examples/streaming_barge_in.py`](https://github.com/duplexrt-project/duplexrt/blob/main/examples/streaming_barge_in.py) script from `/opt/duplexrt`. It streams a red-square frame, interrupts mid-generation as the square turns green, and redirects immediately to the updated frame:

```bash
python3 examples/streaming_barge_in.py \
  --model Qwen/Qwen2.5-Omni-3B \
  --precision int4
```

```text
[Turn 1] Confirmed 15 tokens -> 'The shape on the screen is a square, and the color is red.'
[Barge-In] Discarded 6 unacknowledged tokens -> rewound KV + recurrent state to confirmed_step=18 in 8.26 us
[Turn 2 Redirected] Confirmed 9 tokens -> 'The square on the screen is green now.'
```

### Step 4: Serve an OpenAI-Compatible Endpoint

Start the HTTP/SSE server inside the container:

```bash
duplexrt serve Qwen/Qwen2.5-Omni-3B \
  --backend cuda --quantization 4bit --host 0.0.0.0 --port 8000
```

Once ready (~12 s), open a second terminal on the host. Standard OpenAI `/v1/chat/completions` clients work out of the box; pass `session_id` to keep visual and dialogue state alive across turns:

```bash
# Turn 1: seed persistent session "cam-0"
curl -s http://localhost:8000/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{
    "model": "Qwen/Qwen2.5-Omni-3B",
    "session_id": "cam-0",
    "messages": [{"role": "user", "content": "Remember code ORIN64 and reply Ready."}],
    "max_tokens": 16
  }'

# Turn 2: follow up on the same session without resending Turn 1
curl -s http://localhost:8000/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{
    "model": "Qwen/Qwen2.5-Omni-3B",
    "session_id": "cam-0",
    "messages": [{"role": "user", "content": "Reply ONLY with the code from earlier."}],
    "max_tokens": 16
  }'
```

When a client is reading a `"stream": true` response on `"cam-0"`, trigger mid-turn rollback from another thread or terminal by posting the number of played chunks:

```bash
curl -s -X POST http://localhost:8000/v1/sessions/cam-0/barge_in \
  -H "Content-Type: application/json" \
  -d '{"played_steps": 3}'
# -> {"session_id": "cam-0", "confirmed_step": 17, "dropped_payloads": 0, "rollback_us": 4.45}
```

With the official `openai` Python SDK (`pip install openai`), initialize `OpenAI(base_url="http://localhost:8000/v1", api_key="EMPTY")` and pass `extra_body={"session_id": "cam-0"}` on `client.chat.completions.create(...)`.

---

## Adapting to Your Own Application

When wiring DuplexRT into a custom robot, camera agent, or voice assistant—through `duplexrt serve` or the Python `duplexrt.Engine` API—three settings cover most edge workloads:

- **Silent vision-action loops (`enable_talker=False`):** If your robot or UI agent only needs text or tool calls, disable the speech decoder (`Talker`) via `duplexrt.Engine(..., enable_talker=False)`, cutting 30B GPU memory from `21.32 GB` to `18.83 GB`.
- **Hardware audio playback tracking:** Increment `played_steps` inside your audio output callback (`ALSA` / `sounddevice`) rather than on HTTP chunk arrival so `barge_in` rewinds to the exact syllable heard on the speaker.
- **Resolution vs. latency (`--max-pixels`):** Pass a lower total pixel cap on `duplexrt run` or `duplexrt serve` (for example, `--max-pixels 262144`) for high-rate obstacle avoidance or gesture tracking, reducing prefill latency proportionally while keeping `0.00 MB/min` steady KV memory.

---

## Troubleshooting

| Symptom | Check / Resolution |
| :--- | :--- |
| **`unknown or invalid runtime` or GPU not detected** | Use `--device nvidia.com/gpu=all` on **JetPack 7.2**, or `--runtime nvidia` on **JetPack 6**. You can test GPU passthrough without downloading models via `duplexrt verify --backend cuda`. |
| **Higher latency than expected** | Check `MAXN` mode and locked clocks (`sudo nvpmodel -q`, `sudo jetson_clocks --show`) with no other active GPU jobs. |
| **Memory pressure when loading 30B** | Close desktop browsers or other LLM containers, store caches on NVMe rather than `/tmp`, and clear stale Linux file cache if needed (`sudo sysctl -w vm.drop_caches=3`). |

---

## References

- **DuplexRT:** [https://github.com/duplexrt-project/duplexrt](https://github.com/duplexrt-project/duplexrt)
- **Checkpoints:** [Qwen/Qwen2.5-Omni-3B](https://huggingface.co/Qwen/Qwen2.5-Omni-3B) · [Qwen/Qwen3-Omni-30B-A3B-Instruct](https://huggingface.co/Qwen/Qwen3-Omni-30B-A3B-Instruct)
