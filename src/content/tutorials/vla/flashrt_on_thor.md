---
title: "FlashRT on Jetson AGX Thor"
description: "Run OpenPI π0.5 and Isaac GR00T N1.7 with FlashRT and reproduce latency and action checks against their official PyTorch implementations."
category: "VLA"
section: "Vision-Language-Action Models"
order: 3
tags: ["vla", "flashrt", "jetson-thor", "pi05", "gr00t", "nvfp4", "libero"]
authors:
  - name: "Liang Su"
    github: "LiangSu8899"
---

Run two vision-language-action policies with FlashRT on Jetson AGX Thor. Both examples use LIBERO checkpoints. Each example runs the official PyTorch baseline and FlashRT on the same model inputs.

- [OpenPI π0.5](#openpi-pi05)
- [Isaac GR00T N1.7](#isaac-gr00t-n17)

## Prerequisites

- Jetson AGX Thor with **JetPack 7.2 / Jetson Linux R39**, Docker, and NVIDIA Container Toolkit. [Jetson setup guide](https://www.jetson-ai-lab.com/tutorials/getting-started-with-jetson/)
- Allow at least **80 GB free** if you plan to keep both models, the containers, and the temporary π0.5 conversion files.
- For GR00T, accept the terms for [NVIDIA Cosmos-Reason2-2B](https://huggingface.co/nvidia/Cosmos-Reason2-2B) on Hugging Face.

## Step 1. Set up Jetson Thor

Run these commands on the host in Bash. Use an idle GPU for benchmarking. Set MAXN and lock the clocks before measuring latency. On the reference kit, MAXN is mode 0. [Jetson AI Lab OpenPI clock setup](https://www.jetson-ai-lab.com/tutorials/openpi_on_thor/#step-1-set-jetson-to-maximum-performance)

```bash
sudo apt-get update
sudo apt-get install -y ca-certificates curl git python3-venv
cat /etc/nv_tegra_release
docker --version
nvidia-smi
sudo nvpmodel -q
sudo nvpmodel -m 0
clock_settings="$(mktemp -d)/jetson-clocks.conf"
sudo jetson_clocks --store "$clock_settings"
sudo jetson_clocks
sudo jetson_clocks --show

export FLASHRT_IMAGE=ghcr.io/flashrt-project/flashrt-thor@sha256:87ad7bce8635207425ac5e90a61d3d83c0ba1042fa28eef7d067474fee872c5c
mkdir -p flashrt-thor
cd flashrt-thor
docker pull "$FLASHRT_IMAGE"
```

## OpenPI Pi0.5

FlashRT loads the official `pi05_libero` weights. The run uses the scene and wrist views, ten denoising steps, and ten actions per output chunk.

### Performance on Thor

| Runtime | Median | P95 |
| --- | ---: | ---: |
| OpenPI BF16 (compiled) | 131.25 ms | 131.73 ms |
| FlashRT FP8 | 40.60 ms | 40.73 ms |
| **FlashRT NVFP4** | **20.40 ms** | **20.61 ms** |

![Median π0.5 latency on Jetson AGX Thor](/code-samples/flashrt-on-thor/pi05-latency.svg)

Each timing run uses eight dual-camera LIBERO observations, 200 warmup calls, and 1,000 measured batch-one calls. The OpenPI run uses `torch.compile` in `max-autotune` mode on Thor. The FlashRT rows come from the earlier Thor validation with the same input fixture and timing loop. The separate JAL smoke test averaged 132.34 ms on Thor.

Against the local OpenPI reference used for the numerical check, mean action cosine is **0.999905** for FP8 and **0.999707** for NVFP4. [JAL OpenPI setup](https://www.jetson-ai-lab.com/tutorials/openpi_on_thor/#performance)

### LIBERO-10 task success

| Backend | Successes / episodes | Mean ± run-to-run SD |
| --- | ---: | ---: |
| OpenPI BF16 (compiled) | 4,593 / 5,000 | 91.86% ± 1.01 pp |
| FlashRT NVFP4 on Thor | 4,712 / 5,000 | **94.24% ± 0.99 pp** |

Both runtimes used the same ten evaluation seeds (21–30) and 500 episodes per seed, with 50 fixed initial states per task. The rollout used two cameras, five-action replanning, ten settling steps, a 520-step limit, and clipping before quantile action decoding. SD is the sample standard deviation across rounds, in percentage points. The OpenPI authors separately report 92.4% for this checkpoint. [OpenPI LIBERO results](https://github.com/Physical-Intelligence/openpi/blob/main/examples/libero/README.md#results) · [FlashRT LIBERO results](https://github.com/flashrt-project/FlashRT/blob/66b18eb766e73e2fcad406bc622bd3bfd70664c1/README.md)

### Step 2. Download and convert the OpenPI checkpoint

From the host directory created in Step 1, start the FlashRT container. Mount the model and output directories so files survive after it exits.

```bash
mkdir -p pi05/models pi05/results
docker run --rm -it --runtime=nvidia --gpus all --shm-size=8g   -v "$PWD/pi05/models:/models" -v "$PWD/pi05/results:/results"   "$FLASHRT_IMAGE"
```

Set the paths inside the container. If you already have the official converted weights, mount them under `/models`, set `PI05` to their directory, and skip the conversion. The checkpoint should contain `model.safetensors`, `config.json`, and `assets/physical-intelligence/libero/norm_stats.json`.

```bash
cd /opt/FlashRT
export REF=/opt/reference PI05=/models/pi05-openpi
```

To download and convert the official checkpoint, run the following inside the container.

```bash
export OPENPI_DATA_HOME=/models/openpi-cache
JAX_CHECKPOINT="$("$REF/openpi-venv/bin/python" -c   'from openpi.shared import download; print(download.maybe_download("gs://openpi-assets/checkpoints/pi05_libero"))')"

"$REF/openpi-venv/bin/python" "$REF/openpi/examples/convert_jax_model_to_pytorch.py"   --config-name pi05_libero --checkpoint-dir "$JAX_CHECKPOINT"   --output-path "$PI05" --precision bfloat16
mkdir -p "$PI05/assets"
cp -a "$JAX_CHECKPOINT/assets/." "$PI05/assets/"
```

### Step 3. Run and verify OpenPI inference

The script and tokenizer ship in the image. It uses eight bundled LIBERO observations to calibrate FlashRT and check action outputs against OpenPI with a fixed seed per observation.

```bash
"$REF/openpi-venv/bin/python" examples/thor/pi05.py --checkpoint "$PI05"   --mode reference --warmup 200 --iters 1000 --output /results/pi05-reference.npz

for mode in fp8 fp4; do
  python examples/thor/pi05.py --checkpoint "$PI05" --mode "$mode"     --warmup 200 --iters 1000 --reference /results/pi05-reference.npz     --output "/results/pi05-$mode.npz" || break
done
```

Expect `passed: true` in both FlashRT JSON reports, finite actions of shape `[8, 10, 7]`, mean cosine at least 0.999, and zero gripper-sign disagreements. Expect roughly **40–41 ms** for FP8 and **20–21 ms** for NVFP4 on the measured kit. Exit the container before starting the GR00T setup. [FlashRT π0.5 source installation and Python API](https://github.com/flashrt-project/FlashRT/blob/main/docs/thor/pi05.md)

## Isaac GR00T N1.7

GR00T uses both views defined by the LIBERO-10 checkpoint, `image` and `wrist_image`, with one current frame per view. Its vision encoder and language backbone condition the diffusion action head, which generates an action chunk in four denoising steps.

### Performance on Thor

| Runtime | Median | P95 |
| --- | ---: | ---: |
| Isaac GR00T BF16 | 102.13 ms | 111.67 ms |
| FlashRT FP8 | 48.29 ms | 49.29 ms |
| **FlashRT NVFP4** | **32.85 ms** | **33.27 ms** |

![Median GR00T complete-call latency on Jetson AGX Thor](/code-samples/flashrt-on-thor/latency.svg)

The official Isaac GR00T BF16 policy ran in PyTorch eager mode. Both FlashRT modes use an FP8 backbone. The action head uses FP8 or NVFP4. Each backend ran independently with the same checkpoint, camera frames, prompt, state, and diffusion noise. The runner uses three saved LIBERO-10 observations (tasks 4, 6, and 9), with 20 warmups and 300 measured calls per task. The synchronized timer covers the raw CPU observation through decoded CPU actions, including preprocessing and transfers. Model loading, calibration, graph preparation, simulator rendering, and warmup happen outside the timer.

### FlashRT precision policy

| **Policy** | **ViT** | **LLM** | **DiT** | **Aux** |
| :--- | :--- | :--- | :--- | :--- |
| FlashRT 16-bit reference | FP16 | FP16 | BF16 | FP16 / BF16 |
| FlashRT FP8 | FP8 | FP8 | FP8 | FP8 / BF16 |
| FlashRT NVFP4 | FP8 | FP8 | **NVFP4** | FP8 / BF16 |

In the FlashRT table, **Aux** lists the precision of VL self-attention first and the state encoder, action encoder, and action decoder second. The action encoder uses FP16 for SiLU. The NVFP4 DiT projections produce BF16 outputs.

### LIBERO-10 task success

| Backend | Successes / episodes | Mean ± run-to-run SD |
| --- | ---: | ---: |
| Official Isaac GR00T, PyTorch eager BF16 | 4,457 / 5,000 | 89.14% ± 1.57 pp |
| FlashRT FP8 backbone + NVFP4 action head | 4,463 / 5,000 | 89.26% ± 1.01 pp |

Each backend ran ten rounds on two Thor systems, with all ten tasks and 50 fixed initial states per task in each round. The seed changes between rounds. The SD is across rounds, in percentage points.

### Step 4. Download GR00T and prepare the two-camera checkpoint

In the host's `flashrt-thor` directory, check out the evaluation runner and the official simulator source. Download the model and backbone from Hugging Face.

```bash
git clone --filter=blob:none --no-checkout https://github.com/flashrt-project/FlashRT.git gr00t
git -C gr00t sparse-checkout set evaluations/jal_groot
git -C gr00t checkout --detach f2459ab18f168b549b2caced636193aecc97d0d7
cd gr00t/evaluations/jal_groot

SAMPLES=https://www.jetson-ai-lab.com/code-samples/flashrt-on-thor
curl -fL "$SAMPLES/Dockerfile" -o Dockerfile.thor
curl -fL "$SAMPLES/compare_latency.py" -o compare_latency.py

mkdir -p vendor artifacts/models/nvidia
GIT_LFS_SKIP_SMUDGE=1 git clone https://github.com/NVIDIA/Isaac-GR00T.git vendor/Isaac-GR00T
GIT_LFS_SKIP_SMUDGE=1 git -C vendor/Isaac-GR00T checkout --detach 9c7e746b2cd37a810070a98ef41d290a07e806c2
git -C vendor/Isaac-GR00T submodule update --init --depth 1 external_dependencies/LIBERO

python3 -m venv .hf
.hf/bin/pip install huggingface_hub==1.8.0
.hf/bin/hf auth login
.hf/bin/hf download nvidia/GR00T-N1.7-LIBERO   --revision 2ea293aa20ba7cf5bbf3ba17a5fbcb1a01cbfe21   --include 'libero_10/*' --local-dir artifacts/models/GR00T-N1.7-LIBERO
.hf/bin/hf download nvidia/Cosmos-Reason2-2B   --revision 9ce19a195e423419c349abfc86fd07178b230561   --local-dir artifacts/models/nvidia/Cosmos-Reason2-2B
```

[Dockerfile](/code-samples/flashrt-on-thor/Dockerfile) · [Latency runner](/code-samples/flashrt-on-thor/compare_latency.py)

Make a small checkpoint overlay that points to the downloaded backbone. It links the original weight shards and retains both camera keys.

```bash
python3 - <<'PY'
import json
import os
from pathlib import Path

models = Path("artifacts/models")
source = models / "GR00T-N1.7-LIBERO/libero_10"
overlay = models / "groot-libero-twocam"
overlay.mkdir()
for path in source.iterdir():
    if path.name not in {"config.json", "processor_config.json", ".cache"}:
        (overlay / path.name).symlink_to(os.path.relpath(path, overlay))

backbone = "/comparison/artifacts/models/nvidia/Cosmos-Reason2-2B"
config = json.loads((source / "config.json").read_text())
processor = json.loads((source / "processor_config.json").read_text())
assert config["num_inference_timesteps"] == 4
kwargs = processor["processor_kwargs"]
video = kwargs["modality_configs"]["libero_sim"]["video"]
assert video["modality_keys"] == ["image", "wrist_image"] and video["delta_indices"] == [0]
config["model_name"] = kwargs["model_name"] = backbone
for name, data in [("config.json", config), ("processor_config.json", processor)]:
    (overlay / name).write_text(json.dumps(data, indent=2))
print("Cameras:", video["modality_keys"], "history indices:", video["delta_indices"])
PY
```

Expected: `Cameras: ['image', 'wrist_image'] history indices: [0]`.

### Step 5. Build the simulator container and verify GR00T inference

The derived image adds the LIBERO simulator to the pinned FlashRT image. Run PyTorch, FlashRT FP8, and FlashRT NVFP4 in separate containers with the same prepared inputs.

```bash
docker build --build-arg BASE_IMAGE="$FLASHRT_IMAGE"   -f Dockerfile.thor -t flashrt-gr00t-thor:local scripts

run_gr00t() {
  docker run --rm --pull never --network none --runtime nvidia --gpus all     --shm-size=8g -v "$PWD:/comparison" flashrt-gr00t-thor:local "$@"
}
run_gr00t scripts/check_simulator_imports.py

checkpoint=/comparison/artifacts/models/groot-libero-twocam
isaac=/comparison/vendor/Isaac-GR00T
run_gr00t compare_latency.py prepare --checkpoint "$checkpoint" --output artifacts/latency
run_gr00t compare_latency.py measure torch --checkpoint "$checkpoint"   --source "$isaac" --output artifacts/latency
run_gr00t compare_latency.py measure flashrt-fp8 --checkpoint "$checkpoint" --output artifacts/latency
run_gr00t compare_latency.py measure flashrt --checkpoint "$checkpoint" --output artifacts/latency
run_gr00t compare_latency.py summarize --output artifacts/latency
```

The simulator check should find ten tasks. Each timed policy returns finite actions with shape `[1, 16, 7]`. The summary checks the preprocessed inputs and writes `artifacts/latency/latency.json` with 900 timings per backend, median and P95, and per-task action error against PyTorch. For a quick check, add `--smoke` to `prepare` and use a separate output directory throughout. Smoke mode times three calls per backend on one task.

### Step 6. Run a GR00T LIBERO-10 rollout

This optional simulation test scores all 500 episodes per backend for one seed. It takes several hours on one Thor.

```bash
captures=/comparison/artifacts/captures/libero-suite
run_gr00t -m groot_compare.libero_suite calibrate   --output artifacts/rollouts/setup --checkpoint "$checkpoint" --source-dir "$isaac"   --calibration-dir "$captures" --seed 20261026

run_round() (
  set -e
  seed="$1"
  output="artifacts/rollouts/seed-$seed"
  for task in {0..9}; do
    for backend in torch flashrt; do
      run_gr00t -m groot_compare.libero_suite "$backend" "$task"         --output "$output" --seed "$seed" --checkpoint "$checkpoint"         --source-dir "$isaac" --calibration-dir "$captures"
    done
  done
)
run_round 20261026
```

Look for ten completed `results.json` files per backend, each with 50 episodes. The runner executes eight actions per decision, uses five settling steps, and allows up to 720 control steps. FlashRT reuses one reserved calibration observation per task, separate from the 50 scored states.

To match the ten-round seed list, repeat `run_round` with `20261027 20261028 20261029 20261030 20261102 20261103 20261104 20261105 20261106`.

## Troubleshooting

| Symptom | Check |
| --- | --- |
| Latency is higher than expected | Verify MAXN, an idle GPU, and matching min and max clocks with `sudo jetson_clocks --show`. The GR00T run fixed CPU, GPU GPC, and EMC at 2.601, 1.575, and 4.266 GHz. |
| π0.5 checkpoint is missing normalization stats | Copy the checkpoint's `assets` directory into the converted checkpoint before launching the benchmark. |
| Hugging Face returns 401 or 403 | Accept the Cosmos model terms and check `.hf/bin/hf auth whoami` on the host. |
| GR00T backbone fails to load offline | Check the `nvidia/Cosmos-Reason2-2B` directory and bind mount used by the checkpoint overlay. |
| Simulator cannot initialize EGL | Check the NVIDIA Container Toolkit and container graphics capability. Run `scripts/check_simulator_imports.py` before the benchmark. |

After benchmarking, restore the clock settings saved in Step 1 on the host.

```bash
sudo jetson_clocks --restore "$clock_settings"
```

## References

- [FlashRT on Thor source and Docker guides](https://github.com/flashrt-project/FlashRT/tree/main/docs/thor)
- [Physical Intelligence OpenPI](https://github.com/Physical-Intelligence/openpi)
- [NVIDIA Isaac GR00T](https://github.com/NVIDIA/Isaac-GR00T)
- Jetson AI Lab deployment guides for [OpenPi π0.5](https://www.jetson-ai-lab.com/tutorials/openpi_on_thor/) and [Isaac GR00T N1.7](https://www.jetson-ai-lab.com/tutorials/groot_n17_on_thor/)
