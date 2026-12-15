---
title: "Qwen3 VL 4B"
model_id: "qwen3-vl-4b"
short_description: "Alibaba's 4 billion parameter vision-language model for multimodal understanding"
family: "Alibaba Qwen3"
visual_family: "qwen"
visual_variant: "3"
icon: "🔮"
is_new: false
order: 5
type: "Multimodal"
vision_capable: true
memory_requirements: "6GB RAM"
precision: "AWQ 4-bit"
parameters: "4B"
modalities: ["Text", "Image", "Video"]
input_modalities: ["text", "image", "video"]
output_modalities: ["text"]
tasks: ["text-generation"]
context_length: "256K"
license: "Apache 2.0"
model_size: "3GB"
hf_checkpoint: "cpatonn/Qwen3-VL-4B-Instruct-AWQ-4bit"
minimum_jetson: "Orin Nano"
# Optional: gray tabs via matrix_modules_disabled. Per-engine allowlists: supported_inference_engines[].modules_supported (from minimum_jetson).
supported_inference_engines:
  - engine: "vLLM"
    type: "Container"
    modules_supported:
      - thor_t5000
      - thor_t4000
      - orin_agx_64
      - orin_nx_16
      - orin_nano_8
    serve_command_orin: |-
      sudo docker run -it --rm --pull always \
        --runtime=nvidia --network host \
        ghcr.io/nvidia-ai-iot/vllm:latest-jetson-orin \
        vllm serve cpatonn/Qwen3-VL-4B-Instruct-AWQ-4bit
    serve_command_thor: |-
      sudo docker run -it --rm --pull always \
        --runtime=nvidia --network host \
        vllm/vllm-openai:latest \
        cpatonn/Qwen3-VL-4B-Instruct-AWQ-4bit
  - engine: "TensorRT Edge-LLM"
    type: "Python Wheel"
    modules_supported:
      - thor_t5000
      - orin_agx_64
    install_command: |-
      python3 -m venv --system-site-packages .venv-edgellm
      source .venv-edgellm/bin/activate
      python -m pip install --upgrade pip
      python -m pip install "tensorrt-edgellm[runtime]==0.12.1"
    serve_command_thor: >-
      trtedge serve Qwen/Qwen3-VL-4B-Instruct
    serve_command_orin: >-
      trtedge serve Qwen/Qwen3-VL-4B-Instruct

---

Meet Qwen3-VL — the most powerful vision-language model in the Qwen series to date.

This generation delivers comprehensive upgrades across the board: superior text understanding & generation, deeper visual perception & reasoning, extended context length, enhanced spatial and video dynamics comprehension, and stronger agent interaction capabilities.

Available in Dense and MoE architectures that scale from edge to cloud, with Instruct and reasoning-enhanced Thinking editions for flexible, on-demand deployment.

## Key Enhancements

- **Visual Agent**: Operates PC/mobile GUIs—recognizes elements, understands functions, invokes tools, completes tasks.
- **Visual Coding Boost**: Generates Draw.io/HTML/CSS/JS from images/videos.
- **Advanced Spatial Perception**: Judges object positions, viewpoints, and occlusions; provides stronger 2D grounding and enables 3D grounding for spatial reasoning and embodied AI.
- **Long Context & Video Understanding**: Native 256K context, expandable to 1M; handles books and hours-long video with full recall and second-level indexing.
- **Enhanced Multimodal Reasoning**: Excels in STEM/Math—causal analysis and logical, evidence-based answers.
- **Upgraded Visual Recognition**: Broader, higher-quality pretraining is able to "recognize everything"—celebrities, anime, products, landmarks, flora/fauna, etc.
- **Expanded OCR**: Supports 32 languages (up from 19); robust in low light, blur, and tilt; better with rare/ancient characters and jargon; improved long-document structure parsing.
- **Text Understanding on par with pure LLMs**: Seamless text–vision fusion for lossless, unified comprehension.

*Referenced from the [Qwen3-VL model card](https://huggingface.co/Qwen/Qwen3-VL-4B-Instruct).*
