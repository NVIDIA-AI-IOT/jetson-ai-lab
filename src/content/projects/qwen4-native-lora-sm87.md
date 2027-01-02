---
title: "Native LoRA CUDA Optimization on Jetson AGX Orin"
description: "Native fused CUDA LoRA delta kernels for quantized Qwen4 MoE inference on SM87, with published source, matched-task benchmarks, and documented reproduction limits."
author: "TideBreaker34"
date: "2026-12-30"
origin: "community"
source: "GitHub"
link: "https://github.com/TideBreaker34/Qwen4-Native-LoRA-SM87"
featured: false
jetson: ["Jetson AGX Orin"]
tags: ["CUDA", "LLM Inference", "LoRA", "Model Optimization", "Edge AI"]
---

This community developer tool implements native fused Q/K/V LoRA delta operations and parallel CUDA execution for SM87. It is an MIT-licensed inference-runtime derivative of [skipauthenticate/torch](https://github.com/skipauthenticate/torch), rather than a newly trained or merged model. Developers can study the kernel implementation, examine the reference tests, and adapt the approach to compatible quantized models.

The author evaluated Qwen4-35B-A3B in UD-Q6_K_XL GGUF with an FP16 LoRA adapter on a NVIDIA Jetson AGX Orin 64 GB in 50 W power mode. The matched evaluation included five deterministic tasks, two runs per task for each of three configurations:

| Configuration | Correctness | Mean task wall time | Overhead vs. adapter off |
| --- | ---: | ---: | ---: |
| Adapter off | 10/10 | 1.332 s | — |
| Native LoRA V3 | 10/10 | 1.449 s | 8.78% |
| Native LoRA V4 | 10/10 | 1.371 s | 2.93% |

The author measured approximately 66.6% lower adapter-related task wall-time overhead with V4 relative to V3. These timings are for the tested task battery, not a raw decode throughput comparison. The host's retained package history establishes Jetson Linux 36.5.0 and CUDA 12.6 packages (NVCC and CUDART 12.6.68) installed before the evaluation, with no recorded changes to these packages through the run. The BSP corresponds to [JetPack 6.2.2](https://developer.nvidia.com/embedded/jetpack-sdk-622). This environment description is reconstructed from package records; the original run log does not capture the active compiler path or exact linked toolkit. The public source candidate has not been independently re-benchmarked, and exact binary parity to the evaluated runtime is not claimed. The reported focused server suite had 53 passes and two unresolved chat-template failures. No claim is made for other Jetson platforms or full configured 262,144-token context; the validated prompt length was 24,065 tokens.

- [Source, reproduction instructions, and license information](https://github.com/TideBreaker34/Qwen4-Native-LoRA-SM87)
- [Matched-task benchmark methodology](https://github.com/TideBreaker34/Qwen4-Native-LoRA-SM87/blob/main/BENCHMARK.md)
- [Published raw benchmark data](https://github.com/TideBreaker34/Qwen4-Native-LoRA-SM87/blob/main/benchmark.json)
- [Hugging Face release and separately attributed FP16 adapter](https://huggingface.co/TideBreaker34/Qwen4-Native-LoRA-SM87)

The runtime source is distributed under MIT. The bundled unchanged adapter is separately attributed and licensed under Apache-2.0; compatible base weights must be obtained separately under their own license. No commercial license or paid feature is required by the linked runtime source.
