---
title: "Torch: a fast, exact LLM engine for Jetson AGX Orin"
description: "An open-source CUDA inference engine built for the Jetson AGX Orin 64 GB: Qwen4-35B-A3B with up to 262K tokens of context at 62 tokens/s on code, exact speculative decoding, image input and an OpenAI-compatible server."
author: "The Torch contributors"
date: "2026-12-07"
source: "GitHub"
link: "https://github.com/skipauthenticate/torch"
image: "https://raw.githubusercontent.com/skipauthenticate/torch/main/docs/images/social-preview.png"
jetson: ["Jetson AGX Orin"]
tags: ["LLM", "Inference", "Qwen", "Speculative Decoding", "OpenAI API", "CUDA"]
---

Torch is an MIT-licensed LLM inference engine written for one board, the Jetson AGX Orin 64 GB. Every CUDA kernel and default is tuned for it. It runs Qwen4-35B-A3B and Qwen3.8-Flash-Next, mixture-of-experts models, with up to 262,144 tokens of context (all of Qwen3.8-Flash-Next's window; Qwen4-35B-A3B's native window is 1M), reads images with Qwen4-35B-A3B, and serves an OpenAI-compatible chat API with tool calls and streaming, offline.

The output is exactly what the GGUF model file computes. Speculative decoding drafts with the model's own multi-token-prediction layer and changes the speed, never the tokens: the same seed gives the same tokens with it on or off.

### Measured on a Jetson AGX Orin 64 GB

| Qwen4-35B-A3B UD-Q6_K_XL, 262,144-token context | Code review | Prose | Repetition | Prompt |
|---|---:|---:|---:|---:|
| Torch 0.8.5, tokens/s | 62.4 | 61.4 | 123.5 | 733 |

4,096-token prompts and 256-token greedy answers, each the median of three requests; the prompt figure was measured with Torch 0.8.4. An answer that copies a passage of its prompt, such as an agent writing back a file it read, runs faster: 277 tokens/s through the server. Method and all measurements: [benchmarking](https://github.com/skipauthenticate/torch/blob/main/docs/benchmarking.md), [performance](https://github.com/skipauthenticate/torch/blob/main/docs/performance.md).

### Try it

Tested on JetPack 7.2.1 (L4T R39) with CUDA 13.2. On the Orin, as your own user (no sudo):

```bash
git clone https://github.com/skipauthenticate/torch.git && cd torch
scripts/install.sh --quant Qwen4-UD-Q6_K_XL
~/.local/bin/torch-server --context 262144
```

The installer checks the system, builds Torch, downloads and verifies the model files (55.1 GB) and runs a smoke test. The server listens on `http://127.0.0.1:8080/v1`.
