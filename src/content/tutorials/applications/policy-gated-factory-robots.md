---
title: "Policy-Gated Robot Orchestration on Jetson AGX Thor"
description: "An end-to-end reference for robot task orchestration in Isaac Sim, coordinated by Jetson AGX Thor."
category: "Applications"
section: "Robotics"
order: 5
tags: ["jetson-thor", "robotics", "isaac-sim", "groot", "ros2", "vlm"]
hero_image: "https://raw.githubusercontent.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/32f4c6678520e3706cd09351ce21584ab73ec442/docs/images/isaac-sim/cell-overview.jpg"
authors:
  - name: "Mainak Mallick"
    github: "mmallick-nv"
---

## Overview

The Policy-Gated Factory Robot Orchestrator (PGFR) connects an AI agent to a simulated factory cell. The agent uses natural-language instructions, camera observations, and execution feedback to coordinate robot tasks. PGFR checks whether each requested action is permitted, sends the command to the cell, and verifies the result. [Reference project][repo]

This tutorial covers the deployment on Jetson AGX Thor and an RTX workstation. You will prepare a trained GR00T policy, start the orchestration services, and use the operator console to initialize the scene. You will then run the reference workflow and inspect its execution records and camera frames to verify completion.

The reference task combines object sorting and tote delivery. Two Franka arms load one tote each, and an autonomous mobile robot (AMR) transports the loaded totes to a receiving rack.

<figure>
  <img class="tutorial-img"
    src="https://raw.githubusercontent.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/32f4c6678520e3706cd09351ce21584ab73ec442/docs/images/pgfr-project-video-preview.gif"
    alt="Factory sorting and tote delivery in Isaac Sim." />
  <figcaption>Reference mission in the PGFR Console and Isaac Sim, showing object sorting followed by tote delivery (3× playback).</figcaption>
</figure>

## Architecture

**Jetson AGX Thor** runs the orchestration services, the perception vision-language model (VLM), and two GR00T policy processes. **The RTX workstation** runs Isaac Sim, including the robots, cameras, and action executors. The agent accesses its reasoning model through a configured API endpoint.

<img class="tutorial-img" src="https://raw.githubusercontent.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/32f4c6678520e3706cd09351ce21584ab73ec442/docs/images/reference-architecture.png" alt="Architecture showing orchestration, perception, and GR00T inference on Jetson AGX Thor connected to Isaac Sim on an RTX workstation." loading="lazy" />

PGFR Spine manages the connection between the agent and the simulated cell. It checks action requests against the configured policy and sends accepted commands through ROS 2. After execution, it checks the robot result and scene state. Visual verification uses a new camera frame to check whether the requested outcome is visible. The mission journal stores the action, result, and image evidence for review.

GR00T, a vision-language-action model, generates the learned actions for the two Franka arms. Each arm has a separate policy process, and both processes load the same checkpoint. The AMR uses scripted control for tote transport. [Architecture and mission flow][architecture]

## Prerequisites

| System | Requirements |
| --- | --- |
| Jetson control host | Jetson AGX Thor, Ubuntu 24.04 (aarch64), CUDA 13, Python 3.12, ROS 2 Jazzy, Docker with the NVIDIA runtime, and user systemd. |
| RTX simulation host | An x86_64 Ubuntu 24.04 workstation with a supported NVIDIA RTX GPU, driver, Docker, NVIDIA Container Toolkit, and a local X11 session with `xauth`. |
| Training environment | An x86 GPU environment with Python 3.11 and the CUDA 12.8 toolkit, including `nvcc`. Use the separate GR00T training environment from the fine-tuning recipe. |
| Operator computer | A browser and an SSH client. The operator needs SSH access to Thor. The RTX bridge also needs passwordless SSH from RTX to Thor. |

Use the same project revision on both hosts and allow ROS 2 Fast DDS traffic between them on a trusted network. Model access is required for the GR00T base model, the runtime backbone, the perception VLM, and a Chat endpoint that supports tool calls. [Host requirements][install] · [Model access and credentials][providers]

