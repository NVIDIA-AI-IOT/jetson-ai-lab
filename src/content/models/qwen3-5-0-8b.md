---
title: "Qwen3.5 0.8B"
model_id: "qwen3-5-0-8b"
short_description: "Alibaba's compact Qwen3.5 vision-language model for lightweight multimodal deployment"
family: "Alibaba Qwen3.5"
visual_family: "qwen"
visual_variant: "3.5"
icon: "🔮"
is_new: false
order: 5
type: "Multimodal"
vision_capable: true
memory_requirements: "2GB RAM"
precision: "BF16"
parameters: "0.8B"
modalities: ["Text", "Image", "Video"]
input_modalities: ["text", "image", "video"]
output_modalities: ["text"]
tasks: ["text-generation"]
context_length: "256K"
license: "Apache 2.0"
model_size: "1.7GB"
hf_checkpoint: "Qwen/Qwen3.5-0.8B"
huggingface_url: "https://huggingface.co/Qwen/Qwen3.5-0.8B"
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
    serve_command_orin: >-
      sudo docker run -it --rm --pull always --runtime=nvidia --network host -v ~/.cache/huggingface:/root/.cache/huggingface -v ~/.cache/vllm:/root/.cache/vllm vllm/vllm-openai:latest Qwen/Qwen3.5-0.8B --max-model-len 8192 --gpu-memory-utilization 0.8 --reasoning-parser qwen3 --enable-auto-tool-choice --tool-call-parser qwen3_coder --speculative-config '{"method":"mtp","num_speculative_tokens":3}'
    serve_command_thor: >-
      sudo docker run -it --rm --pull always --runtime=nvidia --network host -v ~/.cache/huggingface:/root/.cache/huggingface -v ~/.cache/vllm:/root/.cache/vllm vllm/vllm-openai:latest Qwen/Qwen3.5-0.8B --max-model-len 8192 --gpu-memory-utilization 0.8 --reasoning-parser qwen3 --enable-auto-tool-choice --tool-call-parser qwen3_coder --speculative-config '{"method":"mtp","num_speculative_tokens":3}'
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
      trtedge serve Qwen/Qwen3.5-0.8B --enable-auto-tool-choice --speculative-config '{"method":"mtp","num_speculative_tokens":3}'
    serve_command_orin: >-
      trtedge serve Qwen/Qwen3.5-0.8B --enable-auto-tool-choice --speculative-config '{"method":"mtp","num_speculative_tokens":3}'

---

Qwen3.5 0.8B is the smallest vision-language model in the Qwen3.5 lineup. It is designed for lightweight local multimodal inference, fast iteration, and efficient Jetson deployment.

## Inputs and Outputs

**Input:** Text and images

**Output:** Text

## Intended Use Cases

- **Visual question answering**: Ask questions about images and receive text responses
- **Image understanding**: Captioning, scene description, and visual analysis
- **Tool calling**: OpenAI-compatible tool use via vLLM
- **Rapid prototyping**: Quick local multimodal experiments

## Additional Resources

- [Hugging Face Model](https://huggingface.co/Qwen/Qwen3.5-0.8B) - Original checkpoint
