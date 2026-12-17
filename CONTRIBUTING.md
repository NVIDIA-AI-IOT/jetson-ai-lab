# Contributing to Jetson AI Lab

Jetson AI Lab is a public, community-facing project. We invite developers both inside and outside NVIDIA to publish their Jetson work here and improve the site through pull requests.

You can contribute:

- Jetson tutorials, applications, and downloadable code samples
- Community projects built with Jetson
- New or updated model pages and verified inference instructions
- Bug fixes, accessibility improvements, and website features
- Documentation corrections and troubleshooting guidance

Submit your pull request to the `main` branch. A core contributor will review it for technical accuracy and editorial fit. Passing the required checks does not guarantee publication.

## Before You Start

- Search [existing issues](https://github.com/NVIDIA-AI-IOT/jetson-ai-lab/issues) and pull requests.
- Open an issue first for large features or architecture changes.
- Keep each pull request focused on one change.
- Only submit work you have the right to contribute under the repository's [MIT License](LICENSE).
- Never include confidential information, credentials, customer data, or private NVIDIA material.

## Set Up

Install Git, Node.js 20, and npm. Fork the repository on GitHub, then:

```bash
git clone https://github.com/YOUR-GITHUB-USERNAME/jetson-ai-lab.git
cd jetson-ai-lab
git remote add upstream https://github.com/NVIDIA-AI-IOT/jetson-ai-lab.git
npm ci
npm run dev
```

The local site runs at `http://localhost:4321`.

Create a branch from the latest `main`:

```bash
git checkout main
git pull --ff-only upstream main
git checkout -b docs/your-change
```

## Where to Contribute

| Contribution | Location |
|---|---|
| Tutorials | `src/content/tutorials/` and `src/pages/tutorials/` |
| Model pages | `src/content/models/` |
| Community projects | `src/content/projects/` |
| Benchmarks | `src/data/benchmarks.json` |
| Downloadable scripts | `public/code-samples/` |
| Homepage content | `src/content/home.json` |

For tutorials, follow `TUTORIAL_TEMPLATE.md` and include `authors` in the frontmatter. For model pages and inference commands, follow `docs/jetson-matrix-and-run-modal.md` and existing model examples. All content must match the schemas in `src/content/config.ts`.

Verify Jetson commands on the hardware and JetPack version you name. Include the source and methodology for benchmark claims, use meaningful image alternative text, and clearly identify anything you did not test.

Follow existing Astro, TypeScript, Tailwind, accessibility, and responsive-design patterns for code changes. Explain any new dependency in the pull request.

## Tutorials

Jetson AI Lab tutorials focus on reusable building blocks that developers can learn from, adapt, and combine into their own applications.

Go beyond the project's GitHub README. Explain how the building blocks work, why you made key implementation decisions, and how developers can adapt them to a different use case.

If your submission mainly showcases a project or explains how to install and run it, it's a better fit for [Community Projects](#community-projects).

## Community Projects

Show what you built with Jetson and what another developer can learn or reuse. In your pull request, describe the main outcome. For example, a robot that sorts objects is an application, a library that speeds up inference is a developer tool, and a course that teaches robot control is a learning resource. If your project spans several types, lead with what readers can do with it.

- **Identify the project.** Name the author or team on the card and disclose your affiliation in the pull request. If the name overlaps with a familiar project, make the distinction clear in the title or byline.
- **Show it working.** Name the Jetson device and JetPack version you tested. Link to a demo, instructions, or a reproducible example. State what you did not test.
- **Support performance claims.** Attribute results to the people who measured them. For comparisons, link to the method and specify the workload, software versions, baseline, and any differences in test conditions.
- **Explain access.** Link to the project's license and disclose required purchases, accounts, or paid features. For commercial projects, explain what readers can try on their own Jetson. Keep the entry factual and avoid sales copy.

Use the [project schema](src/content/config.ts) for the entry. Describe the project type in the pull request without adding a new frontmatter field. The linked project's license is separate from the rights you need to contribute the listing and its images to this repository.

Inclusion does not imply NVIDIA endorsement, certification, or ongoing support. Performance results and technical claims are provided by the respective project authors unless otherwise noted.

## Validate

Before opening a pull request, run:

```bash
npm ci
npx playwright install chromium
npm run build
```

Also review affected pages with `npm run dev`. Include screenshots for visual changes and your tested Jetson hardware/software configuration when applicable.

## Open a Pull Request

Push your branch:

```bash
git push -u origin docs/your-change
```

Open a pull request to:

```text
NVIDIA-AI-IOT/jetson-ai-lab → main
```

Describe the change, link any related issue, and list how you tested it. By submitting a pull request, you confirm that you have the right to contribute the work under the repository's MIT License.

One of our core contributors will review the pull request and may request changes. After approval and successful checks, a core contributor will merge it. You do not need direct write access.

### Signing your commits (recommended)

We recommend signing off your commits with a [Developer Certificate of Origin (DCO)](https://developercertificate.org/). The sign-off certifies that you have the right to submit the contribution under the project's license and provides a clear record of authorship. It is encouraged but not required.

Add a sign-off with the `-s` flag:

```bash
git commit -s -m "Add a Jetson setup troubleshooting section"
```

This appends a trailer matching your commit author identity:

```text
Signed-off-by: Your Name <your.email@example.com>
```

## Reporting Issues

Use [GitHub Issues](https://github.com/NVIDIA-AI-IOT/jetson-ai-lab/issues) for bugs and feature requests. Include reproduction steps, expected and actual behavior, relevant versions, and sanitized logs.

Do not report security vulnerabilities publicly. Use NVIDIA's [security vulnerability reporting process](https://www.nvidia.com/en-us/product-security/report-vulnerability/).
