# QuikB Skill

An agent skill for building the **public-facing website of a QuikB site** against
its anonymous content and site-builder API.

Point a coding agent at your frontend project and the skill teaches it page
routing and aliases, posts and archives, site settings, block rendering,
contact forms, media URLs, CORS/domain rules, SEO and caching. It is a consumer
contract: it needs no access to the QuikB platform source or admin tooling, only
your site's public API.

## What's inside

```text
skills/quikb-skill/
├── SKILL.md                 # entry point: scope, API map, rules
├── references/
│   ├── api-contract.md      # endpoints, params, payloads, errors
│   ├── blocks.md            # block types and rendering rules
│   ├── integration.md       # domain, CORS, SSR/SEO, caching, forms
│   └── limitations.md       # unsupported features and workarounds
└── assets/
    ├── public-api.ts        # dependency-free TypeScript client
    └── block-schemas.json   # block JSON Schemas
```

## Requirements

- A QuikB site reachable on its own domain, and a frontend project.
- An agent that supports Agent Skills (Claude Code, Codex CLI, Cursor, OpenCode,
  DeepSeek Harness, Pi, Gemini CLI, GitHub Copilot, and more).
- Node.js 22.20 or later **only** for the `npx skills` method.

The skill installs into the current project only. Nothing is written to your
home directory.

## Install

### Recommended: the `skills` CLI

Run from your frontend project root (requires Node.js 22.20+):

```bash
npx skills add Quantiq-Software/quikb-skill --skill quikb-skill --copy
```

This installs the latest release as real files rather than symlinks. To pin a
specific release, append its tag, for example
`Quantiq-Software/quikb-skill@v1.0.2`. To update later, run `npx skills update`.

Then reload your agent and use `@quikb-skill`.

### Let your agent install it

Paste this into your coding agent from the project root:

```text
Install and configure the QuikB public frontend skill in this project by
following this guide:
https://raw.githubusercontent.com/Quantiq-Software/quikb-skill/main/docs/agent-install.md
```

The agent detects your harness, installs the latest release, verifies it and
reports the result. See [`docs/agent-install.md`](docs/agent-install.md).

### `curl` installer (no Node required)

```bash
curl -fsSL https://raw.githubusercontent.com/Quantiq-Software/quikb-skill/main/cli/install.sh | bash
```

Pass flags after `bash -s --`, for example to pin a release or choose harnesses:

```bash
curl -fsSL https://raw.githubusercontent.com/Quantiq-Software/quikb-skill/main/cli/install.sh \
  | bash -s -- --ref=v1.0.2 --tools=opencode,claude
```

On Windows (PowerShell):

```powershell
Invoke-WebRequest https://raw.githubusercontent.com/Quantiq-Software/quikb-skill/main/cli/install.ps1 -OutFile install.ps1
.\install.ps1 -Ref v1.0.2
```

Use `--help` (`-Help` in PowerShell) for all options, including `--uninstall`.

### Manual copy

Copy `skills/quikb-skill/` into your harness's project skills directory:

| Harness | Project path |
| --- | --- |
| Claude Code | `.claude/skills/quikb-skill/` |
| Codex CLI | `.agents/skills/quikb-skill/` |
| Cursor | `.cursor/skills/quikb-skill/` |
| OpenCode | `.opencode/skills/quikb-skill/` |
| DeepSeek Harness | `.dsh/skills/quikb-skill/` |
| Pi | `.pi/skills/quikb-skill/` |
| Gemini CLI | `.gemini/skills/quikb-skill/` |
| GitHub Copilot | `.github/skills/quikb-skill/` |
| Antigravity | `.agent/skills/quikb-skill/` |
| Grok Build | `.grok/skills/quikb-skill/` |
| Kiro CLI | `.kiro/skills/quikb-skill/` |
| Qwen Code | `.qwen/skills/quikb-skill/` |

For example:

```bash
mkdir -p .opencode/skills
cp -R path/to/quikb-skill/skills/quikb-skill .opencode/skills/
```

## Use it

Reload your agent, then either let it load when relevant or invoke it directly
with `@quikb-skill`. A first request that works well:

```text
@quikb-skill scaffold the home page and post archive from our QuikB site
```

The skill asks for your API origin, reads the public contract, and writes
frontend code that matches it.

## Versioning

Releases are git tags (`vX.Y.Z`) that match `metadata.version` in `SKILL.md`.
The default branch (`main`) is advanced only by a release, so an unpinned
install always tracks the latest released skill; a pinned tag is for
reproducible builds. `skills-lock.json` records what a project installed, and
`npx skills check` / `npx skills update` manage upgrades. Pin a tag in
production when a content-API change must not silently alter a working
frontend. The `verified:` date records when the skill was last checked against
the live API.

## Layout

```text
README.md
docs/agent-install.md
cli/install.sh
cli/install.ps1
skills/quikb-skill/...
```

The skill is published automatically from the private authoring repository on
release tags; do not edit the copy in this repo directly.