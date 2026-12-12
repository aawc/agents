---
name: github-pages-jekyll
description: Build, serve, and maintain a Jekyll site deployed via GitHub Pages. Use whenever editing _config.yml, Gemfile, layouts, includes, posts, or front matter on a Pages site, debugging local-vs-Pages build differences, baseurl/url problems, broken links/assets, or safe-mode/plugin constraints of the github-pages gem.
---

# GitHub Pages Jekyll

GitHub Pages is not "Jekyll, but hosted" — it runs the pinned `github-pages`
gem in **safe mode** with a fixed Jekyll version. Code that builds locally
with a newer Jekyll or a custom plugin can silently build differently (or
not at all) on Pages. Reproduce with the same gem locally before debugging
anything else.

## When to use

- Editing `_config.yml`, `Gemfile`, layouts/includes, posts, or assets
- Local build works but Pages differs (or vice versa)
- Broken CSS/JS/images, wrong URLs, 404s on subpaths, missing posts
- Adding a theme, plugin, or gem dependency

## Principles

1. **Match the production toolchain locally.** Use the `github-pages` gem
   (same version Pages resolves) rather than a bare latest `jekyll`.
2. **Safe mode is law.** Custom plugins do not run on Pages. If a feature
   needs a plugin, it must be one bundled/allowlisted by the `github-pages`
   gem, or the site needs a different host — decide explicitly.
3. **`url` + `baseurl` are the most common breakage.** Project sites live
   under `/<repo>/`; user/org sites and custom domains live at `/`. Assets
   and links must respect `baseurl` (`relative_url`), never hardcode `/…`.
4. **Build before you push.** `jekyll build` locally is the cheapest CI.

## Checklist

### 1. Inspect the setup

```sh
ls _config.yml Gemfile Gemfile.lock _layouts _includes _posts 2>/dev/null
cat _config.yml            # url, baseurl, theme, plugins, defaults, exclude
cat Gemfile                # github-pages gem? version pinned?
```

Note: theme (remote theme vs. gem theme), `plugins:` list, `defaults:` for
posts/pages, `permalink` style, `exclude:` entries, and whether a `CNAME`
file exists (custom domain ⇒ `baseurl` should be empty).

### 2. Build and serve locally, the Pages way

```sh
bundle install
bundle exec jekyll build            # production-equivalent build into _site/
bundle exec jekyll serve            # http://localhost:4000 (mind baseurl path)
bundle exec jekyll doctor           # config sanity checks
```

- If `bundle exec jekyll build` fails locally, fix that first — Pages will
  fail the same way, just slower and with worse logs.
- Serve and click through: home, a post, an asset (CSS/JS/image), and any
  page under a subdirectory. Check the browser URL includes `baseurl` for
  project sites.

### 3. Check the usual suspects

- **Assets 404 / unstyled site:** hardcoded `/assets/…` paths ignoring
  `baseurl`. Fix with `{{ '/assets/x.css' | relative_url }}`.
- **Links wrong on Pages, fine locally:** `url`/`baseurl` mismatch, or
  `jekyll serve` masking it. Compare rendered HTML in `_site/` against the
  live site.
- **Post missing:** future `date:`, `published: false`, wrong `_posts`
  filename format (`YYYY-MM-DD-title.md`), or a `defaults:` scope excluding
  it. Remember `--future`/`--drafts` are local-only conveniences.
- **Front matter surprises:** missing `layout:`, unquoted dates/colons
  breaking YAML, `categories`/`tags` changing permalinks unexpectedly.
- **Plugin ignored:** not in the `github-pages` allowlist, or safe mode
  disabled locally but enforced on Pages. Test with
  `bundle exec jekyll build --safe`.
- **Theme change broke everything:** remote themes fetch at build time;
  gem themes must be in the Gemfile. Pin versions; don't float.

### 4. Verify the built output, not the source

```sh
bundle exec jekyll build
grep -RIn 'href="/' _site --include='*.html' | head   # absolute paths ignoring baseurl?
ls _site                                              # expected pages/assets present?
```

`_site/` is what Pages serves (modulo its own rebuild). If it's wrong here,
it's wrong live. Never commit `_site/` (keep it in `.gitignore`).

### 5. Push and confirm

- Commit source only (`_config.yml`, content, layouts, `Gemfile.lock`).
- After push, confirm the Pages build/deploy succeeded (see
  `pages-deploy-troubleshooting` for branch-vs-Actions diagnosis) and curl
  the live URL: homepage, one post, one asset.

## Common failure modes

| Symptom | Likely cause | Fix |
|---|---|---|
| Unstyled site on Pages only | `baseurl` ignored by asset URLs | Use `relative_url`; set `baseurl: /<repo>` for project sites |
| Works locally, Pages build fails | Newer local Jekyll / custom plugin | Build with `github-pages` gem + `--safe` locally |
| New post not live | Future date, draft flag, filename format | Check front matter + filename; rebuild |
| Custom domain serves wrong paths | `baseurl` set despite `CNAME` | Empty `baseurl` when a custom domain is used |
| Theme/plugin silently absent | Not allowlisted by `github-pages` gem | Use a bundled plugin or move hosting |
| Localhost links in content | Hardcoded dev URLs | Use `relative_url` / `site.baseurl` |

## Done when

- `bundle exec jekyll build` (with the `github-pages` gem) succeeds locally
- Rendered `_site/` checked: links/assets respect `baseurl`, pages present
- No custom-plugin dependency that safe mode would strip on Pages
- Live site curled after deploy: page + asset return 200 with correct paths
- `_site/` not committed; `Gemfile.lock` committed if the Gemfile changed
