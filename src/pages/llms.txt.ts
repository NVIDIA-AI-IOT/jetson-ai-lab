import type { APIRoute } from 'astro';
import { getCollection } from 'astro:content';

const SITE = 'https://www.jetson-ai-lab.com';

/**
 * Supported Models index — sectioned by vendor. Each section gathers one or
 * more `family` values from `src/content/models/*.md` frontmatter.
 *
 * When adding a new model, set the existing `family` value and the model is
 * picked up automatically. When introducing a new vendor, add a section here.
 *
 * Section order = display order. Family order within a section = the order
 * given in `families`. Models within a family are sorted by frontmatter
 * `order` (then `title`).
 */
const MODEL_SECTIONS: { name: string; families: string[] }[] = [
	{
		name: 'NVIDIA Models',
		families: ['NVIDIA Nemotron', 'NVIDIA Cosmos Reason'],
	},
	{
		name: 'Google Gemma Models',
		families: ['Google Gemma3', 'Google Gemma4'],
	},
	{
		name: 'Meta Llama Models',
		families: ['Meta Llama 3'],
	},
	{
		name: 'Alibaba Qwen Models',
		families: ['Alibaba Qwen3', 'Alibaba Qwen3.5', 'Alibaba Qwen3.6', 'Alibaba Qwen3.8', 'Alibaba Qwen4'],
	},
	{
		name: 'OpenAI Models',
		families: ['OpenAI GPT OSS'],
	},
	{
		name: 'Mistral Models',
		families: ['Mistral AI Ministral 3'],
	},
	{
		name: 'MiniMax Models',
		families: ['MiniMax M2.7'],
	},
	{
		name: 'Liquid AI Models',
		families: ['Liquid AI d1'],
	},
	{
		name: 'Runway Models',
		families: ['Runway Praxis'],
	},
];

/**
 * Static, hand-curated header (intro + tutorials + applications + workshops).
 * Tutorial copy is intentionally curated rather than auto-generated — it
 * carries section-specific phrasing that is more concise than tutorial
 * frontmatter `description`. When tutorials change, edit the string below.
 */