<blockquote style="quotes: none;">
  <p><strong>Simulator version and validation.</strong> The GR00T deployment uses Isaac Sim 6.0.0-dev2 with local X11 rendering. The project records a complete mission on an earlier source revision. Repeat the acceptance procedure for your installation and checkpoint. Confirm access to the pinned development image before training.</p>
</blockquote>

An optional **RTX-only baseline** uses scripted actions with Isaac Sim 6.0.1 and WebRTC. Its acceptance test checks 15 ROS 2 streams, executes one pick-and-place action, and resets the scene. A successful test prints `PGFR_ISAAC_WORKSTATION_ACCEPTANCE_PASS`. Stop this baseline before starting the GR00T deployment. [Scripted workstation instructions][scripted] · [Validation status][coverage]

### Get the source

Use Bash for the commands below. On **Thor and RTX**, clone the repository and select the source revision used by this tutorial. If training uses a third computer, prepare the same checkout there before Step 1.

```bash
(
set -euo pipefail
cd ~
VALIDATED_COMMIT=32f4c6678520e3706cd09351ce21584ab73ec442
[[ "$VALIDATED_COMMIT" =~ ^[0-9a-f]{40}$ ]] || {
  echo 'replace VALIDATED_COMMIT with the published 40-character commit ID' >&2
  exit 1
}
git ls-remote \
  https://github.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference.git \
  HEAD
git clone https://github.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference.git
cd ~/Policy-Gated-Factory-Robot-Orchestrator-Reference
git checkout --detach "$VALIDATED_COMMIT"
test "$(git rev-parse HEAD)" = "$VALIDATED_COMMIT"
test -z "$(git status --porcelain=v1 --untracked-files=all)"
)
```

These commands are the source-checkout part of the installation guide, with `VALIDATED_COMMIT` set to `32f4c6678520e3706cd09351ce21584ab73ec442`. They check the selected revision and confirm that the checkout has no local changes. After Step 1, use the complete Thor and RTX setup blocks in Step 2. Each block enters this checkout before running the installation commands.

## Step 1. Prepare the GR00T checkpoint

The repository provides dataset capture tools, a fine-tuning recipe, and checkpoint export tools. The deployment requires a checkpoint trained on your demonstrations with matching robot and camera configurations. Follow the linked procedures to prepare and evaluate that checkpoint before installing the arm services.

1. **Create the dataset.** Record demonstrations in the reference scene with synchronized camera frames, measured robot states, and applied actions. Convert the recordings to the native DROID format used by the training pipeline. [Dataset creation][dataset]
2. **Fine-tune and evaluate GR00T.** Train on the converted dataset, then test the checkpoint in the matching scene. Evaluate each arm across the required objects and layouts, including grasp, release, and final placement. [Fine-tuning recipe][training] · [Policy evaluation][evaluation]
3. **Export the checkpoint.** Copy the complete export to Thor, including the weights, `pgfr_checkpoint.json`, and `SHA256SUMS`. The metadata records the checkpoint identity and training data source. The checksums verify file integrity after transfer. [Export and transfer instructions][export]

## Step 2. Install the orchestration services and simulator

Complete the following procedures in order. The Thor and RTX setup blocks use the existing checkout from Prerequisites. They retain the repository's commands, with the pinned commit filled in and the completed clone command removed.

### Install the Thor services

On **Thor**, complete the platform and Docker GPU checks in the [control-host installation guide][thor]. Confirm that the GPU check reports `GPU 0: NVIDIA Thor`. Then run this complete setup block to install the host dependencies, native GR00T runtime, and PGFR services:

```bash
(
set -euo pipefail
cd ~
VALIDATED_COMMIT=32f4c6678520e3706cd09351ce21584ab73ec442
[[ "$VALIDATED_COMMIT" =~ ^[0-9a-f]{40}$ ]] || {
  echo 'replace VALIDATED_COMMIT with the published 40-character commit ID' >&2
  exit 1
}
git ls-remote \
  https://github.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference.git \
  HEAD
cd ~/Policy-Gated-Factory-Robot-Orchestrator-Reference
git checkout --detach "$VALIDATED_COMMIT"
test "$(git rev-parse HEAD)" = "$VALIDATED_COMMIT"
test -z "$(git status --porcelain=v1 --untracked-files=all)"
ops/install-brain-host-prereqs.sh
ops/prepare-groot-runtime.sh --install
ops/bootstrap-brain.sh --check
ops/bootstrap-brain.sh --install
)
```

