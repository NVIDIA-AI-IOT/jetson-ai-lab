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

[FlashRT](https://github.com/flashrt-project/FlashRT) is a high-performance realtime inference engine with model- and hardware-specific optimizations across kernels, pipelines, and cross-layer dataflow. It supports lightweight direct deployment and easy integration with TensorRT, vLLM, SGLang, and custom pipelines.

This tutorial runs OpenPI π0.5 and Isaac GR00T N1.7 on Jetson AGX Thor using LIBERO checkpoints. It covers FP8 and NVFP4 latency, numerical agreement with PyTorch, and closed-loop task success.

## Prerequisites

- Jetson AGX Thor with **JetPack 7.2 / Jetson Linux R39**, Docker, and NVIDIA Container Toolkit. [Jetson setup guide](https://www.jetson-ai-lab.com/tutorials/getting-started-with-jetson/)
- Allow at least **80 GB free** if you plan to keep both models, the containers, and the temporary π0.5 conversion files.
- For GR00T, accept the terms for [NVIDIA Cosmos-Reason2-2B](https://huggingface.co/nvidia/Cosmos-Reason2-2B) on Hugging Face.

## Step 1. Set up Jetson Thor

Run these commands on the host in Bash. Use an idle GPU for benchmarking. Set MAXN and lock the clocks before measuring latency. On the reference kit, MAXN is mode 0.

```bash
sudo apt-get update
sudo apt-get install -y ca-certificates curl git python3-venv wget
cat /etc/nv_tegra_release
docker --version
nvidia-smi
sudo nvpmodel -q
```

Optional: To restore the original clock settings later, run `sudo jetson_clocks --store "$HOME/jetson-clocks.conf"` before locking the clocks.

```bash
sudo nvpmodel -m 0
sudo jetson_clocks
sudo jetson_clocks --show

export FLASHRT_IMAGE=ghcr.io/flashrt-project/flashrt-thor:thor-v0.2.0
mkdir -p flashrt-thor
cd flashrt-thor
docker pull "$FLASHRT_IMAGE"
git init -q FlashRT
git -C FlashRT remote add origin https://github.com/flashrt-project/FlashRT.git
git -C FlashRT sparse-checkout set examples/thor/libero
git -C FlashRT fetch --depth 1 --filter=blob:none origin 1dcf71f378f076de80d1ed8d0221a8d6a060ad93
git -C FlashRT checkout --detach FETCH_HEAD
export RUNNER="$PWD/FlashRT/examples/thor/libero"
```

Keep this host shell open. The commands below use `FLASHRT_IMAGE` for inference and `RUNNER` for the [FlashRT evaluation scripts](https://github.com/flashrt-project/FlashRT/tree/1dcf71f378f076de80d1ed8d0221a8d6a060ad93/examples/thor/libero).

## OpenPI Pi0.5

FlashRT loads the official `pi05_libero` weights. The run uses the scene and wrist views, ten denoising steps, and ten actions per output chunk.

### Performance on Thor

| Runtime | Median | P95 |
| --- | ---: | ---: |
| OpenPI BF16 (compiled) | 131.25 ms | 131.73 ms |
| FlashRT FP8 | 40.60 ms | 40.73 ms |
| **FlashRT NVFP4** | **20.40 ms** | **20.61 ms** |

![Median π0.5 latency on Jetson AGX Thor](/code-samples/flashrt-on-thor/pi05-latency.svg)

Each timing run uses eight dual-camera LIBERO observations, 200 warmup calls, and 1,000 measured batch-one calls. Step 3 times OpenPI with `torch.compile` in `max-autotune` mode. For the numerical check, the image’s `--mode reference` runs OpenPI with compilation disabled.

Against the local OpenPI reference used for the numerical check, mean action cosine is **0.999905** for FP8 and **0.999707** for NVFP4.

### LIBERO-10 task success

| Backend | Successes / episodes | Mean ± run-to-run SD |
| --- | ---: | ---: |
| OpenPI BF16 (compiled) | 4,593 / 5,000 | 91.86% ± 1.01 pp |
| FlashRT NVFP4 on Thor | 4,712 / 5,000 | **94.24% ± 0.99 pp** |

Both runtimes used the same ten evaluation seeds (21–30) and 500 episodes per seed, with 50 fixed initial states per task. The rollout used two cameras, five-action replanning, ten settling steps, a 520-step limit, and clipping before quantile action decoding. SD is the sample standard deviation across rounds, in percentage points. The OpenPI authors separately report 92.4% for this checkpoint.

### Step 2. Download and convert the OpenPI checkpoint

From the host directory created in Step 1, start the FlashRT container. Mount the model and output directories so files survive after it exits.

```bash
mkdir -p pi05/models pi05/results
docker run --rm -it --runtime=nvidia --gpus all --shm-size=8g \
  -v "$PWD/pi05/models:/models" -v "$PWD/pi05/results:/results" "$FLASHRT_IMAGE"
```

Set the paths inside the container. If you already have the official converted weights, mount them under `/models`, set `PI05` to their directory, and skip the conversion. The checkpoint should contain `model.safetensors`, `config.json`, and `assets/physical-intelligence/libero/norm_stats.json`.

```bash
cd /opt/FlashRT
export REF=/opt/reference PI05=/models/pi05-openpi
```

To download and convert the official checkpoint, run the following inside the container.

```bash
export OPENPI_DATA_HOME=/models/openpi-cache
JAX_CHECKPOINT="$("$REF/openpi-venv/bin/python" -c \
  'from openpi.shared import download; print(download.maybe_download("gs://openpi-assets/checkpoints/pi05_libero"))')"

"$REF/openpi-venv/bin/python" "$REF/openpi/examples/convert_jax_model_to_pytorch.py" \
  --config-name pi05_libero --checkpoint-dir "$JAX_CHECKPOINT" \
  --output-path "$PI05" --precision bfloat16
mkdir -p "$PI05/assets"
cp -a "$JAX_CHECKPOINT/assets/." "$PI05/assets/"
```

### Step 3. Run and verify OpenPI inference

The script and tokenizer ship in the image. It uses eight bundled LIBERO observations to calibrate FlashRT and check action outputs against OpenPI with a fixed seed per observation.

```bash
"$REF/openpi-venv/bin/python" examples/thor/pi05.py --checkpoint "$PI05" \
  --mode reference --warmup 1 --iters 1 --output /results/pi05-reference.npz

for mode in fp8 fp4; do
  python examples/thor/pi05.py --checkpoint "$PI05" --mode "$mode" \
    --warmup 200 --iters 1000 --reference /results/pi05-reference.npz \
    --output "/results/pi05-$mode.npz" || break
done
```

Check `pi05-fp8.json` and `pi05-fp4.json` in `/results`. Both should report `"passed": true`. The script checks for finite actions of shape `[8, 10, 7]`, mean cosine ≥ 0.999, worst-case cosine ≥ 0.995, and zero gripper-sign disagreements. Expect roughly **40–41 ms** for FP8 and **20–21 ms** for NVFP4 on the measured kit. Run `exit` to return to the host before continuing. [FlashRT π0.5 source installation and Python API](https://github.com/flashrt-project/FlashRT/blob/main/docs/thor/pi05.md)

#### Time the compiled OpenPI baseline

From `flashrt-thor` on the host, build the JAL OpenPI environment and export the eight observations from the FlashRT image. The runner uses the same converted checkpoint and enables OpenPI’s `max-autotune` setting. The first call compiles the model.

```bash
cd pi05
docker run --rm --entrypoint cat "$FLASHRT_IMAGE" /opt/FlashRT/examples/thor/assets/pi05_libero.npz > input.npz
git clone https://github.com/Physical-Intelligence/openpi.git
(
  set -e
  cd openpi
  git checkout --detach 15a9616a00943ada6c20a0f158e3adb39df2ccac
  git submodule update --init --recursive
  curl -fL https://www.jetson-ai-lab.com/code-samples/openpi_on_thor/download.sh -o download.sh
  bash download.sh
  docker build -t openpi-pi0.5:l4t-jp7.2 -f deployment_scripts/thor.Dockerfile .
)
bash "$RUNNER/policy.sh" benchmark
```

Expect `OpenPI max-autotune: median 131.25 ms, P95 131.73 ms` on the reference kit. The runner applies JAL’s attention-mask dtype fix and times 1,000 synchronized calls after warmup.

#### Evaluate π0.5 on LIBERO-10

To skip rollouts, run `cd ..` and continue to [GR00T](#isaac-gr00t-n17). Otherwise, from `flashrt-thor/pi05`, install the simulator in an isolated host environment. The policy runs in its own container. Both policies use the same scene and wrist camera setup, task text without state tokens, and per-decision noise seeds. OpenPI receives a zero state placeholder. Both decoders clip normalized actions to `[-1, 1]` before quantile unnormalization.

```bash
sudo apt-get install -y libegl1 libgl1 libglfw3 libosmesa6
git clone https://github.com/Lifelong-Robot-Learning/LIBERO.git
git -C LIBERO checkout --detach 8f1084e3132a39270c3a13ebe37270a43ece2a01
python3 -m venv .sim
.sim/bin/pip install torch==2.6.0 --index-url https://download.pytorch.org/whl/cpu
.sim/bin/pip install numpy==1.26.4 mujoco==3.1.6 robosuite==1.4.1 bddl==1.0.1 \
  gym==0.26.2 opencv-python==4.11.0.86 easydict pyyaml h5py future tqdm matplotlib hydra-core packaging
export LIBERO_CONFIG_PATH="$PWD/config" MUJOCO_GL=egl PYOPENGL_PLATFORM=egl
mkdir -p "$LIBERO_CONFIG_PATH" LIBERO/datasets
base="$PWD/LIBERO/libero/libero"
cat > "$LIBERO_CONFIG_PATH/config.yaml" <<EOF
benchmark_root: $base
bddl_files: $base/bddl_files
init_states: $base/init_files
assets: $base/assets
datasets: $PWD/LIBERO/datasets
EOF
```

For a quick check, run one episode per backend. Each command prints the task, trial and success flag. A failed task still counts as a completed episode. Smoke runs leave the scored results untouched.

```bash
for backend in openpi flashrt; do
  PYTHONPATH="$PWD/LIBERO" .sim/bin/python "$RUNNER/pi05_rollout.py" "$backend" 21 --smoke
done
```

For the full evaluation, run 10 seeds with 500 episodes per seed and backend.

```bash
(
  set -e
  export PYTHONPATH="$PWD/LIBERO"
  for seed in {21..30}; do
    for backend in openpi flashrt; do
      .sim/bin/python "$RUNNER/pi05_rollout.py" "$backend" "$seed"
    done
  done
)
python3 "$RUNNER/summarize.py" pi05 rollouts
cd ..
```

For a single full round, use `for seed in 21; do`. The summary checks all 50 initial states per task and reports the mean and sample standard deviation across seeds.

```text
openpi: 4593/5000, 91.86% ± 1.01 pp
flashrt: 4712/5000, 94.24% ± 0.99 pp
```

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

From the host's `flashrt-thor` directory, copy the GR00T evaluation scripts from the official FlashRT checkout in Step 1. Then fetch the simulator source and download the model and backbone from Hugging Face.

```bash
mkdir -p gr00t
cd gr00t
cp -R "$RUNNER/gr00t/groot_compare" "$RUNNER/gr00t/scripts" .

mkdir -p vendor artifacts/models/nvidia
GIT_LFS_SKIP_SMUDGE=1 git clone https://github.com/NVIDIA/Isaac-GR00T.git vendor/Isaac-GR00T
GIT_LFS_SKIP_SMUDGE=1 git -C vendor/Isaac-GR00T checkout --detach 9c7e746b2cd37a810070a98ef41d290a07e806c2
git -C vendor/Isaac-GR00T submodule update --init --depth 1 external_dependencies/LIBERO

python3 -m venv .hf
.hf/bin/pip install huggingface_hub==1.8.0
.hf/bin/hf auth login
.hf/bin/hf download nvidia/GR00T-N1.7-LIBERO \
  --revision 2ea293aa20ba7cf5bbf3ba17a5fbcb1a01cbfe21 \
  --include 'libero_10/*' --local-dir artifacts/models/GR00T-N1.7-LIBERO
.hf/bin/hf download nvidia/Cosmos-Reason2-2B \
  --revision 9ce19a195e423419c349abfc86fd07178b230561 \
  --local-dir artifacts/models/nvidia/Cosmos-Reason2-2B
```

Create a local overlay for offline use. The helper checks both camera keys and the four denoising steps, links the weight shards, and points the configuration copies at the local Cosmos backbone.

```bash
python3 "$RUNNER/compare_latency.py" checkpoint
```

Expected: `Cameras: ['image', 'wrist_image'] history indices: [0]`.

### Step 5. Build the simulator container and verify GR00T inference

Build FlashRT’s LIBERO image first. The tutorial layer adds Gymnasium and selects EGL for rendering. Run PyTorch, FlashRT FP8, and FlashRT NVFP4 in separate containers with the same prepared inputs.

```bash
docker build --build-arg BASE_IMAGE="$FLASHRT_IMAGE" \
  --build-arg SIM_PYTHON=/opt/reference/groot-venv/bin/python \
  -f scripts/Dockerfile.libero -t flashrt-libero:local scripts
docker build -f "$RUNNER/Dockerfile" -t flashrt-gr00t-thor:local scripts

run_gr00t() {
  docker run --rm --pull never --network none --runtime nvidia --gpus all \
    --shm-size=8g -v "$PWD:/comparison" -v "$RUNNER:/runner:ro" flashrt-gr00t-thor:local "$@"
}
run_gr00t scripts/check_simulator_imports.py

checkpoint=/comparison/artifacts/models/groot-libero-twocam
isaac=/comparison/vendor/Isaac-GR00T
run_gr00t /runner/compare_latency.py prepare --checkpoint "$checkpoint" --output artifacts/latency
run_gr00t /runner/compare_latency.py measure torch --checkpoint "$checkpoint" \
  --source "$isaac" --output artifacts/latency
run_gr00t /runner/compare_latency.py measure flashrt-fp8 --checkpoint "$checkpoint" --output artifacts/latency
run_gr00t /runner/compare_latency.py measure flashrt --checkpoint "$checkpoint" --output artifacts/latency
run_gr00t /runner/compare_latency.py summarize --output artifacts/latency
```

The simulator check should find ten tasks. Each policy returns finite actions with shape `[1, 16, 7]`. Open `artifacts/latency/latency.json` and check these fields.

| Field | Expected result |
| --- | --- |
| `matched_processed_inputs` | `true` across all three backends |
| `results` | 900 calls per backend, with median and P95 latency in milliseconds |
| `action_agreement` | One comparison against PyTorch per task and precision. On the reference kit, all six cosine scores exceeded 0.999. |

For a quick check, add `--smoke` to `prepare` and use a separate output directory throughout. Smoke mode times three calls per backend on one task.

### Step 6. Run a GR00T LIBERO-10 rollout

Calibrate once per task, then reuse those captures across all ten seeds. Each round scores 500 episodes per backend. To try one round, run `run_round 20261026` in place of the seed loop.

```bash
captures=/comparison/artifacts/captures/libero-suite
run_gr00t -m groot_compare.libero_suite calibrate \
  --output artifacts/rollouts/setup --checkpoint "$checkpoint" --source-dir "$isaac" \
  --calibration-dir "$captures" --seed 20261026

run_round() (
  set -e
  seed="$1"
  output="artifacts/rollouts/seed-$seed"
  for task in {0..9}; do
    for backend in torch flashrt; do
      run_gr00t -m groot_compare.libero_suite "$backend" "$task" \
        --output "$output" --seed "$seed" --checkpoint "$checkpoint" \
        --source-dir "$isaac" --calibration-dir "$captures"
    done
  done
)
for seed in {20261026..20261030} {20261102..20261106}; do
  run_round "$seed" || break
done
python3 "$RUNNER/summarize.py" groot artifacts/rollouts
```

The policy executes eight actions per decision after five settling steps, with a 720-step limit. The summary reads ten `results.json` files per seed and backend, checks state coverage and recomputes the totals.

```text
torch: 4457/5000, 89.14% ± 1.57 pp
flashrt: 4463/5000, 89.26% ± 1.01 pp
```

## Troubleshooting

| Symptom | Check |
| --- | --- |
| Latency is higher than expected | Verify MAXN, an idle GPU, and matching min and max clocks with `sudo jetson_clocks --show`. The GR00T run fixed CPU, GPU GPC, and EMC at 2.601, 1.575, and 4.266 GHz. |
| π0.5 checkpoint is missing normalization stats | Copy the checkpoint's `assets` directory into the converted checkpoint before launching the benchmark. |
| Hugging Face returns 401 or 403 | Accept the Cosmos model terms and check `.hf/bin/hf auth whoami` on the host. |
| GR00T backbone fails to load offline | Check the `nvidia/Cosmos-Reason2-2B` directory and bind mount used by the checkpoint overlay. |
| Simulator cannot initialize EGL | Check the NVIDIA Container Toolkit and container graphics capability. Run `scripts/check_simulator_imports.py` before the benchmark. |

If you saved the clocks in Step 1, restore them on the host after benchmarking.

```bash
sudo jetson_clocks --restore "$HOME/jetson-clocks.conf"
```

## References

- [FlashRT](https://github.com/flashrt-project/FlashRT) · [Jetson Thor Docker guide](https://github.com/flashrt-project/FlashRT/blob/main/docker/README.md#thor)
- [GR00T evaluation scripts in FlashRT](https://github.com/flashrt-project/FlashRT/tree/1dcf71f378f076de80d1ed8d0221a8d6a060ad93/examples/thor/libero/gr00t)
- [FlashRT on Thor source and Docker guides](https://github.com/flashrt-project/FlashRT/tree/main/docs/thor)
- [Physical Intelligence OpenPI](https://github.com/Physical-Intelligence/openpi) · [LIBERO results](https://github.com/Physical-Intelligence/openpi/blob/main/examples/libero/README.md#results)
- [NVIDIA Isaac GR00T](https://github.com/NVIDIA/Isaac-GR00T)
- Jetson AI Lab deployment guides for [OpenPi π0.5](https://www.jetson-ai-lab.com/tutorials/openpi_on_thor/) and [Isaac GR00T N1.7](https://www.jetson-ai-lab.com/tutorials/groot_n17_on_thor/)
