# Design

This document describes the design of the agent-skills repository under
`agents/` (the repo root is the project root). It is the reference for
"why is it shaped this way"; `README.md` is the user-facing summary and
`AGENTS.md` is the agent-facing operating rules. `DECISIONS.md` records
every major decision with a timestamp.

## Goal

Create the agent skills the user asked for (five initially, D-002;
added to over time — D-010, D-011), in a form that can be published
to a public GitHub repo, while keeping the skills themselves small,
trigger-driven, and checklist-driven (`SKILL.md` with YAML
frontmatter, triggers, and checklists; some skills carry supporting
files, D-010) — and harness-agnostic, with the `description` as the
auto-activation signal (D-013).

## Constraints and assumptions

1. The repo will be public. Therefore: secrets are ignored by default
   (`.gitignore`), an MIT `LICENSE` is included, and the security-audit
   skill is part of the workflow.
2. The skills were previously available as global skills in
   `~/.agents/skills/`. Since the repo itself will be published, the
   canonical copy lives in this repo (`agents/skills/<name>/SKILL.md`).
3. Harnesses discover skills from `~/.agents/skills/<name>/SKILL.md`
   or `<project>/.agents/skills/<name>/SKILL.md` — Zed and others
   that support the convention (D-013). The repo must therefore be
   installable into whichever location the harness reads.
4. The user asked for "A/C in repo skills/, B in ~/.agents/skills/" — but
   also said the repo contents will be posted to a public GitHub repo.
   Copying the skills into `~/.agents/skills/` would create two sources
   of truth that drift (the exact bug class the skills are meant to
   prevent). Decision: keep one canonical source in this repo and
   install by **symlink**, never by copy.

## Layout

```
agents/                       (repo root)
├── .gitignore                # secrets, OS/editor noise, local tooling state
├── LICENSE                   # MIT
├── README.md                 # user-facing summary
├── AGENTS.md                 # agent operating rules
├── DESIGN.md                 # this file
├── DECISIONS.md              # timestamped decision log
├── skills/
│   ├── docker-compose-lifecycle/SKILL.md
│   ├── cloudflare-tunnel-dns/SKILL.md
│   ├── security-audit/SKILL.md
│   ├── github-pages-jekyll/SKILL.md
│   ├── pages-deploy-troubleshooting/SKILL.md
│   ├── using-git-worktrees/SKILL.md
│   └── test-driven-development/   # first skill with supporting files
│       ├── SKILL.md               # entry point Zed loads
│       ├── mocking.md             # when/how to mock (linked from SKILL.md)
│       └── tests.md               # good/bad test examples
└── scripts/
    ├── install.sh            # symlink skills/ into a target skills dir
    └── validate.sh          # check SKILL.md frontmatter/name rules
```

Note: the files above are relative to the repo root (the `agents/`
directory in this sandbox). Adjust the prefix when the repo is cloned
elsewhere.

## Decisions (summary)

- Single source of truth: `skills/` in this repo; installs are symlinks.
- Skills are minimal: one `SKILL.md` each, with frontmatter
  (`name`, `description`) and body instructions/checklists. No extra
  supporting files for now; the scripts and docs are repo-level, not
  skill-level.
- Public-repo safety: `.gitignore` excludes secrets and key material;
  `security-audit` skill enforces the habit.
- Docs kept in sync: README summarizes, DESIGN explains, AGENTS.md
  gives agent rules, DECISIONS.md logs major decisions with timestamps.
- Commits are atomic: one logical change per commit (scaffolding,
  each skill, scripts, docs).
- Quality is measured: `scripts/score.sh` scores skills 0–100
  (D-008); skill-changing commits carry before/after scores, and
  improvement passes use one domain-expert subagent per skill
  (D-009).
- Skills may carry supporting files when a DECISIONS entry records
  why (D-010); `SKILL.md` stays the entry point Zed loads, and
  `install.sh` symlinks the whole skill directory so supporting
  files install with it.
- Skills are harness-agnostic: no Zed-only mechanics, harness-native
  tools only as labeled examples; the `description` is the
  auto-activation signal and must be valid YAML (D-013).

## Tooling

- `scripts/validate.sh` — validates every `skills/*/SKILL.md`:
  frontmatter present, `name` matches the directory, name matches
  `^[a-z0-9]+(-[a-z0-9]+)*$` and is 1–64 chars, `description` is
  1–1024 chars.
- `scripts/score.sh [skill]` — deterministic 0–100 quality score per
  skill across eight dimensions (format, description, triggers,
  checklist, failure modes, done-when, concreteness, size). Exists
  so improvement passes are measurable: every skill-changing commit
  carries before/after scores in its body (D-008/D-009). Dimensions
  mirror AGENTS.md's definition of a good skill; anti-gaming is
  built in — full size marks stop at 150 lines, and the
  done-when/concreteness dimensions only pay for bullets that
  contain real code. POSIX `sh` + `awk`, no dependencies.
- `scripts/install.sh [--dry-run] [target]` — creates symlinks in
  `target` (default `~/.agents/skills`). Idempotent: re-running is a
  no-op for already-linked skills; refuses to overwrite anything that
  is not a symlink to the matching source.

## Maintenance rules

1. After editing any `SKILL.md`, run `scripts/validate.sh`; fix
   frontmatter before committing.
2. After editing any skill or doc, update README/AGENTS/DECISIONS if
   the change affects scope, triggers, or workflow.
3. Never commit secrets; never copy skill files into `~/.agents/skills/`
   by hand — use `scripts/install.sh`.
4. Keep commits atomic and descriptive.
5. Run `scripts/score.sh` before and after any skill edit; put the
   before/after totals in the commit body. Never commit a score drop
   without saying why.