On **Thor**, enter the repository checkout before configuring Chat and preparing the models:

```bash
cd "$HOME/Policy-Gated-Factory-Robot-Orchestrator-Reference"
```

Configure the Chat endpoint and model ID, then test a completion with your provider credential. [Model providers][providers] · [Provider completion test][completion]

### Prepare the Thor models

Authenticate to Hugging Face with access to `nvidia/Cosmos-Reason2-2B`. Verify your checkpoint, download the pinned backbone, install both arm profiles, and pull the pinned perception container. Use the checkpoint export path consistently in the service configuration. [Model installation][models]

### Prepare the RTX host

On **RTX**, complete the host prerequisites and GPU-container check linked from the [simulation-host installation guide][rtx]. Run the following block from the local X11 session. Replace `YOUR_THOR_USER@YOUR_THOR_IP` with your Thor login. The block checks SSH access from a user systemd service, pulls the pinned Isaac Sim image, prepares the scripts directory, and checks the host configuration.

```bash
(
set -euo pipefail
cd ~
VALIDATED_COMMIT=32f4c6678520e3706cd09351ce21584ab73ec442
[[ "$VALIDATED_COMMIT" =~ ^[0-9a-f]{40}$ ]] || {
  echo 'replace VALIDATED_COMMIT with the published 40-character commit ID' >&2
  exit 1
}
cd ~/Policy-Gated-Factory-Robot-Orchestrator-Reference
git checkout --detach "$VALIDATED_COMMIT"
test "$(git rev-parse HEAD)" = "$VALIDATED_COMMIT"
test -z "$(git status --porcelain=v1 --untracked-files=all)"
THOR_SSH=YOUR_THOR_USER@YOUR_THOR_IP
install -d -m 0700 "$HOME/.ssh"
if [ ! -f "$HOME/.ssh/id_ed25519" ]; then
  ssh-keygen -t ed25519 -N '' -f "$HOME/.ssh/id_ed25519" \
    -C 'Policy-Gated Factory Robot Orchestrator Reference simulation-to-Thor bridge'
fi
ssh "$THOR_SSH" true                    # review the host key out of band
ssh-copy-id -i "$HOME/.ssh/id_ed25519.pub" "$THOR_SSH"
ssh -o BatchMode=yes "$THOR_SSH" true   # must succeed without a prompt
systemd-run --user --wait --pipe --collect \
  /usr/bin/ssh -o BatchMode=yes "$THOR_SSH" true
LOCAL_COMMIT="$(git rev-parse HEAD)"
REMOTE_COMMIT="$(ssh "$THOR_SSH" \
  'git -C ~/Policy-Gated-Factory-Robot-Orchestrator-Reference rev-parse HEAD')"
test "$LOCAL_COMMIT" = "$REMOTE_COMMIT"
REMOTE_DIRTY="$(ssh "$THOR_SSH" \
  'git -C ~/Policy-Gated-Factory-Robot-Orchestrator-Reference status --porcelain=v1 --untracked-files=all')"
test -z "$REMOTE_DIRTY"
: "${DISPLAY:?run from the workstation X11 owner session}"
docker pull --platform linux/amd64 nvcr.io/nvidia/isaac-sim:6.0.0-dev2@sha256:c3e7bef5b2bfdb9972807c34195206078372bf8c6cff79716be130a3fe3e9ce9
export PGFR_GROOT_ISAAC_ROOT="${XDG_DATA_HOME:-$HOME/.local/share}/policy-gated-factory-robot-orchestrator-reference/isaac-sim-groot"
export PGFR_GROOT_ISAAC_MOUNT="$PGFR_GROOT_ISAAC_ROOT/scripts"
ops/isaac-sim-workstation.sh --prepare \
  --root "$PGFR_GROOT_ISAAC_ROOT" \
  --container isaac-sim
PGFR_ISAAC_IMAGE=nvcr.io/nvidia/isaac-sim:6.0.0-dev2 \
PGFR_ISAAC_IMAGE_DIGEST=sha256:c3e7bef5b2bfdb9972807c34195206078372bf8c6cff79716be130a3fe3e9ce9 \
ops/check-sim-host.sh --profile x11 --mount "$PGFR_GROOT_ISAAC_MOUNT" \
  --state-root "$PGFR_GROOT_ISAAC_ROOT"
)
```

