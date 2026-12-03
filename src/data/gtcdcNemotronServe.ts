// Tested workshop command; annotations are display-only and excluded from copying.
export const nemotronServeCommand = String.raw`mkdir -p "$HOME/workshop/cache"

docker run -d --pull never \
  --name nemotron-lightning \
  --runtime=nvidia \
  --network host \
  --ipc host \
  -e HF_HUB_OFFLINE=1 \
  -e TRITON_CACHE_DIR=/root/.cache/triton \
  -v "$HOME/workshop/models:/models:ro" \
  -v "$HOME/workshop/cache:/root/.cache" \
  vllm/vllm-openai:v0.34.0-aarch64 \
  /models/NVIDIA-Nemotron-3.5-Lightning-30B-A3B-NVFP4 \
  --host 127.0.0.1 \
  --served-model-name nemotron35 \
  --max-model-len 128000 \
  --max-num-seqs 1 \
  --gpu-memory-utilization 0.7 \
  --kv-cache-memory-bytes 8589934592 \
  --kv-cache-dtype fp8 \
  --max-num-batched-tokens 4096 \
  --reasoning-parser nemotron_v3 \
  --enable-auto-tool-choice \
  --tool-call-parser qwen3_coder \
  --mamba-backend flashinfer \
  --mamba-ssm-cache-dtype float16 \
  --enable-mamba-cache-stochastic-rounding \
  --mamba-cache-philox-rounds 5 \
  --speculative-config '{
    "method": "dspark",
    "model": "/models/NVIDIA-Nemotron-3.5-Lightning-30B-A3B-NVFP4-DSpark",
    "num_speculative_tokens": 5
  }'`;

export const nemotronServeNotes = {
  "mkdir -p \"$HOME/workshop/cache\"": "Keep compiled kernels and caches between runs.",
  "docker run -d --pull never \\": "Run in the background; use the downloaded image.",
  "--name nemotron-lightning \\": "Container name for start, stop, and logs.",
  "--runtime=nvidia \\": "Enable NVIDIA GPU access.",
  "--network host \\": "Use the Thor's network.",
  "--ipc host \\": "Share the Thor's shared-memory resources.",
  "-e HF_HUB_OFFLINE=1 \\": "Use local weights; no Hugging Face downloads.",
  "-e TRITON_CACHE_DIR=/root/.cache/triton \\": "Location for compiled Triton kernels.",
  "-v \"$HOME/workshop/models:/models:ro\" \\": "Mount saved models as read-only.",
  "-v \"$HOME/workshop/cache:/root/.cache\" \\": "Keep caches in the workshop folder.",
  "vllm/vllm-openai:v0.34.0-aarch64 \\": "Prepared vLLM image; starts vllm serve.",
  "/models/NVIDIA-Nemotron-3.5-Lightning-30B-A3B-NVFP4 \\": "Main Nemotron model weights.",
  "--host 127.0.0.1 \\": "Local API on the Thor; default port 8000.",
  "--served-model-name nemotron35 \\": "Model name Hermes uses in API calls.",
  "--max-model-len 128000 \\": "Maximum prompt plus response: 128,000 tokens.",
  "--max-num-seqs 1 \\": "Process one sequence at a time.",
  "--gpu-memory-utilization 0.7 \\": "Keep the tested memory-planning fraction.",
  "--kv-cache-memory-bytes 8589934592 \\": "Explicit attention-cache size: 8 GiB.",
  "--kv-cache-dtype fp8 \\": "Use FP8 to reduce attention-cache memory.",
  "--max-num-batched-tokens 4096 \\": "Process up to 4,096 tokens per scheduler step.",
  "--reasoning-parser nemotron_v3 \\": "Interpret Nemotron reasoning output.",
  "--enable-auto-tool-choice \\": "Let the model choose when to call a tool.",
  "--tool-call-parser qwen3_coder \\": "Parse tool calls for Hermes.",
  "--mamba-backend flashinfer \\": "Use FlashInfer Mamba kernels.",
  "--mamba-ssm-cache-dtype float16 \\": "Store Mamba state in FP16.",
  "--enable-mamba-cache-stochastic-rounding \\": "Reduce rounding bias in Mamba state updates.",
  "--mamba-cache-philox-rounds 5 \\": "Five random-generator rounds for rounding.",
  "--speculative-config '{": "Configure draft-token generation.",
  "\"method\": \"dspark\",": "Use DSpark speculative decoding.",
  "\"model\": \"/models/NVIDIA-Nemotron-3.5-Lightning-30B-A3B-NVFP4-DSpark\",": "Local DSpark draft-model weights.",
  "\"num_speculative_tokens\": 5": "Propose up to five tokens for verification."
};
