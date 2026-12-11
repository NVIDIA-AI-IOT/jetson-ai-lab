---
title: "AX Engine SGLang on Jetson Thor"
description: "Open-source speculative decoding add-on for SGLang 1.0.0. With Qwen3.8-27B NVFP4 at eight clients, recurrent-state replay measured 139.96 aggregate output tok/s versus 114.76 for stock DFlash2."
author: "DefAI Digital"
date: "2026-12-10"
origin: "community"
source: "GitHub"
link: "https://github.com/defai-digital/ax-engine-sglang"
image: "/images/projects/ax-engine-sglang-jetson-thor.jpg"
jetson: ["Jetson Thor"]
tags: ["LLM", "Inference", "CUDA"]
---

AX Engine loads into SGLang as a plugin and adds model-specific speculative decoding paths. SGLang continues to handle scheduling and the OpenAI-compatible serving API. On Jetson Thor, the add-on can replay recurrent state after draft verification or evaluate candidates in a 32-node verification tree.

The [published Jetson Thor benchmark](https://github.com/defai-digital/ax-engine-sglang/blob/main/results/sglang_v1_stock_vs_ax_thor_2026-12-10/REPORT.md) compared stock SGLang and AX Engine 1.0.0 with the same Qwen3.8-27B NVFP4 target and DFlash2 drafter. Each request used greedy decoding and generated 128 output tokens. At eight clients, stock DFlash2 block 8 measured 114.76 aggregate output tokens per second, AX replay at block 8 measured 139.96, and the AX 32-node tree measured 150.51 with draft block 16. Replay matched stock block 8 exactly on 18 of 20 repeated-prompt requests. The tree matched stock block 16 on 2 of 20. The report documents the launch conditions, p95 latency, and per-pass measurements.

![Jetson Thor throughput for stock SGLang autoregressive and DFlash2 configurations, AX replay, and AX tree verification at one, two, four, and eight clients.](/images/projects/ax-engine-sglang-jetson-thor.jpg)

The [project repository](https://github.com/defai-digital/ax-engine-sglang) provides the source, installation guide, and benchmark data. The [Jetson forum thread](https://forums.developer.nvidia.com/t/jetson-agx-thor-project-batch-size-aware-dflash2-verification-in-sglang/390968/2) is open for feedback and independent reruns.
