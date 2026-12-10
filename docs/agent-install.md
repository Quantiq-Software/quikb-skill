# Install the QuikB public frontend skill

You are an AI coding agent. Install the `quikb-skill` into the user's current
frontend project, verify it, and report exactly what you did. Follow these steps
in order. Do not improvise alternative layouts.

## Constraints

- Install into the **current project only**. Never install globally and never
  write to the user's home directory.
- **Copy files; do not symlink.**
- Do not edit the skill's `SKILL.md`, references or assets.
- Do not read or require access to any QuikB backend repository, admin panel or
  internal infrastructure.
- If a step fails, stop and report the error. Do not work around it by
  guessing paths or versions.

## Step 1 — confirm the project root

```bash
git rev-parse --show-toplevel
```

Work from that directory. If it is not a git repository, use the current
directory and say so in your report.

## Step 2 — detect the coding harness

Check for these project directories, in this order:

| Harness | Directory | Skill target |
| --- | --- | --- |
| Claude Code | `.claude/` | `.claude/skills/quikb-skill/` |
| Codex CLI | `.agents/` | `.agents/skills/quikb-skill/` |
| Cursor | `.cursor/` | `.cursor/skills/quikb-skill/` |
| OpenCode | `.opencode/` | `.opencode/skills/quikb-skill/` |
| DeepSeek Harness | `.dsh/` | `.dsh/skills/quikb-skill/` |
| Pi | `.pi/` | `.pi/skills/quikb-skill/` |
| Gemini CLI | `.gemini/` | `.gemini/skills/quikb-skill/` |
| GitHub Copilot | `.github/` | `.github/skills/quikb-skill/` |
| Antigravity | `.agent/` | `.agent/skills/quikb-skill/` |
| Grok Build | `.grok/` | `.grok/skills/quikb-skill/` |
| Kiro CLI | `.kiro/` | `.kiro/skills/quikb-skill/` |
| Qwen Code | `.qwen/` | `.qwen/skills/quikb-skill/` |

If one or more directories exist, install into each of them. If none exist, ask
the user which harness they use and stop until they answer. Do not create a
harness directory for a tool the user did not choose.

## Step 3 — install

Preferred method, if Node.js 22.20+ is available:

```bash
npx skills add Quantiq-Software/quikb-skill --skill quikb-skill --copy -y
```

This installs the latest release from the default branch, detects harnesses
itself and writes a `skills-lock.json`. Only if the user explicitly asks for a
frozen version, append a release tag such as `@v1.0.2`; do not invent a version.

Fallback, if `npx` is unavailable or the command fails for a network reason:
clone the default branch and copy the folder into each detected target from
step 2:

```bash
git clone --depth 1 https://github.com/Quantiq-Software/quikb-skill.git /tmp/quikb-skill
mkdir -p <harness>/skills
cp -R /tmp/quikb-skill/skills/quikb-skill <harness>/skills/
rm -rf /tmp/quikb-skill
```

Use only the paths detected in step 2.

## Step 4 — verify (do not assume success)

For every target written:

```bash
test -f <target>/SKILL.md && echo "ok: <target>"
grep -E '^name: quikb-skill$' <target>/SKILL.md
grep -E '^  version: "[0-9]+\.[0-9]+\.[0-9]+"$' <target>/SKILL.md
```

Report the version you found. Do not hardcode one; the latest release changes
over time.

If the `skills` CLI is available, also run:

```bash
npx skills list
```

and confirm `quikb-skill` appears. A command exiting zero is not proof; check
the files.

## Step 5 — report

Reply with:

- the project root and the harness(es) detected,
- the install method used and the exact command,
- each target path created,
- the verification output,
- anything skipped or failed, with the exact error.

If the install failed, say so plainly. Do not claim success without the
verification output.