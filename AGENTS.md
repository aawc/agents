# AGENTS.md — Operating rules for this repo

This file tells any agent (Zed or otherwise) how to work in this
repository. Read it before editing. The repo is a public collection of
agent skills, usable by any harness that reads the `SKILL.md`
convention; its contents will be published to GitHub.

## What this repo is

- Canonical skills live at `skills/<name>/SKILL.md` (one directory per
  skill, one `SKILL.md` per skill). See `DESIGN.md` for why, and
  `DECISIONS.md` D-001 for the decision record.
- `README.md` = user-facing summary. `DESIGN.md` = rationale.
  `DECISIONS.md` = timestamped decision log. This file = agent rules.
- `scripts/install.sh` symlinks skills into `~/.agents/skills/` or a
  project's `.agents/skills/`. `scripts/validate.sh` checks skill
  frontmatter. `scripts/score.sh` scores each skill 0–100 so changes
  can be measured.

## Hard rules

1. **One source of truth.** Never copy skill files into
   `~/.agents/skills/` or `.agents/skills/` by hand, and never duplicate
   a skill in two places in this repo. Install/update only via
   `scripts/install.sh` (symlinks).
2. **Public repo — no secrets, ever.** Never commit `.env` files (except
   placeholder-only `.env.example`), keys, tokens, tunnel credentials,
   or personal paths/hostnames. `.gitignore` blocks the common cases;
   verify with `git status` before every commit. If a secret is found
   committed, follow the `security-audit` skill: rotate first, then
   remove, then rewrite history only if unpublished.
3. **Skill format is enforced.** Every `SKILL.md` must start with YAML
   frontmatter between `---` delimiters:
   - `name`: matches the directory name exactly,
     `^[a-z0-9]+(-[a-z0-9]+)*$`, 1–64 chars.
   - `description`: 1–1024 chars, specific and actionable — it is the
     signal the agent uses to decide whether to load the skill. It
     must also be valid YAML: no `: ` (colon-space) inside the value —
     `scripts/validate.sh` enforces this.
   Run `scripts/validate.sh` after any skill edit; do not commit on
   validation failure.
4. **Keep the four docs in sync.** `README.md`, `DESIGN.md`,
   `AGENTS.md`, and `DECISIONS.md` must agree. Adding/removing/renaming
   a skill, changing layout, triggers, install, or workflow requires
   updating every affected doc in the same change. Major decisions get
   a new timestamped entry in `DECISIONS.md` (next `D-NNN`, UTC
   timestamp); never rewrite existing entries — supersede them.
5. **Atomic commits.** One logical change per commit (one skill, one
   doc, scaffolding, tooling). Use conventional-style subjects
   (`feat(skills): …`, `docs: …`, `chore: …`, `feat(scripts): …`) with
   a body explaining why. Do not squash unrelated work together.
6. **Small skills.** A skill is triggers + principles + checklist +
   failure modes + done criteria in one `SKILL.md`. Prefer concrete
   commands and file paths over prose. If a skill needs supporting
   files, record the decision in `DECISIONS.md` first. Skills are
   harness-agnostic (D-013): no Zed-only mechanics; harness-native
   tools appear only as labeled examples.
7. **Measure every skill change.** Run `scripts/score.sh` before and
   after any skill edit; put the before/after totals in the commit
   body. Never commit a score decrease without an explicit
   justification in the message. Improvement passes use one
   domain-expert subagent per skill, each scoped to exactly one
   `SKILL.md` (D-009).

## Adding a skill

1. Pick a name: lowercase alphanumeric words joined by single hyphens,
   matching the new directory `skills/<name>/`.
2. Write `SKILL.md`: frontmatter (`name`, `description`), then
   `# Title`, `## When to use` (triggers), principles/safety rules,
   `## Checklist` (numbered, with commands), failure-modes table,
   `## Done when`.
3. Run `scripts/validate.sh`; fix failures.
4. Update the skills table in `README.md`; update `DESIGN.md` if
   layout/workflow changes; add a `DECISIONS.md` entry.
5. Commit atomically (skill + its doc updates), then optionally run
   `scripts/install.sh --dry-run` to show the install effect.

## Editing a skill

1. Read the current `SKILL.md` fully before editing.
2. Preserve the section structure unless there is a reason to change
   it; keep `description` specific to the (possibly new) triggers.
3. Record the baseline: `scripts/score.sh <skill>`.
4. Run `scripts/validate.sh` and re-score after editing.
5. If triggers, scope, or workflow changed: update `README.md`'s
   table row and add a `DECISIONS.md` entry.
6. Commit atomically with a message that says what changed and why,
   including the before/after score.

## Current skills

| Skill | One-line purpose |
|---|---|
| `docker-compose-lifecycle` | Compose lifecycle without config drift |
| `cloudflare-tunnel-dns` | Tunnel ingress + DNS routing |
| `security-audit` | Pre-publication secret audit (tree + history) |
| `github-pages-jekyll` | Jekyll builds on GitHub Pages (safe mode, `baseurl`) |
| `pages-deploy-troubleshooting` | Stale/out-of-sync Pages deploys; one deploy mechanism |
| `test-driven-development` | Test-first red → green loop; tests worth keeping |
| `using-git-worktrees` | Isolated workspaces: native tools first, git worktree fallback |

## Validation checklist (before declaring done)

- [ ] `scripts/validate.sh` passes for all skills
- [ ] `scripts/score.sh` before/after totals in the commit body; no
  unexplained score drops
- [ ] `git status` shows only intended files; no secrets staged
- [ ] README/DESIGN/AGENTS/DECISIONS agree with the change
- [ ] Commit(s) are atomic with descriptive messages
- [ ] If install behavior changed: `scripts/install.sh --dry-run` shown