Then complete the peer-scoped Fast DDS firewall configuration in the [same guide][rtx]. Apply the documented rules for the active firewall on each host.

### Install the bridge and reference cell on RTX

With Isaac Sim stopped, copy the checkpoint metadata and checksum manifest from Thor. Install the bridge and cell with the matching checkpoint path. The bridge connects the simulator to the policy processes on Thor. [Bridge and cell installation][bridge]

## Step 3. Start and validate the deployment

Start the inference services before the simulator and orchestration services. On **Thor**, start both GR00T policy processes and the perception VLM, then check VLM readiness.

```bash
cd "$HOME/Policy-Gated-Factory-Robot-Orchestrator-Reference"
systemctl --user start pgfr-groot-shared-stack.target
systemctl --user start pgfr-perception-vlm.service
ops/launch-perception-vlm.sh --check
```

On **RTX**, follow the startup guide to check X11 access, start the bridge, and launch Isaac Sim from the local desktop. Review the Isaac Sim terms before passing `--accept-eula`. Successful startup requires both `PGFR_GROOT_RUNTIME_READY` and `STARTUP_DONE full_scene+runner` in the log. [RTX startup commands][start]

On **Thor**, from the repository checkout, start the remaining PGFR services and run the deployment check.

```bash
ops/thor-deploy.sh --start all
ops/thor-deploy.sh --check
```

Before running a mission, check that Thor receives current simulator data and that the PGFR interfaces pass their conformance tests.

| Check | Expected result |
| --- | --- |
| [Read the live ROS 2 graph and floor state][ros] | One publisher on `/pgfr/floor_state`, one subscriber on `/pgfr/command`, a fresh floor-state message, and the required camera topics. |
| [Run the two conformance checks][conformance] | PGFR Spine reports `CERTIFIED: 9/9`. The Model Context Protocol (MCP) check reports `CERTIFIED: 11/11`. |

## Step 4. Open the console and initialize the scene

The operator console provides Chat, camera inspection, mission history, and system status. On the **operator computer**, open an SSH tunnel to the Console and Chat services on Thor. Replace `YOUR_THOR_USER@YOUR_THOR_IP` with your Thor login and keep the tunnel open while using the console.

```bash
THOR_SSH=YOUR_THOR_USER@YOUR_THOR_IP
ssh -N -o ExitOnForwardFailure=yes \
  -L 127.0.0.1:8600:127.0.0.1:8600 \
  -L 127.0.0.1:8620:127.0.0.1:8620 \
  "$THOR_SSH"
```

1. Open `http://127.0.0.1:8600` and start a new conversation in **Chat**.
2. Enter **Reset the scene**. Wait for the verified result before requesting another action.
3. Confirm the initial layout in Isaac Sim. Each Franka arm should have a red cube, a blue cylinder, and a green brick. Both totes should be on the sorting table. Resolve any reset failure before starting the workflow.

<img class="tutorial-img" src="https://raw.githubusercontent.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/32f4c6678520e3706cd09351ce21584ab73ec442/docs/images/orchestration-console.png" alt="PGFR Console with Chat selected, example commands, and the Reset Scene control." loading="lazy" />

<img class="tutorial-img" src="https://raw.githubusercontent.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/32f4c6678520e3706cd09351ce21584ab73ec442/docs/images/isaac-sim/sorting-stations.jpg" alt="Reference scene with two Franka arms, objects on the staging surface, and divided totes at the front of the sorting table." loading="lazy" />

## Step 5. Run the reference workflow

The `full-groot-dual-tote` workflow provides a fixed sequence for the first acceptance test. It checks the initial layout, then runs six GR00T placements and two scripted tote transfers. A visual check follows each placement and each transfer. This gives nine visual-check steps in total. The runner can retry each visual check once. It does not automatically retry a robot action. Keep parallel dispatch disabled for this run. [Workflow definition][workflow]

