---
name: github-pages-jekyll
description: Build, serve, and maintain a Jekyll site deployed via GitHub Pages. Use whenever editing _config.yml, Gemfile, layouts, includes, posts, or front matter on a Pages site, debugging local-vs-Pages build differences, baseurl/url problems, broken links or 404s, safe-mode/plugin allowlist constraints of the github-pages gem, or pages that render raw Markdown/Liquid.
---

# GitHub Pages Jekyll

GitHub Pages is not "Jekyll, but hosted" — it runs the pinned
`github-pages` gem in **safe mode** with `JEKYLL_ENV=production`, on
UTC clocks. A newer local Jekyll, a custom plugin, or dev defaults
can silently build differently (or not at all) on Pages. Reproduce
the Pages build locally before debugging anything else.

## When to use

- Editing `_config.yml`, `Gemfile`, layouts/includes, posts, or assets
- Local build works but Pages differs (or vice versa)
- Broken CSS/JS/images, wrong URLs, 404s on subpaths, missing posts
- Adding a theme, plugin, gem dependency, or markdown engine
- Liquid or Markdown in a page renders literally or not at all
- `site.github` empty locally, or `jekyll-github-metadata` warnings

## Principles

1. **Match the production toolchain locally.** Build with the
   `github-pages` gem, not a bare latest `jekyll`. The Pages builder
   ignores your `Gemfile` and runs its own pinned set; your Gemfile
   exists to reproduce that set locally.
2. **Safe mode is law.** Custom plugins never run on Pages. A feature
   must come from the gem's allowlist (e.g. `jekyll-sitemap`,
   `jekyll-feed`, `jekyll-redirect-from`, `jekyll-remote-theme`) or
   the site needs a different host — decide explicitly.
3. **`url` + `baseurl` are the most common breakage.** Project sites
   live under `/<repo>/`; user/org sites and custom domains live at
   `/`. Pages never sets `baseurl` for you. Assets and internal links
   use `relative_url` (prepends `baseurl`); canonical/feed URLs use
   `absolute_url`. Never hardcode `/…`.
4. **Pages differs from local defaults.** Pages forces safe mode,
   kramdown, `JEKYLL_ENV=production`, and UTC; future-dated posts
   stay hidden. Build with those settings before pushing — a local
   `--safe` build is the cheapest CI you have.

## Checklist

### 1. Inspect the setup

```sh
ls _config.yml Gemfile Gemfile.lock _layouts _includes _posts 2>/dev/null
cat _config.yml    # url, baseurl, theme/remote_theme, plugins, include
cat Gemfile        # github-pages gem? which group?
ls CNAME 2>/dev/null    # custom domain => baseurl stays empty
```

### 2. Match the Pages toolchain

```sh
bundle install
bundle update github-pages    # move to what Pages runs now
bundle info github-pages      # confirm the resolved version
```

Pages publishes its exact dependency versions at
https://pages.github.com/versions — check it before blaming content.
`Gemfile` pins are for local reproduction only.

### 3. Build exactly like Pages

```sh
JEKYLL_ENV=production bundle exec jekyll build --safe
bundle exec jekyll doctor                  # config sanity checks
bundle exec jekyll build --safe --trace   # full backtrace on failure
```

Without `--safe`, a local build can pass where Pages fails (custom
plugins). `jekyll serve` defaults to `JEKYLL_ENV=development`, so
markup gated on `{% if jekyll.environment == "production" %}` needs
the explicit env var to show up locally.

### 4. Serve and click through

```sh
bundle exec jekyll serve --safe    # http://localhost:4000<baseurl>/
```

Click through: home, one post, one asset, one subdirectory page. For
a project site the path must include `baseurl` — if the site answers
at `/` itself, `baseurl` is unset locally and Pages URLs will differ.

### 5. Audit the built output, not the source

```sh
grep -RInE 'href="/|src="/' _site --include='*.html' | head
grep -RIn 'localhost:4000' _site | head
find _site -name '*.html' | head -n 20
```

`_site/` is what Pages serves. On a project site, `href="/…"` URLs
ignore `baseurl` — fix with `{{ '/assets/x.css' | relative_url }}`.
Never commit `_site/`.

### 6. Check posts and front matter

```sh
ls _posts                              # filenames: YYYY-MM-DD-title.md
head -n 10 _posts/2026-01-01-example.md    # layout, date, published
date -u                               # Pages builds in UTC; future = hidden
```

A post is skipped if `date:` is in the future (UTC), `published:
false` is set, or the filename breaks `YYYY-MM-DD-title.md`. Quote
front-matter values containing colons. A page whose Liquid renders
literally has no front matter — add a `---` block.

### 7. Push and confirm

```sh
git status     # source only: no _site/, no stray artifacts
git push
curl -fsS -o /dev/null -w '%{http_code}\n' https://USER.github.io/REPO/
```

Then curl one post and one asset the same way. If the deploy is
late, stale, or half-updated, switch to `pages-deploy-troubleshooting`
(branch-vs-Actions, one deploy mechanism).

## Common failure modes

| Symptom | Likely cause | Fix |
|---|---|---|
| Unstyled on Pages only | Asset URLs ignore `baseurl` | `relative_url` filter; `baseurl: /<repo>` for project sites |
| Works locally, fails on Pages | Newer local Jekyll, custom plugin, no `--safe` | Build with `github-pages` gem + `--safe` |
| New post not live | Future `date:` (UTC), `published: false`, bad filename | Fix front matter or `YYYY-MM-DD-title.md` name |
| Custom domain serves wrong paths | `baseurl` set despite `CNAME`; `url` still `github.io` | Empty `baseurl`; set `url:` to the custom domain |
| Plugin or theme feature absent | Not in the `github-pages` allowlist | Use an allowlisted plugin/theme or move hosting |
| Dev links in production HTML | Hardcoded `localhost` or `/` URLs | `relative_url`, `absolute_url`, `site.url` |
| Pages serves raw HTML, no build | `.nojekyll` file present | Delete `.nojekyll` so Jekyll runs |
| Folder missing from `_site` | Directory name starts with `_` | Rename it or list it under `include:` |
| Markdown renders differently | Pages runs kramdown only | Use `markdown: kramdown` locally |
| `site.github` empty locally | `jekyll-github-metadata` lacks repo context | Set `repository: owner/repo` in `_config.yml` |

## Done when

- `JEKYLL_ENV=production bundle exec jekyll build --safe` succeeds
- `_site/` audited: no `href="/` or `localhost` hits that ignore `baseurl`
- Every feature survives `--safe`: no plugin outside the allowlist
- Posts present: `YYYY-MM-DD` filenames, no future `date:` in UTC
- Live site returns `200` for home, one post, one asset after deploy
- `_site/` not committed; `Gemfile.lock` committed when dependencies changed
