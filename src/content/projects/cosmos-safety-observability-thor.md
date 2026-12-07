---
title: "Cosmos Safety Observability on Jetson AGX Thor"
description: "A safety layer for robot workcells and work sites on one Jetson AGX Thor: a vision-language model reads camera frames, safety rules turn its answers into events, and an operator reviews every one. Compares Cosmos 3 Edge (4B) with Cosmos Reason 2 (2B) on 200 labeled construction-site images and 60 labeled Isaac Sim pictures: workers found, missing hard hats and vests, zone entries and false alarms."
author: "Obinna Edeh"
date: "2026-12-06"
origin: "community"
source: "GitHub"
link: "https://github.com/obiedeh/physical-ai-safety-observability"
image: "https://github.com/obiedeh/physical-ai-safety-observability/raw/main/results/samples/ultralytics-ppe-nov2026-298.jpg"
video: "https://www.youtube.com/watch?v=bXhttNSlDP0"
featured: false
jetson: ["Jetson Thor"]
tags: ["Physical AI", "Industrial Safety", "Cosmos", "VLM", "Edge AI"]
---

Run a vision-language model as a safety reviewer on a single Jetson AGX Thor. Cameras are configured in a web UI, the model reads frames on the device, safety rules turn its answers into events (missing protective gear, restricted-zone entry, a person too close to a robot) and an operator reviews every event. Nothing acts autonomously.

The project compares Cosmos 3 Edge (4B) with Cosmos Reason 2 (2B) with the same prompt and JSON grammar, three runs per model, in two labeled tests:

- **200 construction-site images** from the Ultralytics Construction-PPE dataset. Cosmos 3 Edge made no false "missing hard hat" calls in three runs, against 17 for Reason 2, but on 44 of the 200 images it gave no usable answer, against 21. On the 140 images both models always answered, both found about 95 percent of the workers.
- **60 Isaac Sim pictures** behind the full safety rules. Cosmos 3 Edge found the worker in 44 of 45 pictures against 29 and raised no false proximity alarms against 16. Reason 2 read the protective gear better.

### Highlights

- One results page with both tests, board and server versions, the method and sample images with each model's raw answer
- The vLLM flag Cosmos 3 Edge needed for schema-constrained output, and how its answers fail on busy scenes
- Measured inference time, board power and the constrained-decoding guard on Jetson AGX Thor

The construction images mix photographs and generated images. Live-camera and real-site validation have not been done yet.
