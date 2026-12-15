---
title: "ClawBox: OpenClaw and Hermes Agent on Jetson Orin Nano"
description: "A source-available OS that turns a Jetson Orin Nano Super (8 GB, JetPack 6.2) into a private, always-on AI assistant, with a browser desktop, an agent that can operate the device through MCP tools, and a local model running on llama.cpp."
author: "ID Robots team"
date: "2026-12-14"
origin: "community"
source: "GitHub"
link: "https://github.com/ID-Robots/clawbox"
image: "https://raw.githubusercontent.com/ID-Robots/clawbox/main/docs-site/images/4.3/desktop.webp"
jetson: ["Jetson Orin Nano"]
tags: ["LLM", "Agentic AI", "Edge AI"]
---

ClawBox is a private AI assistant appliance built on the NVIDIA Jetson Orin Nano Super (8 GB). This repository is OpenClaw OS, the operating system that ships with it: it installs OpenClaw or Hermes Agent as the assistant, serves a Chrome OS-style desktop in the browser, and runs a Gemma 4 model locally on llama.cpp, with Ollama, Kokoro TTS and faster-whisper speech-to-text available on the device.

The box is set up from its own WiFi hotspot through a browser wizard. The agent runs on the device and works through MCP tools, which lets it read files, use apps and run coding tasks there. The same assistant can also be reached from Telegram, Discord, WhatsApp and email. Available editions are OpenClaw, Hermes Agent (by Nous Research) and dual. Optional paid AI plans add features such as the Coding Agent and Memory Shard, and a Local-only mode keeps every request on the box on the OpenClaw and dual editions.

The operating system is source-available under the ClawBox Source Available License v1.0 (personal, non-commercial use), not an OSI open-source license. The repository also includes installers for a Jetson on JetPack 6.2 and for x86_64 / DGX Spark hardware.

### Features

- OpenClaw or Hermes Agent preinstalled, with a setup wizard over the box's own WiFi hotspot
- Browser desktop with apps and files, plus a Coding Agent app on the optional paid plans
- Agent control of the device through MCP tools
- Gemma 4 E2B local model on llama.cpp; Ollama, Kokoro TTS and faster-whisper STT available
- Local-only mode for fully on-device operation (OpenClaw and dual editions)
- Telegram, Discord, WhatsApp and email channels
- Installers for Jetson (JetPack 6.2) and x86_64 / DGX Spark

### Resources

- [GitHub repository and installation instructions](https://github.com/ID-Robots/clawbox)
- [Project site](https://clawbox.com)