<blockquote style="quotes: none;">
  <p><strong>Python validation.</strong> Run the validation commands with <code>PYTHONOPTIMIZE</code> unset or set to <code>0</code>, so Python executes the repository's assertions. This applies to Steps 5 and 6.</p>
</blockquote>

On **Thor**, run the repository's command below once. It submits the workflow, checks the response, and saves the validated mission ID. Keep the terminal open until the command finishes. [Repository mission procedure][serial]

```bash
(
set -euo pipefail
WORKFLOWS_TOKEN="$(sed -n 's/^PGFR_WORKFLOWS_TOKEN=//p' \
  "$HOME/.config/pgfr-spine/workflows.env" | tail -n 1)"
: "${WORKFLOWS_TOKEN:=console}"
curl --fail-with-body --silent --show-error \
  --output /tmp/pgfr-reference-mission-response.json \
  -X POST \
  http://127.0.0.1:8610/api/workflows/full-groot-dual-tote/run \
  -H 'Origin: http://127.0.0.1:8600' \
  -H "X-PGFR-Workflows: $WORKFLOWS_TOKEN" \
  -H 'Content-Type: application/json' \
  -d '{"params":{}}'
MISSION_ID="$(
  python3 -c '
import json, re, sys
data = json.load(open(sys.argv[1], encoding="utf-8"))
assert data.get("ok") is True and data.get("degraded") is False, data
assert data.get("workflow") == "full-groot-dual-tote", data
assert data.get("started_steps") == 20, data
timeline = data.get("timeline")
assert isinstance(timeline, list) and len(timeline) == 20, data
dispatches = [step for step in timeline if step.get("tool") == "dispatch_task"]
proofs = [step for step in timeline if step.get("tool") == "check_predicate"]
assert len(dispatches) == 8, dispatches
assert all(step.get("ok") is True and (step.get("response") or {}).get("verified") is True for step in dispatches), dispatches
assert len(proofs) == 9, proofs
assert all(step.get("ok") is True and (step.get("response") or {}).get("answer") == "yes" for step in proofs), proofs
mission_id = data.get("mission_id")
if not isinstance(mission_id, str) or not re.fullmatch(r"wf-full-groot-dual-tote-[0-9a-f]{8}", mission_id):
    raise SystemExit("workflow returned an invalid mission_id")
print(json.dumps(data, indent=2), file=sys.stderr)
print(mission_id)
' /tmp/pgfr-reference-mission-response.json
)"
printf '%s\n' "$MISSION_ID" > /tmp/pgfr-reference-mission-id
unset WORKFLOWS_TOKEN
)
```

Continue only if the complete command succeeds. If it fails or times out, inspect the response, scene state, and mission history before submitting another request. A robot command can execute even when the client loses the response. A saved mission ID from an earlier run does not establish that the current run succeeded.

## Step 6. Verify the mission results

On **Thor**, run the repository's final-state and journal checks below. These check the loaded totes, the saved mission ID, 20 journal operations, eight verified actions, nine successful visual checks, and service health. [Repository final-state procedure][final-state]

