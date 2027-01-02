---
name: using-git-worktrees
description: Use when starting feature work that needs isolation from the current workspace, before executing an implementation plan, or when instructions mention a worktree — detects existing isolation via GIT_DIR vs GIT_COMMON_DIR, prefers the harness's native worktree tools (e.g. Zed's EnterWorktree), falls back to git worktree add under .worktrees/, and honors the 1-branch-per-worktree rule.
---

# Using Git Worktrees

## When to use

- Starting feature work that must not disturb the current checkout.
- Before executing an implementation plan that touches many files.
- The user or your instructions say `worktree` or "isolated workspace".
- You must build or test a second branch while the first stays checked out.
- Your harness offers native isolation (Zed: `EnterWorktree`,
  `create_worktree`; elsewhere: `/worktree` commands, `--worktree` flags).
- You suspect the harness already placed you in a worktree.
- A plan spans several repos: matching worktree in each, same name.

## Principles

- **Detect, then native, then git.** Never fight the harness: a native
  tool owns placement, branching, cleanup; `git worktree add` behind
  its back creates phantom state it cannot manage.
- **One branch per worktree.** Git refuses a second checkout; create
  a new branch instead.
- **Consent first.** Ask before creating; honor declared preferences.
- **Ignored before created.** The worktree dir must be git-ignored
  before `git worktree add` runs.
- **Verify the base.** A native tool may start from the remote
  default, not your `START_HEAD`.
- **Clean baseline.** A dirty baseline makes every later failure ambiguous.
- Announce: "I'm using the `using-git-worktrees` skill."

## Checklist

### 1. Detect existing isolation
```bash
GIT_DIR=$(cd "$(git rev-parse --git-dir)" 2>/dev/null && pwd -P)
GIT_COMMON=$(cd "$(git rev-parse --git-common-dir)" 2>/dev/null && pwd -P)
BRANCH=$(git branch --show-current)
START_HEAD=$(git rev-parse --verify HEAD 2>/dev/null || echo unborn)
printf 'GIT_DIR=%s\nGIT_COMMON=%s\nBRANCH=%s\nSTART_HEAD=%s\n' \
    "$GIT_DIR" "$GIT_COMMON" "$BRANCH" "$START_HEAD"
git rev-parse --show-superproject-working-tree 2>/dev/null
```
- `GIT_DIR != GIT_COMMON`, no superproject path: already in a linked
  worktree — report "isolated workspace at `<path>` on `<branch>`"
  (or "detached HEAD, externally managed") and skip to step 5.
- Superproject path printed: submodule, not a worktree — treat as a
  normal repo.
- `GIT_DIR == GIT_COMMON`: normal checkout; continue to step 2.
- Keep `START_HEAD` visible for step 3.
### 2. Get consent
- Honor a declared worktree preference without asking. Otherwise ask:
  "Would you like me to set up an isolated worktree? It protects your
  current branch."
- Declined: work in place, skip to step 5; never run `git worktree add` unasked.
### 3. Create with the native tool (preferred)
- Use your harness's native tool — Zed's `EnterWorktree` or
  `create_worktree`, another harness's `/worktree` command or
  `--worktree` flag; pass `<START_HEAD>` if it takes a base ref. Work
  in the new path — some tools move you there, others just return it.
- Skip the check if `START_HEAD` is `unborn`; otherwise verify the base:
```bash
if [ "$(git rev-parse HEAD)" != "<START_HEAD>" ]; then
    if git merge-base --is-ancestor HEAD "<START_HEAD>"; then
        git merge --ff-only "<START_HEAD>"
    elif ! git merge-base --is-ancestor "<START_HEAD>" HEAD; then
        echo "DIVERGED: worktree=$(git rev-parse --short HEAD) start=<START_HEAD>"
    fi
fi
```
- `DIVERGED:` or a failed `git merge --ff-only`: stop and ask which
  commit to build on. Never reset.
