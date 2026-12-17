---
title: "ThorInfer"
description: "Native Blackwell SM110 FP8 & NVFP4 runtime (CuTe DSL + Triton Gluon) for OpenPI π0.5 VLA on Jetson AGX Thor — 19.0 ms (52.6 Hz) E2E in stock MAXN, 96.68% LIBERO closed-loop success, and 2.60 GiB prepacked weights."
author: "JL Zhan (VeryHappyBeaver)"
date: "2026-12-17"
origin: "community"
source: "GitHub"
link: "https://github.com/VeryHappyBeaver/ThorInfer"
image: "https://raw.githubusercontent.com/VeryHappyBeaver/ThorInfer/master/showcase/assets/brand/og_social_card.png"
jetson: ["Jetson Thor"]
tags: ["Physical AI", "Robotics", "VLA", "CUDA", "Triton", "Quantization"]
---

**ThorInfer** is an open-source (Apache-2.0) inference runtime for Physical Intelligence's **π0.5 (`pi05_libero`)** Vision-Language-Action model on **NVIDIA Jetson AGX Thor** (Blackwell SM110). Written entirely in Python with **CuTe DSL (`tcgen05`)** and **Triton Gluon** (no C++/CMake build step), it specializes fixed-shape, batch-1 VLA inference directly for Thor's 20-SM (`6+6+8` GPC) layout and 32 MiB L2 cache:

- **Native SM110 FP8 & NVFP4 kernels** — Keeps SigLIP Encode in FP8 for visual fidelity while running Prefill FFN and 10-step Denoise in W4A4 NVFP4, with zero register spills and no `cuBLAS`/`cuDNN` fallback.
- **Thor-tailored scheduling & fused replay** — Uses `16+4` SM dual-stream clusters on Prefill, cross-op L2 prefetch + PDL on Denoise (`−23.4%`), and a single zero-copy CUDA Graph across all `2,085` kernels.
- **Drop-in reproduction** — Ships prepacked `2.60 GiB` NVFP4 and `3.42 GiB` FP8 weights on Hugging Face with turnkey scripts for latency, 40-case BF16 cosine, and LIBERO closed-loop evaluation.

### Measured results (`pi05_libero`, Jetson AGX Thor, stock MAXN, 10-step Euler)

| Backend | `policy_e2e` | `model` | Rate (`e2e`) | vs NV TRT (matched prec.) | 40-Case Cosine | LIBERO Avg |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: |
| PyTorch BF16 (`eager`) | 243.5 ms | 239.3 ms | 4.1 Hz | — | 1.000000 | 96.85% *(OpenPI)* |
| NVIDIA TRT FP8 *([Jetson AI Lab](/tutorials/openpi_on_thor/#performance))* | 54.0 ms | 53.0 ms | 18.5 Hz | 1.00× | ≈ 0.9995 | — |
| NVIDIA TRT FP8+NVFP4 *([Jetson AI Lab](/tutorials/openpi_on_thor/#performance))* | 48.8 ms | 48.1 ms | 20.5 Hz | 1.00× | ≈ 0.99 | — |
| **ThorInfer FP8** | **27.9 ms** | **27.4 ms** | **35.9 Hz** | **1.94×** | **0.999957** | **96.08%** |
| **ThorInfer FP8+NVFP4** | **19.0 ms** | **18.3 ms** | **52.6 Hz** | **2.57×** | **0.999754** | **96.68%** |

Including localhost WebSocket IPC (`+0.56 ms`), ThorInfer FP8+NVFP4 runs at **19.7 ms (50.8 Hz)**. Table rows use LIBERO's 2 active cameras (`IMAGE_COUNT=2`); retaining the zero-padded 3rd slot (`IMAGE_COUNT=3`) gives `32.5 ms (30.8 Hz, 1.66×)` in FP8 and `23.6 ms (42.3 Hz, 2.07×)` in FP8+NVFP4.

### Resources

- [GitHub Repository](https://github.com/VeryHappyBeaver/ThorInfer) — source code, NCU/NSYS benchmarks, and LIBERO harness
- [Interactive Project Page](https://veryhappybeaver.github.io/ThorInfer/) — 50 Hz / 30 Hz race simulator, stage breakdown, and fidelity charts
- [Hugging Face Weights](https://huggingface.co/VeryHappyBeaver/ThorInfer-pi05-libero) — prepacked `2.60 GiB` NVFP4 and `3.42 GiB` FP8 checkpoints