const HEADER = `# Jetson AI Lab

> Jetson AI Lab is NVIDIA's open-source resource for deploying generative AI on NVIDIA Jetson edge devices (Orin Nano, AGX Orin, Thor). It provides tutorials, model deployment guides, and benchmarks for running LLMs, VLMs, and VLA models locally on Jetson hardware.

Jetson AI Lab covers the full workflow: initial device setup, inference engine installation (vLLM, llama.cpp, Ollama, TensorRT Edge-LLM), model deployment, fine-tuning, and benchmarking. All content targets on-device edge AI — no cloud required.

- Source code: https://github.com/NVIDIA-AI-IOT/jetson-ai-lab
- [Contribution guidelines](https://raw.githubusercontent.com/NVIDIA-AI-IOT/jetson-ai-lab/main/CONTRIBUTING.md): Read before preparing a contribution or opening a pull request.
- Full documentation: ${SITE}/llms-full.txt

## Getting Started

- [Introduction to NVIDIA Jetson](${SITE}/tutorials/intro-to-jetson/): Explore Jetson Thor and Orin platforms, developer kits, production modules, JetPack, and hardware comparisons
- [Getting Started with Jetson](${SITE}/tutorials/getting-started-with-jetson/): Official developer kit user guides and remote SSH setup with VS Code or Cursor
- [AI-assisted development on NVIDIA Jetson](${SITE}/tutorials/ai-assisted-development-on-jetson/): Use AI coding agents directly on Jetson with practical prompts, guided workflows, and on-device validation
- [Jetson Agent Skills](${SITE}/tutorials/jetson-agent-skills/): Install Jetson Device Skills and Jetson BSP Skills for Cursor, Claude Code, Codex, Cursor projects, or OpenClaw
- [SSD + Docker Setup](${SITE}/tutorials/ssd-docker-setup/): Set up NVMe SSD storage and configure Docker on Jetson for optimal performance with AI containers
- [RAM Optimization](${SITE}/tutorials/ram-optimization/): Optimize system RAM by disabling desktop GUI, unnecessary services, and mounting swap for large model workloads
- [Quick Start Guide with Yocto](${SITE}/tutorials/yocto-on-jetson/): Flash a prebuilt OE4T Yocto image to Jetson AGX Thor, AGX Orin, or Orin Nano without a BitBake build
- [WiFi 7 Adapters on JetPack 7.2](${SITE}/tutorials/wifi7-on-jetson/): Install USB and PCIe WiFi 7 adapters on Jetson Orin and troubleshoot drivers, firmware, and headless networking

## Inference Engines & Fundamentals

- [Introduction to GenAI on Jetson](${SITE}/tutorials/genai-on-jetson-llms-vlms/): Practical intro to running LLMs and VLMs on Jetson using Ollama for experimentation and vLLM for production performance
- [Ollama on Jetson](${SITE}/tutorials/ollama/): Install and run Ollama for easy local LLM deployment, covering native installation, Docker containers, and Open WebUI
- [GenAI Benchmarking](${SITE}/tutorials/genai-benchmarking/): Benchmark LLMs and VLMs on Jetson using vLLM — measure throughput, latency, TTFT, and key performance metrics

## Model Optimization

- [Speculative Decoding on Jetson](${SITE}/tutorials/speculative-decoding/): Learn how MTP, DFlash, and DSpark accelerate local LLM generation and how to run compatible checkpoints with vLLM and llama.cpp
- [Fine-tune LLMs on Jetson](${SITE}/tutorials/finetune-on-jetson/): Fine-tune large language models directly on Jetson using PyTorch and Hugging Face TRL — Full SFT (4B), LoRA (9B), and QLoRA (27B)
- [Optimize Models with NVIDIA Model Optimizer](${SITE}/tutorials/modelopt-on-jetson/): Quantize Hugging Face models to NVFP4 on Jetson Thor and deploy them with vLLM
- [Optimize Models with Unsloth](${SITE}/tutorials/unsloth-on-jetson/): Fine-tune, convert, and deploy language models on Jetson with Unsloth and llama.cpp
- [TensorRT Edge-LLM on Jetson](${SITE}/tutorials/tensorrt-edge-llm/): Install the TensorRT Edge-LLM 0.12.1 Python wheel and serve LLMs and VLMs on Jetson with trtedge serve, OpenAI-compatible APIs, and speculative decoding

## Applications

- [Reachy Mini Jetson Assistant](${SITE}/tutorials/reachy-mini-jetson-assistant/): Build a fully local, memory-optimized voice and vision robot assistant on Jetson Orin Nano using Jetson agent skills
- [Voice AI Workbench on Jetson](${SITE}/tutorials/voice-ai-workbench/): Build a voice pipeline on Jetson, visualize turn-taking latency, and tune responsiveness and character
- [Live VLM WebUI](${SITE}/tutorials/live-vlm-webui/): Real-time Vision Language Model interface with WebRTC webcam streaming, OpenAI-compatible API, and interactive prompt editor
- [OpenClaw on Jetson](${SITE}/tutorials/openclaw/): Fully local AI personal assistant on Jetson with OpenClaw and WhatsApp, no cloud APIs needed
- [NemoClaw on Jetson](${SITE}/tutorials/nemoclaw/): Run NVIDIA NemoClaw with a local Ollama model and chat with the sandboxed agent through Telegram
- [NanoOWL](${SITE}/tutorials/nanoowl/): OWL-ViT optimized for real-time open-vocabulary object detection on Jetson with TensorRT

## Vision Language Models (VLMs)

- [Gemma 4 on Jetson](${SITE}/tutorials/gemma4-on-jetson/): Run Google Gemma 4 models (E2B, E4B, 26B-A4B, 31B) on Jetson with vLLM or llama.cpp — reasoning, tool calling, and audio
- [Cosmos Reason2 on Jetson](${SITE}/tutorials/cosmos-reason2-vlm/): Run NVIDIA Cosmos Reason2 (2B/8B) with vLLM and Live VLM WebUI for real-time vision inference

## Vision-Language-Action (VLA) Models

- [OpenPi on Jetson Thor](${SITE}/tutorials/openpi_on_thor/): Deploy Physical Intelligence's OpenPi VLA model on Jetson Thor with TensorRT NVFP4 quantization for low-latency robotics inference
- [Isaac GR00T 1.7 on Jetson Thor](${SITE}/tutorials/groot_n17_on_thor/): Deploy NVIDIA Isaac GR00T 1.7 with TensorRT mixed NVFP4 quantization for real-time robotics inference

## Workshops

- [GTC DC 2026 Workshop: Accelerate Physical AI at the Edge With NVIDIA Jetson](${SITE}/tutorials/gtcdc26/): 100-minute hands-on workshop exploring Physical AI on Jetson AGX Thor. Run a live VLM, use a tool-calling agent, and connect AI decisions to robotics
- [GTC 2026 Workshop](${SITE}/tutorials/gtc26/): 100-minute hands-on workshop — deploy AI microservices, run VLMs, and build conversational AI pipelines on Jetson Thor
- [GTC DC 2025 Workshop](${SITE}/tutorials/workshop-gtc-dc-2025/): Inference optimization on Jetson Thor with vLLM — production-grade LLM serving, quantization (FP16/FP8/FP4), speculative decoding
- [Hackathon Guide](${SITE}/tutorials/hackathon-guide/): Setup tips, project ideas, and resources for building AI projects on Jetson at hackathons
`;

