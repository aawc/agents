# Agent Skills

A small, public collection of agent skills — reusable `SKILL.md`
instruction sets that a harness loads on demand when a task matches a
skill's triggers. They work with [Zed](https://zed.dev) and any other
harness that reads the `SKILL.md` convention. Each skill is a single
`SKILL.md` with YAML frontmatter, trigger conditions, and a checklist.

The canonical copy of every skill lives in this repo under `skills/`.
Installing is done by symlink (see below), so there is exactly one
source of truth and no copy drift.

You never invoke a skill by hand: the harness reads each skill's
`description` and loads the skill automatically when your task matches
its triggers. Descriptions are therefore written as explicit trigger
lists, and they must stay valid YAML (no colon-space inside the value —
`scripts/validate.sh` enforces this).

## Skills

| Skill | Purpose | Triggers (summary) |
|---|---|---|
| [`docker-compose-lifecycle`](skills/docker-compose-lifecycle/SKILL.md) | Manage Compose v2 stacks through their full lifecycle without configuration drift | Starting/stopping/rebuilding stacks, editing `compose.yml`/`.env`/`env_file:`, port/volume/service changes, `restart`-vs-recreate confusion, sibling-DNS and healthcheck symptoms, ghost stacks |
| [`cloudflare-tunnel-dns`](skills/cloudflare-tunnel-dns/SKILL.md) | Manage Cloudflare Tunnel ingress rules and DNS routing | Adding/changing tunnel hostnames, CNAME routes to `*.cfargotunnel.com`, 502/1033/404 through a tunnel, connector health, `cloudflared` restarts, tunnel deletion |
| [`security-audit`](skills/security-audit/SKILL.md) | Audit a repo for leaked secrets before publishing (tree, full history, ignore rules) | Before any public push/release, adding config/key files, private→public visibility flips, GitHub push-protection or secret-scanning alerts, "did I just commit that?" moments |
| [`github-pages-jekyll`](skills/github-pages-jekyll/SKILL.md) | Build and maintain a Jekyll site on GitHub Pages | Editing `_config.yml`/`Gemfile`/layouts/posts, local-vs-Pages build differences, `baseurl` problems, raw Markdown/Liquid output, missing posts |
| [`pages-deploy-troubleshooting`](skills/pages-deploy-troubleshooting/SKILL.md) | Diagnose stale/out-of-sync Pages deploys | Site not updating after push, `gh-pages` drift vs. Actions deploys, failed deploy workflows, green-but-stale deploys, custom-domain 404s |
| [`test-driven-development`](skills/test-driven-development/SKILL.md) | Build features and fix bugs test-first with the red → green loop | Test-first requests, "red-green-refactor", choosing test seams, deciding what to mock, tests breaking on every refactor, suite green but feature broken |
| [`using-git-worktrees`](skills/using-git-worktrees/SKILL.md) | Isolated workspaces: detect first, native tools before git worktree, safe cleanup | Feature work needing isolation, implementation plans, worktree/EnterWorktree mentions, second-branch builds, stale worktree metadata |

## Install

Skills are discovered from `~/.agents/skills/<name>/SKILL.md` (global)
or `<project>/.agents/skills/<name>/SKILL.md` (project-local) by Zed
and other harnesses that support the convention. This repo's `skills/`
directory is the canonical source; install by symlinking — any
harness's skills directory works as a target:

```sh
# Global: available in every project
scripts/install.sh

# Project-local: available only in one project
scripts/install.sh /path/to/project/.agents/skills

# Preview without changing anything
scripts/install.sh --dry-run
```

`install.sh` is idempotent (re-running is a no-op for already-linked
skills) and refuses to overwrite anything that is not already a symlink
to the matching directory in this repo.

## Validate

After editing any `SKILL.md`, run:

```sh
scripts/validate.sh
```

It checks that every skill's frontmatter is present, that `name`
matches its directory and the Zed naming rules, and that
`description` is within the 1–1024 character limit.

## Score

`scripts/score.sh` gives every skill a deterministic 0–100 quality
score, so improvements can be measured instead of guessed:

```sh
scripts/score.sh                           # all skills + repo average
scripts/score.sh docker-compose-lifecycle  # per-dimension detail
```

| Dimension | Pts | Full marks require |
|---|---|---|
| format | 10 | frontmatter passes the `validate.sh` rules |
| description | 10 | ≥80 chars, trigger phrasing, a digit, a path |
| triggers | 10 | `## When to use` with ≥6 bullets |
| checklist | 20 | ≥7 numbered steps, ≥7 code blocks, every step carries code |
| failure-modes | 15 | table with ≥8 rows |
| done-when | 15 | ≥6 bullets, all containing a command or path |
| concreteness | 10 | ≥40 inline code spans |
| size | 10 | 30–150 lines (small-skill guardrail) |

Every commit that changes a skill carries the before/after score in
its body (see `DECISIONS.md` D-008/D-009). The score is a proxy, not
a goal: padding bullets to game it costs `size` and concreteness
points — tighten prose instead.

## Repository layout

```
skills/<name>/SKILL.md   # the skills (canonical source; may include
                         # supporting files, see DECISIONS.md D-010)
scripts/install.sh       # symlink skills into a Zed skills directory
scripts/validate.sh      # validate SKILL.md frontmatter
scripts/score.sh         # score SKILL.md quality 0–100
DESIGN.md                # why the repo is shaped this way
DECISIONS.md             # timestamped decision log
AGENTS.md                # operating rules for agents working in this repo
LICENSE                  # MIT
```

## Adding or changing a skill

1. Create `skills/<name>/SKILL.md` (name: lowercase, hyphens, matches
   the directory) with `name`/`description` frontmatter, triggers, and
   a checklist.
2. Run `scripts/validate.sh` and fix any failures.
3. Run `scripts/score.sh`; for edits, record the before/after totals
   in the commit body (see `DECISIONS.md` D-008/D-009).
4. Update the skills table above, `DESIGN.md` if layout/workflow
   changes, and add a `DECISIONS.md` entry for major decisions.
5. Commit atomically: one skill (plus its doc updates) per commit.

See `AGENTS.md` for the full rules and `DECISIONS.md` for the history
of decisions behind this layout.

## License

MIT — see [`LICENSE`](LICENSE).
