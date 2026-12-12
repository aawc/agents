# Decisions

Timestamped log of major decisions for this repository. Newest entries
are appended at the bottom; never rewrite history here — supersede an
entry with a new one that references it.

Format: `D-NNN — YYYY-MM-DDTHH:MMZ — Title`, with Status, Context,
Decision, and Consequences.

---

## D-001 — 2026-12-12T06:18Z — Canonical skill location is `skills/` in this repo

- **Status:** Accepted
- **Context:** The five skills previously lived as global skills in
  `~/.agents/skills/`. The user asked for them "in this directory" and
  said this directory will be posted to a public GitHub repo. Zed also
  discovers project-local skills under `<project>/.agents/skills/`.
  Copying skills into `~/.agents/skills/` or duplicating them under
  `.agents/skills/` would create multiple sources of truth that drift —
  the exact bug class the `docker-compose-lifecycle` skill warns about.
- **Decision:** The canonical copy of every skill lives at
  `skills/<name>/SKILL.md` in this repo. Installation into
  `~/.agents/skills/` (global) or `<project>/.agents/skills/`
  (project-local) is done by symlink via `scripts/install.sh`, never by
  copying files by hand.
- **Consequences:** One source of truth; edits in the repo are live
  everywhere the skills are linked. The repo is browsable and publishable
  as-is. Trade-off: Zed does not auto-discover `skills/` at the repo
  root, so a one-time `scripts/install.sh` run is required per machine.

## D-002 — 2026-12-12T06:18Z — Initial skill set is the user's top five, in priority order

- **Status:** Accepted
- **Context:** The user specified a top-five list, each with a rationale:
  `docker-compose-lifecycle` (highest reuse, prevents drift bugs),
  `cloudflare-tunnel-dns` (touched monthly), `security-audit` (protects
  the public repo), `github-pages-jekyll` (the Pages site is Jekyll-based),
  `pages-deploy-troubleshooting` (the `gh-pages` sync has bitten twice).
- **Decision:** Create exactly those five skills first, in that order,
  each as its own atomic commit. No additional skills in this pass.
- **Consequences:** The repo starts with the highest-reuse, highest-pain
  skills. Future skills should be added one at a time (see `AGENTS.md`)
  with a DECISIONS.md entry justifying the addition.

## D-003 — 2026-12-12T06:18Z — Skill format: single `SKILL.md`, frontmatter + triggers + checklists

- **Status:** Accepted
- **Context:** Zed skills require YAML frontmatter with `name` (matching
  the directory, `^[a-z0-9]+(-[a-z0-9]+)*$`, 1–64 chars) and
  `description` (1–1024 chars). The user asked for "a small SKILL.md
  with triggers + checklists".
- **Decision:** Each skill is a single `SKILL.md` with frontmatter, a
  "When to use" (triggers) section, principles/safety rules, a numbered
  checklist with concrete commands, a common-failure-modes table, and
  "Done when" criteria. No supporting files inside skill directories
  for now. `scripts/validate.sh` enforces the frontmatter rules.
- **Consequences:** Skills stay small and scannable; validation is
  mechanical. If a skill outgrows one file, supporting files can be
  added later with a new decision entry.

## D-004 — 2026-12-12T06:18Z — Public-repo posture: MIT license, secrets ignored, audit skill

- **Status:** Accepted
- **Context:** This directory will be posted to a public GitHub repo.
  Without a license, default copyright applies and reuse is unclear.
  Without ignore rules, `.env` files, keys, and tunnel credentials are
  one `git add .` away from publication.
- **Decision:** Ship an MIT `LICENSE`; `.gitignore` excludes `.env*`
  (except `.env.example`), key material (`*.pem`, `*.key`, …), tunnel
  credentials, and OS/editor noise. The `security-audit` skill is one
  of the five initial skills and is the required pre-push habit.
- **Consequences:** Anyone can reuse the skills; the common secret-leak
  paths are blocked by default. Trade-off: `.gitignore` is a seatbelt,
  not a vault — the audit skill still requires history scans.

## D-005 — 2026-12-12T06:18Z — Documentation set: README, DESIGN, AGENTS, DECISIONS — kept in sync

- **Status:** Accepted
- **Context:** The user asked for a design doc, a README, an `AGENTS.md`,
  and a `DECISIONS.md`, kept in sync.
- **Decision:** `README.md` is the user-facing summary (what, install,
  usage). `DESIGN.md` explains why the repo is shaped this way.
  `AGENTS.md` gives agents operating rules for working in this repo.
  `DECISIONS.md` (this file) logs major decisions by timestamp. Any
  change to skills, layout, or workflow must update all affected docs
  in the same commit (or a follow-up docs commit before the change is
  considered done).
- **Consequences:** Four files to keep consistent, but each audience
  (human user, designer, agent, historian) has a home. The sync rule
  is spelled out in `AGENTS.md`.

## D-006 — 2026-12-12T06:18Z — Atomic, frequent commits

- **Status:** Accepted
- **Context:** The user asked for "independent atomic frequent commits
  for this task."
- **Decision:** One logical change per commit: scaffolding (`.gitignore`
  + `LICENSE`), one commit per skill, one for the scripts, one per doc
  file. Conventional-style messages (`feat(skills): …`, `docs: …`,
  `chore: …`) with a body explaining why.
- **Consequences:** History is bisectable and each skill can be reviewed,
  reverted, or cherry-picked independently. Slightly more commits to
  write, deliberately.

## D-007 — 2026-12-12T06:18Z — Tooling: `install.sh` (symlink, refuse overwrite) and `validate.sh`

- **Status:** Accepted
- **Context:** D-001 requires a safe install mechanism; D-003 requires
  mechanical frontmatter validation. Hand-rolled `ln -s` and eyeballing
  frontmatter don't scale and are error-prone.
- **Decision:** `scripts/install.sh [--dry-run] [target]` symlinks each
  `skills/<name>/` into the target (default `~/.agents/skills`),
  is idempotent, and refuses to overwrite anything that is not already
  a symlink to the matching source. `scripts/validate.sh` checks every
  `SKILL.md` frontmatter and exits non-zero on any failure.
- **Consequences:** Installing/updating skills is one command;
  validation runs before every commit that touches a skill. Both
  scripts are POSIX `sh` with no dependencies beyond coreutils.