const FOOTER = `## Other Pages

- [Model Catalog](${SITE}/models/): Browse all supported models with one-click deployment commands for Jetson Orin and Thor
- [Community Projects](${SITE}/projects/): Community-contributed projects, demos, and integrations built on Jetson
- [Jetson AI Lab Discord Community & Research Group](${SITE}/research/): Join the Jetson community for monthly research meetings, open-source edge AI collaboration, robotics projects, and the official Discord server
`;

export const GET: APIRoute = async () => {
	const models = await getCollection('models');

	const sections: string[] = [];
	sections.push(HEADER);
	sections.push('## Supported Models');
	sections.push('');
	sections.push(`The full model catalog with deployment commands is at ${SITE}/models/`);
	sections.push('');

	const seenSlugs = new Set<string>();

	for (const section of MODEL_SECTIONS) {
		const sectionModels = models
			.filter((m) => m.data.family && section.families.includes(m.data.family))
			.sort((a, b) => {
				// Sort by family order in the section, then frontmatter `order`, then title
				const fa = section.families.indexOf(a.data.family ?? '');
				const fb = section.families.indexOf(b.data.family ?? '');
				if (fa !== fb) return fa - fb;
				const oa = a.data.order ?? 999;
				const ob = b.data.order ?? 999;
				if (oa !== ob) return oa - ob;
				return a.data.title.localeCompare(b.data.title);
			});

		if (sectionModels.length === 0) continue;

		sections.push(`### ${section.name}`);
		for (const model of sectionModels) {
			seenSlugs.add(model.slug);
			sections.push(
				`- [${model.data.title}](${SITE}/models/${model.slug}/): ${model.data.short_description}`,
			);
		}
		sections.push('');
	}

	// Catch-all so a brand-new family is never silently dropped from the index.
	const orphans = models.filter((m) => !seenSlugs.has(m.slug));
	if (orphans.length > 0) {
		orphans.sort((a, b) => a.data.title.localeCompare(b.data.title));
		sections.push('### Other Models');
		for (const model of orphans) {
			sections.push(
				`- [${model.data.title}](${SITE}/models/${model.slug}/): ${model.data.short_description}`,
			);
		}
		sections.push('');
	}

	sections.push(FOOTER);

	const body = sections.join('\n');
	return new Response(body, {
		headers: {
			'Content-Type': 'text/plain; charset=utf-8',
			'Cache-Control': 'public, max-age=3600',
		},
	});
};
