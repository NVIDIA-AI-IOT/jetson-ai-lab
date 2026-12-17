---
title: "Qwen3.6 27B"
model_id: "qwen3-6-27b"
short_description: "Alibaba's dense 27 billion parameter language model with native tool calling and MTP speculative decoding"
family: "Alibaba Qwen3.6"
visual_family: "qwen"
visual_variant: "3.6"
icon: "🔮"
is_new: false
order: 2
type: "Multimodal"
vision_capable: true
modalities: ["Text", "Image", "Video"]
input_modalities: ["text", "image", "video"]
output_modalities: ["text"]
tasks: ["text-generation"]
memory_requirements: "18GB RAM"
precision: "NVFP4 / AWQ-INT4"
model_size: "19GB"
hf_checkpoint: "Qwen/Qwen3.6-27B"
huggingface_url: "https://huggingface.co/Qwen/Qwen3.6-27B"
minimum_jetson: "AGX Orin"
supported_inference_engines:
  - engine: "vLLM"
    type: "Container"
    modules_supported:
      - thor_t5000
      - thor_t4000
      - orin_agx_64
    serve_command_orin: >-
      sudo docker run -it --rm --pull always --runtime=nvidia --network host -v ~/.cache/huggingface:/root/.cache/huggingface -v ~/.cache/vllm:/root/.cache/vllm vllm/vllm-openai:latest cyankiwi/Qwen3.6-27B-AWQ-INT4 --max-model-len 8192 --gpu-memory-utilization 0.7 --reasoning-parser qwen3 --enable-auto-tool-choice --tool-call-parser qwen3_coder --max-num-seqs 128 --speculative-config '{"method":"mtp","num_speculative_tokens":3}'
    serve_command_thor: >-
      sudo docker run -it --rm --pull always --runtime=nvidia --network host -v ~/.cache/huggingface:/root/.cache/huggingface -v ~/.cache/vllm:/root/.cache/vllm vllm/vllm-openai:latest nvidia/Qwen3.6-27B-NVFP4 --max-model-len 8192 --gpu-memory-utilization 0.7 --reasoning-parser qwen3 --enable-auto-tool-choice --tool-call-parser qwen3_coder --speculative-config '{"method":"mtp","num_speculative_tokens":3}'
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
      trtedge serve nvidia/Qwen3.6-27B-NVFP4 --enable-auto-tool-choice --speculative-config '{"method":"mtp","num_speculative_tokens":3}'
    serve_command_orin: >-
      trtedge serve cyankiwi/Qwen3.6-27B-AWQ-INT4 --enable-auto-tool-choice --speculative-config '{"method":"mtp","num_speculative_tokens":3}'

---

Qwen3.6 27B is a dense language model from Alibaba Cloud's Qwen3.6 family. With 27 billion parameters, it delivers strong performance across complex reasoning, coding, and language understanding tasks.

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
| [Qwen3.6 35B-A3B](/models/qwen3-6-35b-a3b) | 35B | 3B | MoE | Efficient high-performance inference |
| **Qwen3.6 27B** | 27B | 27B | Dense | Maximum accuracy on demanding tasks |

## Additional Resources

- [Hugging Face Model](https://huggingface.co/Qwen/Qwen3.6-27B) - Original model weights
- [NVFP4 Checkpoint (Thor)](https://huggingface.co/nvidia/Qwen3.6-27B-NVFP4) - Quantized for Jetson Thor
- [AWQ-INT4 Checkpoint (Orin)](https://huggingface.co/cyankiwi/Qwen3.6-27B-AWQ-INT4) - Quantized for Jetson Orin
