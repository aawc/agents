#!/bin/sh
# Validate every skills/<name>/SKILL.md against the SKILL.md format
# (used by Zed and other harnesses):
#   - file starts with YAML frontmatter between --- delimiters
#   - name matches the directory name, ^[a-z0-9]+(-[a-z0-9]+)*$, 1-64 chars
#   - description present, 1-1024 chars
#   - description value contains no ": " (colon-space) — invalid in a
#     YAML plain scalar; strict loaders reject the whole skill
# Exits non-zero if any skill fails. Run before committing skill changes.
set -u

repo_root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
src_root="$repo_root/skills"
failures=0
checked=0

for skill_md in "$src_root"/*/SKILL.md; do
    [ -f "$skill_md" ] || continue
    checked=$((checked + 1))
    dir_name=$(basename -- "$(dirname -- "$skill_md")")
    errors=""

    # Frontmatter must be the first block in the file.
    first_line=$(sed -n '1p' "$skill_md")
    [ "$first_line" = "---" ] || errors="$errors file-does-not-start-with-frontmatter"

    name=$(awk 'NR==1 && $0=="---" {f=1; next} f && /^name:/ {sub(/^name:[[:space:]]*/,""); print; exit} f && /^---/ {exit}' "$skill_md")
    description=$(awk 'NR==1 && $0=="---" {f=1; next} f && /^description:/ {sub(/^description:[[:space:]]*/,""); print; exit} f && /^---/ {exit}' "$skill_md")

    if [ -z "$name" ]; then
        errors="$errors missing-name"
    elif [ "$name" != "$dir_name" ]; then
        errors="$errors name-mismatch(dir=$dir_name,name=$name)"
    fi

    case "$name" in
        ""|*[!a-z0-9-]*|-*|*-|--*|*--*)
            [ -n "$name" ] && errors="$errors bad-name-format"
            ;;
    esac
    name_len=$(printf '%s' "$name" | wc -c | tr -d ' ')
    if [ "$name_len" -gt 64 ]; then
        errors="$errors name-too-long($name_len)"
    fi

    desc_len=$(printf '%s' "$description" | wc -c | tr -d ' ')
    if [ -z "$description" ]; then
        errors="$errors missing-description"
    elif [ "$desc_len" -gt 1024 ]; then
        errors="$errors description-too-long($desc_len)"
    fi

    # A colon-space inside the value breaks YAML plain scalars: strict
    # loaders reject the whole skill ("Invalid YAML frontmatter").
    case "$description" in
        *": "*) errors="$errors description-contains-colon-space" ;;
    esac

    if [ -n "$errors" ]; then
        echo "FAIL $dir_name:$errors"
        failures=$((failures + 1))
    else
        echo "PASS $dir_name (name=$name_len chars, description=$desc_len chars)"
    fi
done

if [ "$checked" -eq 0 ]; then
    echo "validate.sh: no skills found under $src_root" >&2
    exit 1
fi

echo "Checked $checked skill(s), $failures failure(s)."
[ "$failures" -eq 0 ]
