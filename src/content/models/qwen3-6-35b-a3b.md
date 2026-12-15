---
title: "Qwen3.6 35B-A3B (MoE)"
model_id: "qwen3-6-35b-a3b"
short_description: "Alibaba's latest Mixture-of-Experts model with 35B total / 3B active parameters, featuring native tool calling and MTP speculative decoding"
family: "Alibaba Qwen3.6"
visual_family: "qwen"
visual_variant: "3.6"
icon: "🔮"
is_new: false
order: 1
type: "Multimodal"
vision_capable: true
modalities: ["Text", "Image", "Video"]
input_modalities: ["text", "image", "video"]
output_modalities: ["text"]
tasks: ["text-generation"]
memory_requirements: "20GB RAM"
precision: "NVFP4 / AWQ-4bit"
model_size: "24GB"
hf_checkpoint: "Qwen/Qwen3.6-35B-A3B"
huggingface_url: "https://huggingface.co/Qwen/Qwen3.6-35B-A3B"
minimum_jetson: "Orin AGX"
supported_inference_engines:
  - engine: "vLLM"
    type: "Container"
    modules_supported:
      - thor_t5000
      - thor_t4000
      - orin_agx_64
    serve_command_orin: >-
      sudo docker run -it --rm --pull always --runtime=nvidia --network host -v ~/.cache/huggingface:/root/.cache/huggingface -v ~/.cache/vllm:/root/.cache/vllm vllm/vllm-openai:latest cyankiwi/Qwen3.6-35B-A3B-AWQ-4bit --max-model-len 8192 --gpu-memory-utilization 0.7 --reasoning-parser qwen3 --enable-auto-tool-choice --tool-call-parser qwen3_coder --speculative-config '{"method":"mtp","num_speculative_tokens":3}'
    serve_command_thor: >-
      sudo docker run -it --rm --pull always --runtime=nvidia --network host -v ~/.cache/huggingface:/root/.cache/huggingface -v ~/.cache/vllm:/root/.cache/vllm vllm/vllm-openai:latest nvidia/Qwen3.6-35B-A3B-NVFP4 --max-model-len 8192 --gpu-memory-utilization 0.7 --reasoning-parser qwen3 --enable-auto-tool-choice --tool-call-parser qwen3_xml --speculative-config '{"method":"mtp","num_speculative_tokens":3,"moe_backend":"triton"}'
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
      trtedge serve nvidia/Qwen3.6-35B-A3B-NVFP4 --enable-auto-tool-choice --speculative-config '{"method":"dflash","model":"z-lab/Qwen3.6-35B-A3B-DFlash"}'
    serve_command_orin: >-
      trtedge serve cyankiwi/Qwen3.6-35B-A3B-AWQ-4bit --enable-auto-tool-choice --speculative-config '{"method":"dflash","model":"z-lab/Qwen3.6-35B-A3B-DFlash"}'

---

Qwen3.6 35B-A3B is a Mixture-of-Experts (MoE) model from Alibaba Cloud's Qwen3.6 family. It features 35 billion total parameters with only 3 billion active during inference, delivering strong performance with excellent efficiency on edge devices.

## Inputs and Outputs

**Input:** Text

**Output:** Text

## Intended Use Cases

- **Reasoning**: Advanced logical and analytical reasoning with chain-of-thought
- **Function Calling**: Native support for tool use and function calling
- **Multilingual Instruction Following**: Following instructions across 100+ languages
- **Code Generation**: Programming assistance in multiple languages
- **Translation**: High-quality translation between supported languages

## Qwen3.6 Family

| Model | Parameters | Active Params | Type | Best For |
|---|---|---|---|---|
| **Qwen3.6 35B-A3B** | 35B | 3B | MoE | Efficient high-performance inference |
| [Qwen3.6 27B](/models/qwen3-6-27b) | 27B | 27B | Dense | Maximum accuracy on demanding tasks |

## Additional Resources

- [Hugging Face Model](https://huggingface.co/Qwen/Qwen3.6-35B-A3B) - Original model weights
- [NVFP4 Checkpoint (Thor)](https://huggingface.co/nvidia/Qwen3.6-35B-A3B-NVFP4) - Official NVIDIA checkpoint for Jetson Thor
- [AWQ Checkpoint (Orin)](https://huggingface.co/cyankiwi/Qwen3.6-35B-A3B-AWQ-4bit) - Quantized for Jetson Orin