```bash
(
  set -euo pipefail
  MISSION_ID="$(cat /tmp/pgfr-reference-mission-id)"
  [[ "$MISSION_ID" =~ ^wf-full-groot-dual-tote-[0-9a-f]{8}$ ]] || {
    echo 'invalid saved mission ID' >&2
    exit 1
  }
curl --fail --silent --show-error \
  --output /tmp/pgfr-final-floor-state.json \
  -X POST http://127.0.0.1:8766/v1/floor-state \
  -H 'Content-Type: application/json' -d '{}'
  python3 -c '
import json, sys
state = json.load(open(sys.argv[1], encoding="utf-8"))
colors = ("red", "blue", "green")
assert state.get("conveyor_1") == [], state
assert state.get("tote_on_rack") is True, state
assert state.get("tote_r_on_rack") is True, state
for tote_name in ("tote", "tote_r"):
    tote = state.get(tote_name)
    assert isinstance(tote, dict), state
    assert all(tote.get(color) == "in" for color in colors), state
print(json.dumps(state, indent=2))
' /tmp/pgfr-final-floor-state.json
curl --fail --silent --show-error \
  --output /tmp/pgfr-reference-mission-detail.json \
  "http://127.0.0.1:8766/v1/missions/$MISSION_ID?limit=100"
  python3 -c '
import json, sys
detail = json.load(open(sys.argv[1], encoding="utf-8"))
mission_id = sys.argv[2]
assert detail.get("mission_id") == mission_id, detail
operations = detail.get("operations")
assert isinstance(operations, list) and len(operations) == 20, detail
assert all(op.get("mission_id") == mission_id for op in operations), detail
dispatches = [op for op in operations if op.get("op") == "dispatch"]
proofs = [op for op in operations if op.get("op") == "verify"]
assert len(dispatches) == 8, dispatches
assert all(op.get("verified") is True and (op.get("result") or {}).get("verified") is True for op in dispatches), dispatches
assert len(proofs) == 9, proofs
assert all((op.get("result") or {}).get("answer") == "yes" for op in proofs), proofs
assert all(str((op.get("result") or {}).get("evidence") or "").strip() for op in proofs), proofs
assert all(str((op.get("result") or {}).get("source_used") or "").strip() for op in proofs), proofs
assert all(str(op.get("request_id") or "").strip() for op in proofs), proofs
assert all(str(op.get("frame") or "").startswith("frames/") for op in proofs), proofs
assert len({op.get("request_id") for op in operations}) == 20, operations
print(json.dumps({"mission_id": mission_id, "operations": len(operations), "verified_dispatches": len(dispatches), "visual_proofs": len(proofs)}, indent=2))
' /tmp/pgfr-reference-mission-detail.json "$MISSION_ID"
test -s "$HOME/pgfr-journal/journal.jsonl"
wc -l "$HOME/pgfr-journal/journal.jsonl"
cd "$HOME/Policy-Gated-Factory-Robot-Orchestrator-Reference"
ops/thor-deploy.sh --check
)
```

Inspect the saved camera frames in the console mission history. On **RTX**, run the repository's current-container and log checks. [Simulator log checks][logs]

| Evidence | Required result |
| --- | --- |
| Scene state | `conveyor_1` is empty. Both `tote_on_rack` and `tote_r_on_rack` are true. Each tote contains the red, blue, and green objects. |
| Camera evidence | The final rack view shows both loaded totes. Each of the nine visual proofs has evidence text, a source, a frame, and a request ID in the mission record. |
| Mission journal | Exactly 20 operations belong to the saved mission ID. Eight dispatches have verified results. Nine visual checks return `yes`. All 20 request IDs are distinct. |
| Simulator | The current container is running, with zero restarts and no out-of-memory termination. Both startup markers are present. The current log has no project error marker. |

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| The console opens, but Chat is unavailable. | Keep both SSH forwards active. Port 8600 serves the console. Port 8620 serves Chat. Check Chat readiness on Thor. [Remote access][access] |
| Chat lists a model, but cannot complete a request. | Check the endpoint URL, model ID, and credential as a set. Send the provider’s completion test. [Provider test][completion] |
| Thor receives no floor-state message. | Check the simulator startup markers, ROS domain `0`, the Fast DDS profile, and the UDP rules between the two hosts. Repeat the live payload check. [ROS checks][ros] |
| The arm moves, but the visual check fails. | Inspect the current camera frame, the source and destination regions, and the recorded scene state. Confirm the object's location before requesting another move. [Mission validation][validation] |

## Next steps

To adapt the reference to your own cell, define the robot state, action units, and camera views across data collection, training, and inference. Update the ROS 2 interfaces, action policy, and outcome checks for your tasks. Then collect demonstrations, train a matching checkpoint, and validate the complete workflow in your scene. [Custom-scene adaptation][adapt] · [ROS 2 interface][contract]

