---
name: pages-deploy-troubleshooting
description: Diagnose GitHub Pages deployments that are stale, out of sync, or failing — especially gh-pages branch drift versus Actions-based deploys. Use whenever Pages does not update after a push, the live site differs from the source branch, a deploy workflow fails, or 404/stale-content appears after a Jekyll build, to establish the single source of truth and resync safely.
---

# Pages Deploy Troubleshooting

The recurring failure this skill exists to prevent: **two deploy mechanisms
fighting over one site.** A `gh-pages` branch being published directly *and*
an Actions workflow deploying the same site will overwrite each other —
whoever deployed last wins, and the live site looks randomly stale. Diagnose
the mechanism before touching anything.

## When to use

- Push succeeded but the live site didn't change (or changed backwards)
- `gh-pages` branch content differs from what the source branch builds
- Pages deploy (branch build or Actions run) fails or is stuck
- 404s, stale CSS/JS, or old posts served after a deploy

## Principle: one source of truth

A Pages site has exactly **one** deploy mechanism:

1. **Branch publishing:** Pages builds/serves a branch (`main` or `gh-pages`)
   directly. No workflow. Hand-pushed commits to `gh-pages` are "real" here.
2. **Actions publishing:** a workflow (`actions/deploy-pages`) builds and
   deploys an artifact. The `gh-pages` branch, if it exists, is a leftover
   or a mirror — hand edits to it will be overwritten on the next deploy.

Never run both. Never hand-edit the output branch of an Actions deploy.
State which mechanism is authoritative before making any fix.

## Checklist

### 1. Identify the deploy mechanism

```sh
gh api repos/{owner}/{repo}/pages --jq '{status, source: .source, build_type}' 2>/dev/null
# source.branch / source.path  => branch publishing
# build_type == "workflow"     => Actions publishing
ls .github/workflows/ | grep -i pages        # deploy-pages workflow present?
gh run list --limit 5                        # recent workflow runs + conclusions
```

Also check Settings → Pages in the UI if `gh` is unavailable. Record:
mechanism, source branch/path, and last successful deploy time.

### 2. Compare source vs. live

```sh
git fetch origin
git ls-tree -r --name-only origin/main | sort > /tmp/src.txt
git ls-tree -r --name-only origin/gh-pages 2>/dev/null | sort > /tmp/pages.txt
diff /tmp/src.txt /tmp/pages.txt             # structural drift (branch mode)
curl -sI https://<owner>.github.io/<repo>/  # live status + cache headers
curl -s https://<owner>.github.io/<repo>/ | head -50   # what is actually served?
```

For Jekyll sites, compare against a local `bundle exec jekyll build`
output (see `github-pages-jekyll`) — the live site should match `_site/`,
not the raw source tree.

### 3. Check the last deploy

- **Actions mode:** `gh run view <id> --log-failed`. Usual culprits: Ruby/
  gem resolution failure, safe-mode plugin error, missing `Gemfile.lock`,
  wrong `baseurl` for the artifact path.
- **Branch mode:** Pages build failures surface as a failed commit status
  or a Pages error banner; check the commit's checks and the repo's Pages
  status. A broken build leaves the *previous* version live — which looks
  exactly like "my push did nothing".

### 4. Resync — according to the mechanism

**Actions mode (preferred fix):** delete or ignore the stale `gh-pages`
branch so nobody hand-edits it again, fix the workflow/build error, and
re-run the deploy (`gh run rerun <id>` or push an empty commit to trigger).
The artifact from the workflow is the only thing that should reach Pages.

**Branch mode (`gh-pages` publishing):** rebuild from source and push the
*built output* to `gh-pages` in one deliberate sync:

```sh
bundle exec jekyll build                     # or the site's build command
git -C _site init && git -C _site add -A
git -C _site commit -m "Sync gh-pages from main <short-sha>"
git -C _site push --force-with-lease origin HEAD:gh-pages
```

Use `--force-with-lease` (never bare `--force`) and only after confirming
`gh-pages` holds no hand-made commits worth keeping. If it does, stop and
ask — force-pushing over them destroys work.

**Either mode:** after resync, purge confusion, not just cache: hard-refresh
(`curl -H 'Cache-Control: no-cache'`), check CDN/edge caching delay
(Pages propagation is usually minutes), and verify a *changed* asset URL or
content marker actually appears live.

### 5. Verify live, from outside

```sh
curl -sI https://<site>/                     # 200, expected content-type
curl -s https://<site>/ | grep -F '<new-content-marker>'
curl -sI https://<site>/<asset>              # CSS/JS/images 200, not 404
dig +short <custom-domain>                   # if a CNAME/custom domain is involved
```

Verify the specific thing that was stale — not just that the homepage loads.

## Common failure modes

| Symptom | Likely cause | Fix |
|---|---|---|
| Push to `main`, site unchanged | Actions deploy failed; old artifact still live | Fix workflow error, rerun |
| Site reverts to older version | Stale `gh-pages` branch published over newer Actions deploy (or vice versa) | Pick one mechanism; remove/ignore the other |
| Hand edit on `gh-pages` vanishes | Actions deploy overwrote it | Edit source branch, redeploy via workflow |
| Build succeeds, 404 on subpaths | `baseurl` wrong for project site | Set `baseurl: /<repo>`; use `relative_url` |
| Old CSS/JS served | Browser/CDN cache of unchanged asset URLs | Fingerprint assets or hard-refresh to verify |
| Custom domain 404s | DNS/CNAME mismatch after resync | Check `CNAME` file in built output + `dig` |

## Done when

- Deploy mechanism (branch vs. Actions) identified and stated
- The losing/stale mechanism removed or explicitly ignored, so the fight
  can't recur
- Source, built output, and live site compared — drift named precisely
- Resync done by the mechanism-appropriate method (`--force-with-lease`
  only, with confirmation, for branch syncs)
- Live URL verified from outside with the previously-stale content present
