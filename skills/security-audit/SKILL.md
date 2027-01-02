---
name: security-audit
description: Audit a repository (especially one headed for a public GitHub repo) for leaked secrets across 3 surfaces — working tree, full git history (--all refs, reflogs, unreachable blobs), and .gitignore coverage. Use before any public push/release, when adding .env/keys/tokens/config files, after copying files from private systems, or whenever a secret may have been committed — rotate first, then remove, rewrite history only if unpublished.
---

# Security Audit

Everything committed to a public repo is public **forever** — deleted files
live on in git history, forks, and caches. So audit history, not just the
tree, and treat every found secret as compromised until rotated.

## When to use

- Before the first push to a public repo, and before any public release
- Before committing config, `.env*`, key material, compose files, or
  tunnel/CI configuration copied from a private system
- When a repo's visibility flips private → public, or a remote is added
- After any "did I just commit that?" moment
- When GitHub push protection blocks a push or secret scanning fires
- Periodically on repos that hold deployment or infrastructure config

## Principles

1. **History counts.** `git rm` doesn't un-leak a secret. A leaked credential
   must be **rotated/revoked**; rewriting history only helps before anyone fetches.
2. **Never print a found secret.** Report `file:line` and type only
   ("AWS key at `config.yml:12`"), never the value.
3. **`.gitignore` is a seatbelt, not a vault.** Verify with `git status`
   and `git ls-files`; ignore rules don't untrack already-tracked files.
4. **Scanners under-report.** Config scanners miss custom or internal token
   formats; the manual passes below are the audit, scanners the accelerator.
5. **Fail closed.** If no scanner is installed, run the manual passes
   and say so — never report "clean" on a scan that didn't run.

## Checklist

### 1. Establish exposure

```sh
git remote -v                        # every remote, fetch and push — public or private?
git status --porcelain               # untracked/modified files about to be added
git ls-files                         # everything currently tracked
```

Check visibility with `gh repo view --json visibility` if `gh` is available.
A private remote lowers urgency but doesn't make secrets safe to publish.

### 2. Scan the working tree

```sh
# file:line only — cut strips the matched text so values never print
grep -RInE '(api[_-]?key|secret|token|password|passwd|private[_-]?key)[[:space:]]*[:=]' \
  --exclude-dir=.git --exclude-dir=node_modules . | cut -d: -f1-2
grep -RInE '(ghp_|gho_|github_pat_|glpat-|npm_[A-Za-z0-9]|sk-[A-Za-z0-9_-]{20,}|AKIA[0-9A-Z]{16}|xox[baprs]-|xapp-|AIza[0-9A-Za-z_-]{35}|eyJ[A-Za-z0-9_-]+\.eyJ|-----BEGIN [A-Z ]*PRIVATE KEY-----)' \
  --exclude-dir=.git . | cut -d: -f1-2
grep -RIlE '(postgres(ql)?|mysql|mongodb(\+srv)?|redis|amqp|https?)://[^/@[:space:]]+@' \
  --exclude-dir=.git .
```

Eyeball the usual suspects by name: `.env*` (except placeholder-only
`.env.example`), `*.pem`, `*.key`, `*.p12`, `credentials.json`, `.npmrc`,
`*.tfstate`, CI and tunnel credential files.

### 3. Scan git history

`--all` misses reflog-only and unreachable objects — scan those too:

```sh
git log --all --name-only --pretty=format: | sort -u  # every path ever committed
git log --all --oneline -G'(ghp_|github_pat_|AKIA|BEGIN [A-Z ]*PRIVATE KEY)'
git log --all --oneline -G'(api[_-]?key|secret|token|password)[[:space:]]*[:=]'
git log -g --oneline | head -n 20                     # amended/rebased-away commits
git fsck --full --unreachable 2>/dev/null            # blobs from git add + git reset
```

### 4. Run dedicated scanners

```sh
command -v gitleaks && gitleaks detect --no-banner --redact
command -v trufflehog && trufflehog git file://. --only-verified
```

Report honestly: `gitleaks` exits 1 on leaks (a finding, not a crash). Scanner
output can contain raw values — summarize, never paste it.

### 5. Check ignore rules actually work

```sh
git check-ignore -v .env config/credentials.json example.pem  # a rule per path
git ls-files -i -c --exclude-standard  # tracked AND ignored — the rule is dead
git status --ignored --porcelain        # what ignore rules are catching
```

Untrack with `git rm --cached <file>`; step 6 applies if it was ever pushed.

### 6. Remediate findings

For each finding, in order:

1. **Rotate/revoke the credential first.** Deleting the file is not
   enough; verify the old credential no longer authenticates.
2. Remove it from the tree; replace with an env var or secret-store
   reference plus a placeholder in `.env.example`.
3. Search for reuse — the same secret in other repos or CI vars rotates too.
4. If pushed anywhere: rewrite history, or accept it's burned and rotate
   everything — tell the user which; never silently rewrite published history.

```sh
git rm --cached <file>                        # untrack; .gitignore keeps it out
git filter-repo --invert-paths --path <file>  # rewrite history (fresh clone only)
```

### 7. Broader public-repo hygiene

- Personal data: real names/emails, home paths (`/home/<user>/…`),
  internal hostnames/IPs, customer data in fixtures.
- Git stores only the executable bit — check `git ls-files -s` for `100755`.
- Dependency risk: lockfiles committed, no `curl | sh` installers, base
  images pinned (see `docker-compose-lifecycle`).
- Jekyll/Pages sites: `_config.yml` excludes cover secrets; no drafts
  with credentials published (see `github-pages-jekyll`).

```sh
git ls-files -s | grep -vE '^100(644|755)'  # symlinks and submodules to review
grep -E '://[^/@[:space:]]+@' .gitmodules   # credentials in submodule URLs
```

## Common failure modes

| Symptom | Likely cause | Fix |
|---|---|---|
| Secret in `.env` committed | Tracked before the ignore rule existed | Rotate, `git rm --cached`, fix `.gitignore` |
| "I deleted it" but it's still public | Deleted blobs stay reachable in history | Rotate; rewrite history only if never fetched |
| Force-pushed, secret still fetchable | Host retains unreachable commits; forks/PRs keep old heads | Rotate; ask GitHub Support to purge cached views |
| `.env` ignored but still tracked | Ignore rules never untrack existing files | `git rm --cached`; verify with `git ls-files -i -c` |
| `gitleaks` exit 1 read as a crash | Exit 1 means leaks found, not failure | Read the report; don't retry or ignore it |
| `--only-verified` comes back clean | Custom tokens can't be verified live | Re-run without the flag; triage unverified hits |
| Secret in a `git add`-ed then reset file | Blob is unreachable, not gone | `git fsck --unreachable`; `git gc --prune=now`; rotate if in doubt |
| Placeholder looks real | `.env.example` copied from a real `.env` | Replace values with obvious placeholders (`changeme`) |

## Done when

- `gitleaks detect` or manual greps covered tree **and** history (skips stated)
- `git log --all --oneline -G` clean for every known token prefix
- `git ls-files` has no secret-shaped paths; `git check-ignore -v` passes
- `git ls-files -i -c --exclude-standard` prints nothing
- Findings rotated and verified dead; unrotated reported as `file:line` risk
- No secret value appeared in any output, `git log`, or commit message
- `git remote -v` reviewed; visibility confirmed before any push
