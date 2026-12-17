---
title: "Qwen3.8 Flash Next"
model_id: "qwen3-8-flash-next"
short_description: "Qwen's vision-language MoE model for reasoning, coding, and tool use on Jetson Thor, with NVFP4 quantization and MTP speculative decoding"
family: "Alibaba Qwen3.8"
visual_family: "qwen"
visual_variant: "3.8"
icon: "🔮"
is_new: false
order: -4
type: "Multimodal"
vision_capable: true
memory_requirements: "128GB RAM"
precision: "NVFP4"
parameters: "125B MoE / 6B activated"
modalities: ["Text", "Image", "Video"]
input_modalities: ["text", "image", "video"]
output_modalities: ["text"]
tasks: ["text-generation"]
context_length: "262K"
license: "Qwen Community 1.0"
model_size: "106GB"
hf_checkpoint: "nvidia/Qwen3.8-Flash-Next-FP4-Local"
huggingface_url: "https://huggingface.co/nvidia/Qwen3.8-Flash-Next-FP4-Local"
minimum_jetson: "Thor"
serving:
  entries:
    - engine: "vLLM"
      type: "Container"
      modules_supported:
        - thor_t5000
      serve_command_thor: |-
        sudo docker run -it --rm \
          --runtime nvidia \
          --ipc host \
          -p 8000:8000 \
          -e VLLM_USE_RUST_FRONTEND=1 \
          -e VLLM_ENGINE_READY_TIMEOUT_S=1800 \
          -v $HOME/.cache/huggingface:/root/.cache/huggingface \
          -v $HOME/.triton:/root/.triton \
          -v $HOME/.cache/flashinfer:/root/.cache/flashinfer \
          vllm/vllm-openai:v0.35.0 \
          nvidia/Qwen3.8-Flash-Next-FP4-Local \
          --engram-config '{"disk_offload":true}' \
          --max-model-len 262144 \
          --max-num-seqs 16 \
          --gpu-memory-utilization 0.75 \
          --max-cudagraph-capture-size 16 \
          --tool-call-parser qwen3_coder \
          --reasoning-parser qwen3 \
          --enable-auto-tool-choice \
          --speculative-config '{"method":"mtp","num_speculative_tokens":3,"index_share_for_mtp_iteration":true}'
    - engine: "TensorRT Edge-LLM"
      type: "Python Wheel"
      modules_supported:
        - thor_t5000
      install_command: |-
        python3 -m venv --system-site-packages .venv-edgellm
        source .venv-edgellm/bin/activate
        python -m pip install --upgrade pip
        python -m pip install "tensorrt-edgellm[runtime]==0.12.1"
      serve_command_thor: >-
        trtedge serve nvidia/Qwen3.8-Flash-Next-NVFP4 --ple-residency cached --ple-cache-slots 4097 --enable-auto-tool-choice --speculative-config '{"method":"dflash","model":"incoai/Qwen3.8-Flash-Next-DFlash2"}'
---

[Qwen3.8 Flash Next](https://huggingface.co/Qwen/Qwen3.8-Flash-Next) is Qwen's vision-language mixture-of-experts model for reasoning, coding, and tool use. It has 125B language-model parameters with 6B activated per token, plus 51B n-gram embedding parameters. Its native context window is 262,144 tokens.

## Modalities

Input: Text, image, and video

Output: Text

## What makes Flash Next different

Flash Next is an early preview of [Qwen's upcoming Qwen4 architecture](https://huggingface.co/Qwen/Qwen3.8-Flash-Next). It uses sparse attention to reduce the work needed to process long context, alongside n-gram embeddings that add model capacity with relatively little extra computation.

The model focuses on multi-step tasks that involve planning, calling tools, and acting on their results. Its preserved thinking keeps earlier reasoning available across conversation turns, helping it follow through on longer tasks. Thinking is enabled by default and can be disabled for direct responses.
