#!/bin/sh
# Install this repo's skills into a Zed skills directory by symlinking
# each skills/<name>/ directory. Canonical copies stay in this repo;
# the target only ever contains links back here, so there is one
# source of truth and no copy drift.
#
# Usage:
#   scripts/install.sh [--dry-run] [target-dir]
#
#   target-dir   default: ~/.agents/skills  (global, all projects)
#                e.g. <project>/.agents/skills  (project-local)
#
# Refuses to overwrite anything that is not already a symlink to the
# matching directory in this repo.
set -eu

dry_run=0
target=""

for arg in "$@"; do
    case "$arg" in
        --dry-run) dry_run=1 ;;
        -h|--help)
            sed -n '2,12p' "$0"
            exit 0
            ;;
        -*)
            echo "install.sh: unknown option: $arg" >&2
            exit 2
            ;;
        *)
            if [ -n "$target" ]; then
                echo "install.sh: only one target directory allowed" >&2
                exit 2
            fi
            target="$arg"
            ;;
    esac
done

[ -n "$target" ] || target="$HOME/.agents/skills"

repo_root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
src_root="$repo_root/skills"

if [ ! -d "$src_root" ]; then
    echo "install.sh: no skills/ directory under $repo_root" >&2
    exit 1
fi

echo "Installing skills from $src_root"
echo "Target: $target"
[ "$dry_run" -eq 1 ] && echo "(dry run — nothing will be changed)"

if [ "$dry_run" -eq 0 ]; then
    mkdir -p "$target"
fi

status=0
for skill_md in "$src_root"/*/SKILL.md; do
    [ -f "$skill_md" ] || continue
    name=$(basename -- "$(dirname -- "$skill_md")")
    src="$src_root/$name"
    dest="$target/$name"

    if [ -L "$dest" ]; then
        current=$(readlink "$dest")
        if [ "$current" = "$src" ]; then
            echo "ok      $name (already linked)"
            continue
        fi
        echo "refuse  $name: symlink points to $current, not $src" >&2
        status=1
        continue
    fi

    if [ -e "$dest" ]; then
        echo "refuse  $name: $dest exists and is not a symlink to $src" >&2
        status=1
        continue
    fi

    if [ "$dry_run" -eq 1 ]; then
        echo "link    $dest -> $src"
    else
        ln -s "$src" "$dest"
        echo "linked  $name"
    fi
done

exit "$status"
