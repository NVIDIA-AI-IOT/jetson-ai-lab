---
title: "Qwen4 35B-A3B"
model_id: "qwen4-35b-a3b"
short_description: "Qwen's multimodal 35B MoE (3B active) model with 1M native context, controllable reasoning, and tool calling for Jetson AGX Thor and AGX Orin."
family: "Alibaba Qwen4"
visual_family: "qwen"
visual_variant: "4"
icon: "🔮"
catalog_added_at: "2026-12-04"
order: -9
type: "Multimodal"
vision_capable: true
memory_requirements: "64GB RAM"
precision: "NVFP4"
parameters: "35B MoE / 3B active (+20B PLE)"
modalities: ["Text", "Image", "Video"]
input_modalities: ["text", "image", "video"]
output_modalities: ["text"]
tasks: ["text-generation"]
context_length: "1M"
license: "Apache 2.0"
model_size: "42.5GB"
hf_checkpoint: "local-inference-lab/Qwen4-35B-A3B-NVFP4"
huggingface_url: "https://huggingface.co/local-inference-lab/Qwen4-35B-A3B-NVFP4"
minimum_jetson: "AGX Orin"
serving:
  entries:
    - engine: "vLLM"
      type: "Container"
      modules_supported:
        - thor_t5000
        - orin_agx_64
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
          vllm/vllm-openai:nightly-5443de9e975463966b139b7d0432f074b3f0cfc2 \
          local-inference-lab/Qwen4-35B-A3B-NVFP4 \
          --trust-remote-code \
          --engram-config '{"disk_offload":true}' \
          --max-model-len 262144 \
          --max-num-seqs 16 \
          --gpu-memory-utilization 0.75 \
          --max-cudagraph-capture-size 16 \
          --tool-call-parser qwen4 \
          --reasoning-parser qwen4 \
          --enable-auto-tool-choice \
          --speculative-config '{"method":"mtp","num_speculative_tokens":3,"index_share_for_mtp_iteration":true}'
      serve_command_orin: |-
        sudo docker run -it --rm \
          --runtime nvidia \
          --ipc host \
          -p 8000:8000 \
          --tmpfs /usr/local/cuda-13.2/compat_orin \
          -e VLLM_USE_RUST_FRONTEND=1 \
          -e VLLM_ENGINE_READY_TIMEOUT_S=1800 \
          -v $HOME/.cache/huggingface:/root/.cache/huggingface \
          -v $HOME/.triton:/root/.triton \
          -v $HOME/.cache/flashinfer:/root/.cache/flashinfer \
          vllm/vllm-openai:nightly-5443de9e975463966b139b7d0432f074b3f0cfc2 \
          local-inference-lab/Qwen4-35B-A3B-NVFP4 \
          --trust-remote-code \
          --engram-config '{"disk_offload":true}' \
          --max-model-len 262144 \
          --max-num-seqs 16 \
          --gpu-memory-utilization 0.75 \
          --max-cudagraph-capture-size 16 \
          --tool-call-parser qwen4 \
          --reasoning-parser qwen4 \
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
        trtedge serve RadixArk/Qwen4-35B-A3B-NVFP4 --ple-residency cached --ple-cache-slots 4097 --enable-auto-tool-choice --speculative-config '{"method":"dflash","model":"RadixArk/Qwen4-35B-A3B-Dflash2"}'
---

[Qwen4-35B-A3B](https://huggingface.co/Qwen/Qwen4-35B-A3B) is Alibaba's open-weight multimodal Mixture-of-Experts model with 35B total parameters (3B active per token), a 20B n-gram embedding table, and a 2B multi-token prediction (MTP) head. It combines linear attention (Gated DeltaNet) and sparse attention (Qwen Sparse Attention) for a 1M-token native context window, and accepts text, images, and video as input.

## What it is good at

- Coding and agentic workflows: multi-step software engineering, repository work, tool calling, and structured outputs.
- Controllable reasoning: thinking is enabled by default (`reasoning_effort="high"`) with preserved thinking across turns, and can be adjusted per request (`off`, `low`, `high`, `xhigh`).
- Multimodal understanding: accepts images and video alongside text for UI, chart, document, and visual reasoning tasks.
- Compact memory footprint: the [NVFP4 checkpoint](https://huggingface.co/local-inference-lab/Qwen4-35B-A3B-NVFP4) is 42.5 GiB on disk and uses about 24 GiB of memory (the 19 GiB n-gram table stays on SSD), leaving room for KV cache on both AGX Thor and 64 GB AGX Orin.

## Prerequisites

- Hardware: Jetson AGX Thor (128 GB) or Jetson AGX Orin (64 GB)
- JetPack: JetPack 7.2.1 (`R39.2.1`)
- Storage: NVMe SSD with at least 85 GB free

## Step 1: Start the vLLM server

Select AGX Thor or AGX Orin 64GB in the Serve the model section above, copy the command, and run it in a terminal on your Jetson.

- The first launch downloads the container and model weights; subsequent starts will be much faster.
- Wait until the logs print `OpenAI server is ready to accept requests` on port `8000`.

The command above is a general default. Depending on your use case, it is recommended to tune these three settings:

- Context length (`--max-model-len`): set to 256K (`262144`) by default. Lower it if you need more memory headroom, or raise it up to 1M on AGX Thor for very long prompts.
- Speculative decoding (`num_speculative_tokens`): set to `3` by default. Try `1`, `2`, or turning MTP off to see what works best for your prompts and concurrency.
- Memory utilization (`--gpu-memory-utilization`): set to `0.70` on AGX Thor and `0.75` on AGX Orin by default. Adjust it based on how much memory other apps on your Jetson need.

## Step 2: Send a request

### Quick check with `curl`

```bash
curl http://localhost:8000/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{
    "model": "local-inference-lab/Qwen4-35B-A3B-NVFP4",
    "messages": [
      {"role": "user", "content": "Write a Python function to merge two sorted lists."}
    ]
  }'
```

### Python (OpenAI SDK)

```python
from openai import OpenAI

client = OpenAI(base_url="http://localhost:8000/v1", api_key="EMPTY")

response = client.chat.completions.create(
    model="local-inference-lab/Qwen4-35B-A3B-NVFP4",
    messages=[{"role": "user", "content": "Explain how Gated DeltaNet differs from standard attention."}],
    extra_body={
        "chat_template_kwargs": {
            "reasoning_effort": "high",  # "off", "low", "high", or "xhigh"
        },
    },
)

print("Reasoning:", response.choices[0].message.reasoning)
print("Answer:", response.choices[0].message.content)
```

For fast non-thinking replies, set `"reasoning_effort": "off"`.

## Resources

- [NVFP4 Checkpoint (`local-inference-lab/Qwen4-35B-A3B-NVFP4`)](https://huggingface.co/local-inference-lab/Qwen4-35B-A3B-NVFP4)
- [Base Model & API Reference (`Qwen/Qwen4-35B-A3B`)](https://huggingface.co/Qwen/Qwen4-35B-A3B)
