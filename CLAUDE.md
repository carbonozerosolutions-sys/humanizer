# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repo is

A Claude Code / OpenCode **skill** implemented entirely as Markdown. There is no build system, no tests, no dependencies, and no executable code.

The repository has four files:
- `SKILL.md` — the runtime artifact Claude Code reads and executes as the `/humanizer` skill
- `README.md` — user-facing documentation (installation, usage, pattern table)
- `WARP.md` — contributor guidance for warp.dev
- `LICENSE` — MIT

## How the skill works

Claude Code reads `SKILL.md` in two parts:

1. **YAML frontmatter** (`---` … `---`) — declares `name`, `version`, `description`, `compatibility`, and `allowed-tools`. The allowed tools for this skill are: `Read`, `Write`, `Edit`, `Grep`, `Glob`, `AskUserQuestion`.
2. **Prompt body** — the editor instructions, all 29 pattern definitions with before/after examples, the two-pass process (draft → audit → final), and voice calibration logic.

When a user runs `/humanizer` and pastes text, Claude follows the process in SKILL.md: identify AI patterns, rewrite, then self-audit with "What makes this so obviously AI generated?" before producing the final version.

## The 29 patterns

Organized in five categories in `SKILL.md`; `README.md` has the compact reference table:

- **Content** (1–6): significance inflation, notability name-dropping, superficial -ing analyses, promotional language, vague attributions, formulaic challenges sections
- **Language** (7–13): AI vocabulary words, copula avoidance, negative parallelisms/tailing negations, rule of three, synonym cycling, false ranges, passive voice/subjectless fragments
- **Style** (14–19): em dash overuse, boldface overuse, inline-header lists, title case headings, emojis, curly quotes
- **Communication** (20–22): chatbot artifacts, knowledge-cutoff disclaimers, sycophantic tone
- **Filler and Hedging** (23–29): filler phrases, excessive hedging, generic conclusions, hyphenated word pairs, persuasive authority tropes, signposting, fragmented headers

Pattern numbers are stable references across both files. Do not renumber without updating both.

## Making changes

`SKILL.md` is the source of truth for behavior. `README.md` must stay consistent with it.

**When adding or changing a pattern:**
1. Add/edit the pattern definition with before/after examples in `SKILL.md`
2. Update the pattern table in `README.md`
3. Bump `version:` in the SKILL.md YAML frontmatter
4. Add a version history entry in `README.md`

**When bumping the version**, update both places — `SKILL.md` frontmatter `version:` field and the `README.md` "Version History" section.

**YAML frontmatter in SKILL.md** must remain valid YAML. Preserve indentation and formatting; broken frontmatter will break skill loading.

If a prompt change fixes a tricky failure mode (e.g., a repeated mis-edit or unexpected tone shift), document it in the README version history entry with a brief explanation of what broke and why the fix works.

## Installing / running locally

```bash
# Install into Claude Code
mkdir -p ~/.claude/skills
git clone https://github.com/blader/humanizer.git ~/.claude/skills/humanizer

# Or copy only SKILL.md after cloning
mkdir -p ~/.claude/skills/humanizer
cp SKILL.md ~/.claude/skills/humanizer/

# Invoke
/humanizer
[paste text]
```

OpenCode also scans `~/.claude/skills/`, so the same clone works for both tools.
