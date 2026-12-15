---
title: "Nemotron Nano 9B v2"
model_id: "nemotron-nano-9b-v2"
short_description: "NVIDIA's efficient 9B hybrid architecture model with Mamba-2 and attention layers"
family: "NVIDIA Nemotron"
visual_family: "nvidia-nemotron"
visual_variant: "3.5"
icon: "⚡"
is_new: false
order: 2
type: "Text"
vision_capable: false
memory_requirements: "12GB RAM"
precision: "NVFP4"
parameters: "9B"
modalities: ["Text"]
input_modalities: ["text"]
output_modalities: ["text"]
tasks: ["text-generation"]
context_length: "128K"
license: "NVIDIA Open Model License"
model_size: "6GB"
hf_checkpoint: "nvidia/NVIDIA-Nemotron-Nano-9B-v2-NVFP4"
huggingface_url: "https://huggingface.co/nvidia/NVIDIA-Nemotron-Nano-9B-v2-NVFP4"
minimum_jetson: "Thor"
# Optional: gray tabs via matrix_modules_disabled. Per-engine allowlists: supported_inference_engines[].modules_supported (from minimum_jetson).
supported_inference_engines:
  - engine: "vLLM"
    type: "Container"
    modules_supported:
      - thor_t5000
      - thor_t4000
    serve_command_thor: |-
      sudo docker run -it --rm --pull always \
        --runtime=nvidia --network host \
        vllm/vllm-openai:latest \
        nvidia/NVIDIA-Nemotron-Nano-9B-v2-NVFP4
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
      trtedge serve nvidia/NVIDIA-Nemotron-Nano-9B-v2-NVFP4 --enable-auto-tool-choice
    serve_command_orin: >-
      trtedge serve nvidia/NVIDIA-Nemotron-Nano-9B-v2 --enable-auto-tool-choice

---

NVIDIA Nemotron Nano 9B v2 is a quantized large language model trained from scratch by NVIDIA, designed as a unified model for both reasoning and non-reasoning tasks. It generates a reasoning trace before concluding with a final response, with configurable reasoning via system prompt.

## Architecture

The model uses a hybrid architecture:
- 56 layers total: 27 Mamba layers, 25 MLP layers, 4 attention layers
- NVFP4 quantization with Mamba and MLP layers quantized
- Attention layers and Conv1d components kept in BF16 for accuracy
- Quantization-Aware Distillation (QAD) applied for accuracy recovery

## Inputs and Outputs

**Input:** Text

**Output:** Text

## Intended Use Cases

- **AI Agent Systems**: Autonomous agents with reasoning capabilities
- **Chatbots**: General purpose conversational AI
- **RAG Systems**: Retrieval-augmented generation applications
- **Instruction Following**: General instruction-following tasks
- **Code Generation**: Programming assistance in multiple languages

## Supported Languages

English, German, Spanish, French, Italian, Japanese, and coding languages.

*This model is ready for commercial use.*
