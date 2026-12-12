# Agent Skills

A small, public collection of [Zed](https://zed.dev) agent skills —
reusable `SKILL.md` instruction sets that an agent loads on demand when
a task matches a skill's triggers. Each skill is a single `SKILL.md`
with YAML frontmatter, trigger conditions, and a checklist.

The canonical copy of every skill lives in this repo under `skills/`.
Installing is done by symlink (see below), so there is exactly one
source of truth and no copy drift.

## Skills

| Skill | Purpose | Triggers (summary) |
|---|---|---|
| [`docker-compose-lifecycle`](skills/docker-compose-lifecycle/SKILL.md) | Manage Compose stacks through their full lifecycle without configuration drift | Starting/stopping/rebuilding stacks, editing `compose.yml`/`.env`, port/volume changes, "config edit had no effect" |
| [`cloudflare-tunnel-dns`](skills/cloudflare-tunnel-dns/SKILL.md) | Manage Cloudflare Tunnel ingress rules and DNS routing | Adding/changing tunnel hostnames, CNAME routes to `*.cfargotunnel.com`, 502/1033/404 through a tunnel |
| [`security-audit`](skills/security-audit/SKILL.md) | Audit a repo for leaked secrets before publishing | Before any public push/release, adding config/key files, checking git history for secrets |
| [`github-pages-jekyll`](skills/github-pages-jekyll/SKILL.md) | Build and maintain a Jekyll site on GitHub Pages | Editing `_config.yml`/`Gemfile`/layouts/posts, local-vs-Pages build differences, `baseurl` problems |
| [`pages-deploy-troubleshooting`](skills/pages-deploy-troubleshooting/SKILL.md) | Diagnose stale/out-of-sync Pages deploys | Site not updating after push, `gh-pages` drift vs. Actions deploys, failed deploy workflows |

## Install

Skills are discovered by Zed from `~/.agents/skills/<name>/SKILL.md`
(global) or `<project>/.agents/skills/<name>/SKILL.md` (project-local).
This repo's `skills/` directory is the canonical source; install by
symlinking:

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

## Repository layout

```
skills/<name>/SKILL.md   # the skills (canonical source)
scripts/install.sh       # symlink skills into a Zed skills directory
scripts/validate.sh      # validate SKILL.md frontmatter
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
3. Update the skills table above, `DESIGN.md` if layout/workflow
   changes, and add a `DECISIONS.md` entry for major decisions.
4. Commit atomically: one skill (plus its doc updates) per commit.

See `AGENTS.md` for the full rules and `DECISIONS.md` for the history
of decisions behind this layout.

## License

MIT — see [`LICENSE`](LICENSE).
