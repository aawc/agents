---
name: pages-deploy-troubleshooting
description: Diagnose GitHub Pages deployments that are stale, out of sync, or failing — especially gh-pages branch drift versus Actions-based deploys. Use whenever Pages does not update after a push, the live site differs from the source branch, a deploy workflow fails (permissions, artifact errors), 404s/stale content appears after a build, or a custom domain serves the wrong thing — to establish the single source of truth and resync safely.
---

# Pages Deploy Troubleshooting

The failure this skill prevents: **two deploy mechanisms fighting
over one site** — a published `gh-pages` branch *and* an Actions
workflow each deploying it. Diagnose the mechanism first.

## When to use

- Push succeeded but the live site didn't change (or changed backwards)
- `gh-pages` content differs from what the source branch builds
- Pages deploy (branch build or Actions run) fails or is stuck
- 404s, stale CSS/JS, or old posts served after a deploy
- Workflow is green but the site shows old or empty content
- Custom domain 404s or serves the wrong site; `github.io` URL differs
- Settings → Pages shows an error banner or "DNS check in progress"

## Principle: one source of truth

A Pages site has exactly **one** deploy mechanism:

1. **Branch publishing:** Pages builds a branch (`main` or `gh-pages`)
   directly. No workflow. Hand-pushed commits to `gh-pages` are "real".
2. **Actions publishing:** a workflow (`actions/deploy-pages`) deploys
   an artifact. Any `gh-pages` branch is a leftover — hand edits to it
   are overwritten on the next deploy.

Never run both; never hand-edit an Actions deploy's output branch.

## Checklist

### 1. Identify the deploy mechanism

```sh
gh api repos/{owner}/{repo}/pages --jq '{build_type, source, status, cname, https_enforced}'
# "workflow" => Actions, "legacy" => branch; 404 => Pages off/no access
grep -rl 'actions/deploy-pages' .github/workflows/
gh run list --limit 5                          # recent runs + conclusions
```

If `gh` is unavailable, Settings → Pages shows the same facts.

### 2. Check the last deploy's outcome

```sh
gh run view <id> --log-failed                  # Actions mode: why it failed
gh run cancel <id> && gh run rerun <id>        # stuck run: cancel, retry
gh api repos/{owner}/{repo}/pages/builds/latest --jq '{status, commit, error}'
gh api -X POST repos/{owner}/{repo}/pages/builds   # branch mode: request a build
```

A branch-build `status: "errored"` leaves the *previous* version live
— it looks exactly like "my push did nothing". For Jekyll build errors
(gems, safe mode, `Gemfile.lock`), see `github-pages-jekyll`.

### 3. Compare source vs. live

```sh
git fetch origin
git ls-tree -r --name-only origin/main | sort > /tmp/src.txt
git ls-tree -r --name-only origin/gh-pages 2>/dev/null | sort > /tmp/pages.txt
diff /tmp/src.txt /tmp/pages.txt                # structural drift (branch mode)
curl -sI https://<owner>.github.io/<repo>/      # what is served right now?
```

For Jekyll sites, compare against a local `bundle exec jekyll build`
output — live should match `_site/`, not the raw source tree.

### 4. Inspect what Pages actually received (Actions mode)

```sh
gh run download <id> --name github-pages --dir /tmp/pages-artifact
mkdir -p /tmp/pages-site && tar -xf /tmp/pages-artifact/artifact.tar -C /tmp/pages-site
diff -r /tmp/pages-site _site                   # deployed artifact vs. local build
```

A green deploy of a stale artifact (wrong `upload-pages-artifact`
`path:`, or racing deploy runs) explains "green deploy, site unchanged".

### 5. Resync — Actions mode

Fix the error and redeploy; delete the stale `gh-pages` branch so
nobody hand-edits it again:

```sh
gh run rerun <id>                              # or retrigger via a new push
git push origin --delete gh-pages
```

Prevent recurrence: `concurrency: group: pages` + `cancel-in-progress:
true` (no racing deploys), `permissions: pages: write, id-token: write`.

### 6. Resync — branch mode (`gh-pages` publishing)

Push the *built output* in one deliberate sync — after confirming
`gh-pages` holds no hand-made commits worth keeping (else stop and ask).

```sh
bundle exec jekyll build                         # or the site's build command
git -C _site init && git -C _site add -A
git -C _site commit -m "Sync gh-pages from main <short-sha>"
git -C _site remote add origin https://github.com/<owner>/<repo>.git
git -C _site fetch origin gh-pages               # lease baseline (skip if new)
git -C _site push --force-with-lease origin HEAD:gh-pages
```

`--force-with-lease` needs the remote-tracking ref the fetch creates;
never bare `--force`. Keep `CNAME` and `.nojekyll` in the build output.

### 7. Verify live, from outside

```sh
curl -sIL https://<owner>.github.io/<repo>/      # follows redirect to custom domain
curl -s "https://<site>/?v=$(date +%s)" | grep -F '<new-content-marker>'
curl -sI https://<site>/<asset> | grep -iE 'HTTP/|cache-control|age|x-cache'
gh api repos/{owner}/{repo}/pages --jq .status   # "built" once the deploy lands
dig +short <custom-domain>                        # apex: four 185.199.x.153 A records
dig +short www.<custom-domain>                    # subdomain: CNAME <owner>.github.io
```

Verify the specific stale thing, not just the homepage. `x-cache: HIT`
+ `age` near 600 means edge cache — HTML caches ~10 min; bust or wait.

## Common failure modes

| Symptom | Likely cause | Fix |
|---|---|---|
| Push to `main`, site unchanged | Actions deploy failed; old artifact still live | Fix the error, `gh run rerun <id>` |
| Site reverts to older version | Two mechanisms fighting, or two deploy runs racing | Pick one; add `concurrency: group: pages` |
| Hand edit on `gh-pages` vanishes | Actions deploy overwrote it | Edit source branch, redeploy via workflow |
| `deploy-pages` fails with 403 | Workflow missing `permissions: pages: write, id-token: write` | Add the `permissions` block to the job |
| Deploy green, site old/empty | Artifact built from wrong `path:`, or stale | Inspect the `github-pages` artifact (step 4) |
| Build succeeds, 404 on subpaths | `baseurl` wrong for project site | Set `baseurl: /<repo>`; use `relative_url` |
| 404s under `_next/` or any `_dir` | Branch publish ran Jekyll; missing `.nojekyll` | Add empty `.nojekyll` to the published root |
| Old CSS/JS served | Browser/CDN cache of unchanged asset URLs | Fingerprint assets; check `age`/`x-cache` first |
| Custom domain 404s | DNS not pointing at Pages, or `CNAME` file missing from published root | `dig`; keep `CNAME` in branch/artifact root |

## Done when

- Mechanism identified via `gh api repos/{owner}/{repo}/pages --jq .build_type`
- Losing mechanism removed or ignored: `git push origin --delete gh-pages`
- Drift named: source vs `_site/` vs live (`diff -r /tmp/pages-site _site`)
- Resync was mechanism-appropriate; branch sync used `--force-with-lease` only
- Live verified from outside: `curl -sIL` 200 + the stale marker present
- Cache ruled out: `age`/`x-cache` checked or `?v=$(date +%s)` fetch shows new
