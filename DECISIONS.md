# Decisions

Timestamped log of major decisions for this repository. Newest entries
are added at the top; never rewrite history here — supersede an
entry with a new one that references it.

Format: `D-NNN — YYYY-MM-DDTHH:MMZ — Title`, with Status, Context,
Decision, and Consequences.

---

## D-013 — 2027-01-02T07:36Z — Skills are harness-agnostic; descriptions are the auto-activation signal

- **Status:** Accepted
- **Context:** The user asked that (1) the skills not be Zed-only —
  other harnesses should be able to use them — and (2) the harness,
  not the user, decide when a skill is relevant and load it
  automatically. Separately, a strict YAML loader rejected the
  security-audit description ("Invalid YAML frontmatter"): a
  colon-space inside a plain scalar, which validate.sh had never
  checked.
- **Decision:** Skills are written harness-agnostic: no Zed-only
  mechanics; harness-native tools appear only as labeled examples
  (e.g. Zed's EnterWorktree). The `description` frontmatter is the
  activation contract — trigger-rich, valid YAML (no colon-space
  in the value; validate.sh now enforces this), matched by the
  harness automatically; users never invoke skills by hand.
- **Consequences:** Any harness that reads `SKILL.md` files can use
  the collection, and auto-activation works because descriptions
  are explicit trigger lists (the score's description dimension
  already measures this). Trade-off: Zed-specific conveniences are
  softened to examples.

## D-012 — 2026-12-31T02:14Z — Decision log runs newest-first

- **Status:** Accepted
- **Context:** Since D-001 this log appended newest entries at the
  bottom. The user asked to reverse that: the latest decisions should
  be the first thing a reader sees.
- **Decision:** Newest entries are added at the top, directly under
  the header. D-001–D-011 were reordered to match; entry content is
  unchanged — position only. The never-rewrite rule stands: supersede
  an entry with a new one that references it.
- **Consequences:** Latest thinking is read first, and adding an
  entry no longer means scrolling past the whole log. Trade-off:
  reading order no longer matches git history for pre-D-012 entries;
  the reorder is a pure move, verifiable in the commit diff.

## D-011 — 2026-12-31T01:22Z — Add using-git-worktrees skill

- **Status:** Accepted
- **Context:** The user added a seventh skill, `using-git-worktrees`
  — ensure feature work happens in an isolated workspace: detect
  existing isolation first (linked worktree vs. submodule), prefer
  the harness's native worktree tools, fall back to manual
  `git worktree add` only when no native tool exists, verify the
  worktree directory is git-ignored, and establish a clean test
  baseline before starting work. Single `SKILL.md`, no supporting
  files.
- **Decision:** Accept the skill; a domain-expert improvement pass
  follows (D-009) to bring it into the repo section format and
  under the 150-line size cap.
- **Consequences:** The repo now covers workspace isolation for
  feature work. The skill deliberately references harness-native
  tools (e.g. `EnterWorktree`), which are Zed-specific — appropriate
  for a Zed skills repo.

## D-010 — 2026-12-31T01:07Z — Add test-driven-development; first skill with supporting files

- **Status:** Accepted
- **Context:** The user added a sixth skill, `test-driven-development`
  — the red → green loop as a reference that makes the loop produce
  tests worth keeping (what a good test is, seams, anti-patterns,
  rules of the loop). It ships two supporting files: `tests.md`
  (good/bad test examples) and `mocking.md` (when and how to mock).
  D-003 allowed single-file skills "for now" and required a decision
  entry before adding supporting files.
- **Decision:** Accept the skill with its supporting files. Pattern:
  `SKILL.md` remains the trigger + principles + checklist entry
  point that Zed loads and that `validate.sh`/`score.sh` judge;
  supporting files hold extended examples, are linked from
  `SKILL.md`, and are read on demand. `install.sh` already symlinks
  the whole skill directory, so installs are unaffected.
- **Consequences:** The skill format now allows per-skill supporting
  files when a DECISIONS entry records why. Trade-off: the repo is
  no longer strictly one-file-per-skill; the score still measures
  only `SKILL.md`, so supporting files must stay optional reading,
  not required steps.

## D-009 — 2026-12-30T23:36Z — Measured improvement workflow: expert subagent per skill; scores in commit bodies

- **Status:** Accepted
- **Context:** The user asked that improvements be suggested and
  implemented by a subagent that is an expert in each skill's domain,
  and that all commits in this directory include before/after
  scores going forward.
- **Decision:** Skill improvement passes run one domain-expert
  subagent per skill, each with a disjoint write scope (exactly one
  `skills/<name>/SKILL.md`). Every commit that changes a skill
  includes the `scripts/score.sh` before/after totals in its body
  (dimension deltas when useful); never commit a score decrease
  without an explicit justification. `AGENTS.md` encodes this as a
  hard rule.
- **Consequences:** Each skill improves under focused domain
  expertise, and history shows what changed and by how much.
  Trade-off: longer commit messages; scores add noise for readers
  who only want the diff.

## D-008 — 2026-12-30T23:36Z — Skill quality is measured: `scripts/score.sh` (0–100)

- **Status:** Accepted
- **Context:** The user asked for a framework to measure skill
  improvements, with before/after scores in every commit. Prose
  reviews are not reproducible; a deterministic script is, and its
  dimensions can be taken from this repo's own definition of a good
  skill (AGENTS.md rule 6).
- **Decision:** `scripts/score.sh` scores every `skills/*/SKILL.md`
  0–100 across eight dimensions: format (10), description (10),
  triggers (10), checklist (20), failure-modes (15), done-when (15),
  concreteness (10), size (10). POSIX `sh` + `awk`, no dependencies;
  `scripts/score.sh <skill>` prints per-dimension detail. The score
  is a proxy, not a goal: the size dimension stops paying past 150
  lines and the done-when/concreteness dimensions only pay for
  bullets that contain real code, so padding is self-defeating.
- **Consequences:** Improvement passes and reviews have numbers to
  compare, and commit bodies show what moved. Trade-off: any metric
  can be gamed, so reviewers still read diffs, and a score decrease
  requires explicit justification in the commit body.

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
