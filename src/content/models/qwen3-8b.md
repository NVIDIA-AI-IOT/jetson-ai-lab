---
title: "Qwen3 8B"
model_id: "qwen3-8b"
short_description: "Alibaba's powerful 8 billion parameter instruction-tuned language model"
family: "Alibaba Qwen3"
visual_family: "qwen"
visual_variant: "3"
icon: "🔮"
is_new: false
order: 2
type: "Text"
vision_capable: false
memory_requirements: "8GB RAM"
precision: "W4A16"
parameters: "8B"
modalities: ["Text"]
input_modalities: ["text"]
output_modalities: ["text"]
tasks: ["text-generation"]
context_length: "128K"
license: "Apache 2.0"
model_size: "4.5GB"
hf_checkpoint: "RedHatAI/Qwen3-8B-quantized.w4a16"
huggingface_url: "https://huggingface.co/Qwen/Qwen3-8B"
minimum_jetson: "Orin NX"
# Optional: gray tabs via matrix_modules_disabled. Per-engine allowlists: supported_inference_engines[].modules_supported (from minimum_jetson).
supported_inference_engines:
  - engine: "vLLM"
    type: "Container"
    modules_supported:
      - thor_t5000
      - thor_t4000
      - orin_agx_64
      - orin_nx_16
    serve_command_orin: |-
      sudo docker run -it --rm --pull always \
        --runtime=nvidia --network host \
        ghcr.io/nvidia-ai-iot/vllm:latest-jetson-orin \
        vllm serve RedHatAI/Qwen3-8B-quantized.w4a16
    serve_command_thor: |-
      sudo docker run -it --rm --pull always \
        --runtime=nvidia --network host \
        vllm/vllm-openai:latest \
        RedHatAI/Qwen3-8B-quantized.w4a16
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
      trtedge serve nvidia/Qwen3-8B-NVFP4 --enable-auto-tool-choice --speculative-config '{"method":"dflash","model":"RedHatAI/Qwen3-8B-speculator.dflash2"}'
    serve_command_orin: >-
      trtedge serve RedHatAI/Qwen3-8B-quantized.w4a16 --enable-auto-tool-choice --speculative-config '{"method":"dflash","model":"RedHatAI/Qwen3-8B-speculator.dflash2"}'

---

Qwen3 8B is a more powerful variant in Alibaba Cloud's latest generation of large language models. With 8 billion parameters, it offers enhanced capabilities while remaining deployable on edge devices.

## Inputs and Outputs

**Input:** Text

**Output:** Text

## Intended Use Cases

- **Reasoning**: Advanced logical and analytical reasoning tasks
- **Function Calling**: Native support for tool use and function calling
- **Subject Matter Experts**: Fine-tuning for domain-specific expertise
- **Multilingual Instruction Following**: Following instructions across 100+ languages
- **Translation**: High-quality translation between supported languages