### 4. Fall back to git worktree (no native tool only)
- Directory priority: user-declared path > existing `.worktrees/` >
  existing `worktrees/` > default `.worktrees/` at the repo root.
- Verify a project-local directory is ignored first (outside the repo
  `git check-ignore` exits 128 — skip the check there):
```bash
git check-ignore -q ".worktrees/" || echo "NOT IGNORED"
```
- `NOT IGNORED`: add the directory to `.git/info/exclude` (no commit;
  shared by every worktree) or to `.gitignore` and commit — ask which.
  Then create from the repo root:
```bash
BRANCH_NAME=<short-feature-branch-name>
git worktree add ".worktrees/$BRANCH_NAME" -b "$BRANCH_NAME"
cd ".worktrees/$BRANCH_NAME"
```
- Permission error (sandbox denial): say so, work in place, go to step 5.
### 5. Run project setup
```bash
[ -f package.json ] && npm install
[ -f Cargo.toml ] && cargo build
[ -f requirements.txt ] && pip install -r requirements.txt
[ -f poetry.lock ] && poetry install
[ -f go.mod ] && go mod download
```
### 6. Verify a clean baseline, then report
```bash
npm test || cargo test || pytest || go test ./...
```
- Failures: report and ask; proceeding past a dirty baseline is
  your human partner's call.
```
Worktree ready at <full-path>
Tests passing (<N> tests, 0 failures)
Ready to implement <feature-name>
```
### 7. Clean up when the work is done
```bash
git worktree remove <path>    # --force if dirty, twice if locked
git worktree prune            # drop metadata of hand-deleted dirs
git worktree list             # confirm what remains
```
- Never `rm -rf` a worktree; it leaves stale metadata for `git worktree prune`.

## Common failure modes

| Symptom or excuse | Reality and fix |
|---|---|
| `fatal: '<branch>' is already checked out at '<path>'` | One branch per worktree. Use `git worktree add <path> -b <new-branch>`, or `git worktree remove` the other worktree first. |
| `git worktree list` still shows a worktree deleted by hand | Stale metadata. Run `git worktree prune`; next time use `git worktree remove`. |
| Native tool built on the wrong base (remote default, not `START_HEAD`) | Run the step-3 check; fast-forward, or stop and ask on `DIVERGED:`. |
| "I'm obviously not in a worktree — no need to check" | Harness isolation and submodules both fool eyeballing; `GIT_DIR` vs `GIT_COMMON_DIR` settles it. |
| "`git worktree add` is quicker than hunting for a native tool" | The native tool owns placement, branching, cleanup; raw git creates phantom state the harness can't see or manage. |
| "The worktree directory is surely ignored already" | Run `git check-ignore -q`. An unignored directory commits the whole tree into the repo. |
| `git worktree remove` refuses: dirty or locked | Add `--force` (twice for a locked worktree). Do not `rm -rf`. |
| "The workspace is fresh — baseline tests can wait" | A dirty baseline makes every later failure ambiguous. Run tests now; proceeding is the human's call. |
| In a submodule (`--show-superproject-working-tree` prints a path) | Not a worktree. Treat as a normal repo; do not create worktrees inside it unasked. |

## Done when

- Detection ran: `--git-dir` vs `--git-common-dir`, plus `--show-superproject-working-tree`.
- Consent (or a declared preference) preceded any `git worktree add`.
- The worktree appears in `git worktree list` at the chosen path.
- Base verified: `git rev-parse HEAD` equals `<START_HEAD>`, or the user resolved `DIVERGED:`.
- The worktree directory passes `git check-ignore -q <dir>/`.
- Setup ran for the manifests present (`package.json`, `Cargo.toml`, `requirements.txt`, `go.mod`).
- The baseline command (`npm test`, `cargo test`, `pytest`) passes with 0 failures, or the user chose to proceed.
- The user saw `Worktree ready at <full-path>` with the test summary.
