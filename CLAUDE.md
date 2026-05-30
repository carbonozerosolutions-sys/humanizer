# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repo is

A Claude Code / OpenCode skill implemented entirely as Markdown. There is no build system, no dependencies, and no test suite. The distributable artifact is `SKILL.md`.

## Key files

- **`SKILL.md`** — source of truth for the skill. Contains YAML frontmatter (`name`, `version`, `description`, `allowed-tools`) followed by the full editor prompt: all 29 patterns with before/after examples, the voice calibration instructions, and the two-pass audit process.
- **`README.md`** — user-facing documentation: installation instructions, summarized pattern table, and version history. Must stay in sync with `SKILL.md` when patterns or behavior change.
- **`WARP.md`** — same purpose as this file but for the WARP (warp.dev) editor.

## How to install and invoke

```bash
# Install into Claude Code
mkdir -p ~/.claude/skills
git clone https://github.com/blader/humanizer.git ~/.claude/skills/humanizer

# Or copy just the skill file after cloning this repo
mkdir -p ~/.claude/skills/humanizer
cp SKILL.md ~/.claude/skills/humanizer/
```

Invoke in Claude Code or OpenCode with `/humanizer` followed by pasted text. There is no automated way to run or test the skill outside of an AI editor session.

## Making changes

### SKILL.md is the source of truth

Edit behavior, patterns, and examples in `SKILL.md` first. Then update `README.md` to match:
- The pattern summary table (currently shows all 29 patterns with before/after)
- The version history section

### Versioning

Both files must stay in sync:
- `SKILL.md` has a `version:` field in its YAML frontmatter
- `README.md` has a "Version History" section at the bottom

When bumping the version, update both. Document non-obvious prompt changes in the version history (e.g., "Fixed pattern #X to avoid false positives on Y").

### YAML frontmatter

Preserve valid YAML formatting and indentation in the `SKILL.md` frontmatter block. The `allowed-tools` list controls which tools the skill can invoke during execution.

### Pattern numbering

Keep numbering stable (1–29) unless intentionally re-numbering — the README table and examples reference the same numbers. If adding a new pattern, append it and update both files.