[repo]: https://github.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/tree/32f4c6678520e3706cd09351ce21584ab73ec442
[architecture]: https://github.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/blob/32f4c6678520e3706cd09351ce21584ab73ec442/docs/ARCHITECTURE.md
[workflow]: https://github.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/blob/32f4c6678520e3706cd09351ce21584ab73ec442/servers/pgfr-workflows/workflows/full-groot-dual-tote.yaml
[install]: https://github.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/blob/32f4c6678520e3706cd09351ce21584ab73ec442/INSTALL.md
[providers]: https://github.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/blob/32f4c6678520e3706cd09351ce21584ab73ec442/docs/MODEL-PROVIDERS.md
[scripted]: https://github.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/blob/32f4c6678520e3706cd09351ce21584ab73ec442/ops/ISAAC-SIM-WORKSTATION.md
[coverage]: https://github.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/blob/32f4c6678520e3706cd09351ce21584ab73ec442/docs/VALIDATION.md#validation-status
[dataset]: https://github.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/blob/32f4c6678520e3706cd09351ce21584ab73ec442/reference/groot/groot_n1_7_pgfr_pipeline/docs/DATASET_CREATION.md
[training]: https://github.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/blob/32f4c6678520e3706cd09351ce21584ab73ec442/reference/groot/groot_n1_7_pgfr_pipeline/docs/FINETUNING_RECIPE.md
[evaluation]: https://github.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/blob/32f4c6678520e3706cd09351ce21584ab73ec442/reference/groot/groot_n1_7_pgfr_pipeline/docs/VALIDATION.md
[export]: https://github.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/blob/32f4c6678520e3706cd09351ce21584ab73ec442/reference/groot/models/README.md
[thor]: https://github.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/blob/32f4c6678520e3706cd09351ce21584ab73ec442/docs/REPRODUCIBLE-DEMO.md#1-prepare-the-jetson-control-host
[completion]: https://github.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/blob/32f4c6678520e3706cd09351ce21584ab73ec442/docs/MODEL-PROVIDERS.md#test-a-completion
[models]: https://github.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/blob/32f4c6678520e3706cd09351ce21584ab73ec442/docs/REPRODUCIBLE-DEMO.md#2-prepare-the-local-checkpoint-and-upstream-backbone
[rtx]: https://github.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/blob/32f4c6678520e3706cd09351ce21584ab73ec442/docs/REPRODUCIBLE-DEMO.md#3-prepare-the-rtx-simulation-host
[bridge]: https://github.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/blob/32f4c6678520e3706cd09351ce21584ab73ec442/docs/REPRODUCIBLE-DEMO.md#4-install-the-bridge-and-gr00t-cell
[start]: https://github.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/blob/32f4c6678520e3706cd09351ce21584ab73ec442/docs/REPRODUCIBLE-DEMO.md#5-start-the-deployment
[ros]: https://github.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/blob/32f4c6678520e3706cd09351ce21584ab73ec442/docs/VALIDATION.md#check-the-ros-graph
[conformance]: https://github.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/blob/32f4c6678520e3706cd09351ce21584ab73ec442/docs/VALIDATION.md#run-conformance-checks
[logs]: https://github.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/blob/32f4c6678520e3706cd09351ce21584ab73ec442/docs/VALIDATION.md#check-isaac-sim
[access]: https://github.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/blob/32f4c6678520e3706cd09351ce21584ab73ec442/docs/REMOTE-ACCESS.md#ssh-tunnel
[validation]: https://github.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/blob/32f4c6678520e3706cd09351ce21584ab73ec442/docs/VALIDATION.md
[adapt]: https://github.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/blob/32f4c6678520e3706cd09351ce21584ab73ec442/reference/groot/groot_n1_7_pgfr_pipeline/docs/DATASET_CREATION.md#adapt-to-your-own-isaac-sim-scene
[contract]: https://github.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/blob/32f4c6678520e3706cd09351ce21584ab73ec442/docs/floor-ros2-contract.md

[serial]: https://github.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/blob/32f4c6678520e3706cd09351ce21584ab73ec442/docs/VALIDATION.md#run-the-serial-reference-mission
[final-state]: https://github.com/NVIDIA-AI-IOT/Policy-Gated-Factory-Robot-Orchestrator-Reference/blob/32f4c6678520e3706cd09351ce21584ab73ec442/docs/VALIDATION.md#check-the-final-state
