---
title: "Gemma 4 31B"
model_id: "gemma4-31b"
short_description: "Google's flagship Gemma 4 model with NVFP4, W4A16, and GGUF deployment paths on Jetson"
family: "Google Gemma4"
visual_family: "gemma"
visual_variant: "4"
icon: "💎"
is_new: false
order: 4
type: "Multimodal"
vision_capable: true
memory_requirements: "32GB RAM"
precision: "W4A16 QAT / Q4_0 GGUF"
parameters: "31B"
modalities: ["Text", "Image", "Video"]
input_modalities: ["text", "image", "video"]
output_modalities: ["text"]
tasks: ["text-generation"]
context_length: "256K"
license: "Apache 2.0"
model_size: "18.7GB"
hf_checkpoint: "ggml-org/gemma-4-31B-it-GGUF"
huggingface_url: "https://huggingface.co/google/gemma-4-31B-it"
minimum_jetson: "AGX Orin"
serving:
  entries:
    - engine: "vLLM"
      type: "Container"
      modules_supported:
        - thor_t5000
        - thor_t4000
        - orin_agx_64
      serve_command_orin: >-
        sudo docker run -it --rm --pull always --runtime=nvidia --network host -v ~/.cache/huggingface:/root/.cache/huggingface -v ~/.cache/vllm:/root/.cache/vllm vllm/vllm-openai:latest google/gemma-4-31B-it-qat-w4a16-ct --max-model-len 8192 --gpu-memory-utilization 0.7 --reasoning-parser gemma4 --enable-auto-tool-choice --tool-call-parser gemma4 --default-chat-template-kwargs '{"enable_thinking":true}' --speculative-config '{"method":"mtp","model":"google/gemma-4-31B-it-assistant","num_speculative_tokens":3}'
      serve_command_thor: >-
        sudo docker run -it --rm --pull always --runtime=nvidia --network host -v ~/.cache/huggingface:/root/.cache/huggingface -v ~/.cache/vllm:/root/.cache/vllm vllm/vllm-openai:latest google/gemma-4-31B-it-qat-w4a16-ct --max-model-len 8192 --gpu-memory-utilization 0.7 --attention-backend TRITON_ATTN --reasoning-parser gemma4 --enable-auto-tool-choice --tool-call-parser gemma4 --default-chat-template-kwargs '{"enable_thinking":true}' --speculative-config '{"method":"mtp","model":"google/gemma-4-31B-it-assistant","num_speculative_tokens":3}'
    - engine: "llama.cpp"
      type: "Container"
      modules_supported:
        - thor_t5000
        - thor_t4000
        - orin_agx_64
      serve_command_orin: |-
        sudo docker run -it --rm --pull always \
          --runtime=nvidia --network host \
          -v $HOME/.cache/huggingface:/root/.cache/huggingface \
          ghcr.io/nvidia-ai-iot/llama_cpp:latest-jetson-orin \
          llama-server -hf ggml-org/gemma-4-31B-it-GGUF:Q4_0 --jinja
      serve_command_thor: |-
        sudo docker run -it --rm --pull always \
          --runtime=nvidia --network host \
          -v $HOME/.cache/huggingface:/root/.cache/huggingface \
          ghcr.io/nvidia-ai-iot/llama_cpp:latest-jetson-thor \
          llama-server -hf ggml-org/gemma-4-31B-it-GGUF:Q4_0 --jinja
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
        trtedge serve nvidia/Gemma-4-31B-IT-NVFP4 --enable-auto-tool-choice --speculative-config '{"method":"dflash","model":"z-lab/gemma-4-31B-it-DFlash"}'
      serve_command_orin: >-
        trtedge serve google/gemma-4-31B-it-qat-w4a16-ct --enable-auto-tool-choice --speculative-config '{"method":"dflash","model":"z-lab/gemma-4-31B-it-DFlash"}'

---

Gemma 4 31B is the largest model in the current Gemma 4 set here, and it can be served on Jetson with `llama.cpp`. In Google's launch post, 31B is the flagship dense model in the family, aimed at the best possible raw quality for local reasoning, coding, and agentic workflows.

- Highest-quality local reasoning and coding on Jetson Thor or well-provisioned AGX Orin setups
- Long-context assistants over large documents or repositories
- Multimodal analysis of screenshots, charts, forms, and PDFs
- Advanced agent systems where answer quality matters more than minimum latency

## Inputs and Outputs

**Input:** Text and image

**Output:** Text

## Supported Platforms

- Jetson AGX Orin
- Jetson Thor

## Inference Engine

This model is configured to run on Jetson with `vLLM` and `llama.cpp`.

## Official Highlights

- Google's model card describes 31B as a dense multimodal model with **30.7B parameters**, **256K context**, and **text/image input**.
- The Gemma 4 launch post positions 31B as the top-quality model in the family and states that it ranked **#3 among open models** on the Arena AI text leaderboard at launch.
- In Google's published benchmark table, 31B is the strongest Gemma 4 variant across the major reasoning, coding, and multimodal rows shown in the card.
- Google also calls out 31B as a strong foundation for **fine-tuning** when quality matters more than latency.
