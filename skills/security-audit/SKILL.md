---
name: security-audit
description: Audit a repository (especially one headed for a public GitHub repo) for leaked secrets, credentials, and unsafe exposure before pushing or publishing. Use before any public push/release, when adding .env/keys/tokens/config files, after copying files from private systems, or whenever a secret may have been committed — including checking git history, not just the working tree.
---

# Security Audit

Assume everything committed to a public repo is public **forever**, including
deleted files — they live on in git history, forks, and caches. The audit
therefore covers history, not just the current tree, and a found secret is
treated as compromised until rotated.

## When to use

- Before the first push to a public repo, and before any public release
- Before committing config, `.env*`, key material, compose files, or
  tunnel/CI configuration copied from a private system
- After any "did I just commit that?" moment
- Periodically on repos that hold deployment or infrastructure config

## Principles

1. **History counts.** `git rm` / deleting a file does not un-leak a secret.
   A leaked credential must be **rotated/revoked**; history rewriting is
   secondary and only helps if done before anyone fetches.
2. **Never print a found secret.** Report file, line, and type only
   ("AWS key at `config.yml:12`"), never the value. Redact in all output.
3. **`.gitignore` is a seatbelt, not a vault.** Verify with `git status` and
   `git ls-files` what is actually tracked; ignore rules don't untrack
   already-tracked files.
4. **Fail closed.** If a scan tool is unavailable, do the manual greps below
   and say the automated scan was skipped — don't report "clean" on a scan
   that never ran.

## Checklist

### 1. Establish exposure

```sh
git remote -v                       # where will this go? public or private?
git status --porcelain              # untracked/modified files about to be added
git ls-files                        # everything currently tracked
```

Check the remote's visibility if it's already on GitHub (`gh repo view
--json visibility` where `gh` is available). A private remote lowers urgency
but does not make committed secrets safe to publish later.

### 2. Scan the working tree

```sh
# Secret-shaped strings (adjust to the stack; report matches redacted)
grep -RInE '(api[_-]?key|secret|token|password|passwd|private[_-]?key)\s*[:=]' \
  --exclude-dir=.git --exclude-dir=node_modules --exclude-dir=_site .
grep -RInE '-----BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY-----' --exclude-dir=.git .
grep -RInE '(ghp_|github_pat_|sk-[A-Za-z0-9]|AKIA[0-9A-Z]{16}|xox[baprs]-)' \
  --exclude-dir=.git .
```

Also eyeball the usual suspects by name: `.env*` (except `.env.example` with
placeholder values), `*.pem`, `*.key`, `credentials.json`, `*.p12`,
`.tunnel-token`, CI secrets files, `cloudflared/` credential JSONs.

### 3. Scan git history

```sh
git log --all --oneline --name-only --pretty=format: | sort -u   # every path ever committed
git log --all -p -S 'password' --oneline | head                  # pickaxe for secret-shaped additions
```

If available, run a dedicated scanner and report its verdict honestly:

```sh
command -v gitleaks  && gitleaks detect --no-banner --redact
command -v trufflehog && trufflehog git file://. --only-verified
```

### 4. Check ignore rules actually work

```sh
git check-ignore -v .env config/credentials.json example.pem   # must print a rule for each
git ls-files | grep -E '\.env|credentials|\.pem$|\.key$'        # must print nothing
```

If a secret file is tracked, untrack it (`git rm --cached <file>`) — and
remember step 5 still applies if it was ever pushed.

### 5. Remediate findings

For each finding, in order:

1. **Rotate/revoke the credential first.** Deleting the file is not enough.
2. Remove it from the working tree; replace with an env var / secret store
   reference and a placeholder in `.env.example`.
3. If it was pushed anywhere: rewrite history (`git filter-repo`) or accept
   the repo is burned and rotate everything in it. Tell the user which
   happened — never silently rewrite published history.
4. Add/extend `.gitignore` so the class of file can't recur.

### 6. Broader public-repo hygiene

- Personal data: real names/emails in config, home-directory paths
  (`/home/<user>/…`), internal hostnames/IPs, customer data in fixtures.
- File permissions on committed scripts (executable bit where intended,
  no world-writable anything).
- Dependency risk: lockfiles committed, no `curl | sh` installers pinned to
  nothing, base images pinned (see `docker-compose-lifecycle`).
- Jekyll/Pages sites: `_config.yml` excludes cover secrets; no drafts with
  credentials published (see `github-pages-jekyll`).

## Common failure modes

| Symptom | Likely cause | Fix |
|---|---|---|
| Secret in `.env` committed | `.env` tracked before ignore rule existed | Rotate, `git rm --cached`, fix `.gitignore` |
| Scanner clean, secret still found manually | Scanner not run / wrong scope | Run history scan; report tool gaps honestly |
| "I deleted it" but it's still public | History retains deleted blobs | Rotate credential; rewrite history if pre-public |
| Placeholder looks real | `.env.example` copied from real `.env` | Replace values with obvious placeholders (`changeme`, `xxx`) |
| Personal paths in committed config | Config copied from a workstation | Parameterise with env vars; scrub paths |

## Done when

- Working tree **and** git history scanned; tool used (or its absence) stated
- `git ls-files` contains no secret-shaped paths; `.gitignore` verified with
  `git check-ignore`
- Every finding rotated/revoked or explicitly reported as unrotated risk
- No secret value was printed in any output, log, or commit message
- Repo visibility confirmed before any push
