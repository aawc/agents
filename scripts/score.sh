#!/bin/sh
# score.sh — deterministic 0-100 quality score for every SKILL.md.
#
# Why: improvement passes need before/after numbers, and every commit
# that changes a skill in this repo must carry them in its body
# (DECISIONS.md D-008/D-009). The score is a mechanical proxy for this
# repo's own definition of a good skill (AGENTS.md: triggers +
# principles + checklist + failure modes + done criteria, concrete
# commands over prose, small file) — not a substitute for reading the
# diff.
#
# Dimensions (100 pts):
#   format         10  frontmatter passes the validate.sh rules
#   description    10  >=80 chars (3), trigger phrasing (3),
#                      contains a digit (2), contains a path (2)
#   triggers       10  "## When to use" (4), bullets >=4 (3), >=6 (3)
#   checklist      20  section (4), numbered steps >=5 (3), >=7 (3),
#                      fenced code blocks >=4 (3), >=7 (3), steps
#                      carrying code: 100% (4) or >=80% (2)
#   failure-modes  15  section (4), table rows >=4 (4), >=6 (4), >=8 (3)
#   done-when      15  section (4), bullets >=4 (3), >=6 (3), backticked
#                      bullets >=60% (3), 100% (2)
#   concreteness   10  inline code spans >=20 (5), >=40 (5)
#   size           10  30-150 lines (10); 20-29 or 151-200 (5); else 0
#
# Usage:
#   scripts/score.sh             table for all skills + repo average
#   scripts/score.sh <skill>     per-dimension detail for one skill
#
# Anti-gaming: raw counts are capped by the size dimension (full marks
# only up to 150 lines) and the done-when/concreteness dimensions only
# pay for bullets that contain real code. Do not pad.
#
# Exit status is 0 whenever scoring ran; scripts/validate.sh is the
# gate for hard format errors.
set -u

repo_root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
src_root="$repo_root/skills"

usage() {
    sed -n '2,35p' "$0"
    exit 0
}

case "${1:-}" in
    -h|--help) usage ;;
esac

if [ $# -gt 1 ]; then
    echo "score.sh: expected at most one skill name" >&2
    exit 2
fi

target="${1:-}"

if [ -n "$target" ] && [ ! -f "$src_root/$target/SKILL.md" ]; then
    echo "score.sh: no skill named '$target' under $src_root" >&2
    exit 1
fi

score_one() {
    awk -v dir="$1" -v mode="$2" '
    BEGIN {
        fm = 1; infm = 0; fence = 0; blocks = 0; ticks = 0
        h2 = ""; haswhen = 0; haschk = 0; hasfail = 0; hasdone = 0
        tbul = 0; steps = 0; instep = 0; stepcode = 0; stepswithcode = 0
        frows = 0
        dbul = 0; dbtick = 0
        name = ""; desc = ""
    }
    NR == 1 { if ($0 == "---") { infm = 1; next } fm = 0 }
    infm {
        if ($0 == "---") { infm = 0; next }
        if ($0 ~ /^name:/) { sub(/^name:[ \t]*/, ""); name = $0 }
        else if ($0 ~ /^description:/) { sub(/^description:[ \t]*/, ""); desc = $0 }
        next
    }
    /^```/ || /^~~~/ { fence = !fence; if (fence) blocks++; if (instep) stepcode = 1; next }
    fence { next }
    /^### / {
        if (instep && stepcode) stepswithcode++
        if ($0 ~ /^### [0-9]+\./) { steps++; instep = 1; stepcode = 0 }
        else instep = 0
        next
    }
    /^## / {
        if (instep && stepcode) stepswithcode++
        instep = 0
        h2 = tolower($0)
        if (h2 ~ /when to use/) haswhen = 1
        if (h2 ~ /checklist/) haschk = 1
        if (h2 ~ /failure/) hasfail = 1
        if (h2 ~ /done when/) hasdone = 1
        next
    }
    /^# / { if (instep && stepcode) stepswithcode++; instep = 0; h2 = ""; next }
    {
        tmp = $0
        n = gsub(/`/, "x", tmp)
        ticks += n
        if (n > 0 && instep) stepcode = 1
        if ($0 ~ /^[ \t]*- /) {
            if (h2 ~ /when to use/) tbul++
            if (h2 ~ /done when/) { dbul++; if (n > 0) dbtick++ }
        }
        if (h2 ~ /failure/ && $0 ~ /^\|/) {
            t2 = $0; gsub(/[ \t]/, "", t2)
            if (t2 ~ /^[|:-]+$/) next
            frows++
        }
    }
    END {
        lines = NR
        pairs = int(ticks / 2)
        frows_data = (frows > 0) ? frows - 1 : 0
        codepct = (steps > 0) ? stepswithcode / steps : 0
        dpct = (dbul > 0) ? dbtick / dbul : 0

        fmok = 1
        if (fm == 0 || infm == 1) fmok = 0
        if (name == "" || name != dir) fmok = 0
        if (name !~ /^[a-z0-9]+(-[a-z0-9]+)*$/) fmok = 0
        if (length(name) < 1 || length(name) > 64) fmok = 0
        if (length(desc) < 1 || length(desc) > 1024) fmok = 0

        dlen = length(desc)
        dtrig = (tolower(desc) ~ /when|before|after|while/) ? 1 : 0
        ddigit = (desc ~ /[0-9]/) ? 1 : 0
        dslash = (desc ~ /\//) ? 1 : 0

        s_fmt  = fmok * 10
        s_desc = (dlen >= 80) * 3 + dtrig * 3 + ddigit * 2 + dslash * 2
        s_trig = haswhen * 4 + (tbul >= 4) * 3 + (tbul >= 6) * 3
        s_chk  = haschk * 4 + (steps >= 5) * 3 + (steps >= 7) * 3 \
               + (blocks >= 4) * 3 + (blocks >= 7) * 3 \
               + (codepct >= 1) * 4 + (codepct >= 0.8 && codepct < 1) * 2
        s_fail = hasfail * 4 + (frows_data >= 4) * 4 \
               + (frows_data >= 6) * 4 + (frows_data >= 8) * 3
        s_done = hasdone * 4 + (dbul >= 4) * 3 + (dbul >= 6) * 3 \
               + (dpct >= 0.6) * 3 + (dpct >= 1) * 2
        s_conc = (pairs >= 20) * 5 + (pairs >= 40) * 5
        s_size = (lines >= 30 && lines <= 150) * 10 \
               + ((lines >= 20 && lines < 30) || (lines > 150 && lines <= 200)) * 5
        total = s_fmt + s_desc + s_trig + s_chk + s_fail + s_done + s_conc + s_size

        if (mode == "detail") {
            printf "  %-14s %3d/10  frontmatter %s\n", \
                "format", s_fmt, (fmok ? "valid" : "INVALID")
            printf "  %-14s %3d/10  %d chars; trigger phrasing %s; digit %s; path %s\n", \
                "description", s_desc, dlen, (dtrig ? "yes" : "no"), \
                (ddigit ? "yes" : "no"), (dslash ? "yes" : "no")
            printf "  %-14s %3d/10  section %s; trigger bullets %d (tiers 4, 6)\n", \
                "triggers", s_trig, (haswhen ? "yes" : "MISSING"), tbul
            printf "  %-14s %3d/20  section %s; steps %d (tiers 5, 7); code blocks %d (tiers 4, 7); steps with code %d/%d\n", \
                "checklist", s_chk, (haschk ? "yes" : "MISSING"), steps, \
                blocks, stepswithcode, steps
            printf "  %-14s %3d/15  section %s; table rows %d (tiers 4, 6, 8)\n", \
                "failure-modes", s_fail, (hasfail ? "yes" : "MISSING"), frows_data
            printf "  %-14s %3d/15  section %s; bullets %d (tiers 4, 6); backticked %d/%d\n", \
                "done-when", s_done, (hasdone ? "yes" : "MISSING"), dbul, \
                dbtick, dbul
            printf "  %-14s %3d/10  inline code spans %d (tiers 20, 40)\n", \
                "concreteness", s_conc, pairs
            printf "  %-14s %3d/10  %d lines (full marks 30-150)\n", \
                "size", s_size, lines
            printf "  %-14s %3d/100\n", "TOTAL", total
        } else {
            printf "%d %d %d %d %d %d %d %d %d\n", \
                s_fmt, s_desc, s_trig, s_chk, s_fail, s_done, s_conc, \
                s_size, total
        }
    }
    ' "$src_root/$1/SKILL.md"
}

if [ -n "$target" ]; then
    echo "$target:"
    score_one "$target" detail
    exit 0
fi

printf '%-28s %4s %4s %4s %4s %4s %4s %4s %4s %5s\n' \
    "skill" "fmt" "desc" "trig" "chk" "fail" "done" "conc" "size" "total"

count=0
sum=0
for skill_md in "$src_root"/*/SKILL.md; do
    [ -f "$skill_md" ] || continue
    dir=$(basename -- "$(dirname -- "$skill_md")")
    line=$(score_one "$dir" summary)
    [ -n "$line" ] || continue
    set -- $line
    v_fmt=$1; v_desc=$2; v_trig=$3; v_chk=$4; v_fail=$5; v_done=$6
    v_conc=$7; v_size=$8; v_total=$9
    printf '%-28s %4d %4d %4d %4d %4d %4d %4d %4d %5d\n' \
        "$dir" "$v_fmt" "$v_desc" "$v_trig" "$v_chk" "$v_fail" \
        "$v_done" "$v_conc" "$v_size" "$v_total"
    count=$((count + 1))
    sum=$((sum + v_total))
done

if [ "$count" -eq 0 ]; then
    echo "score.sh: no skills found under $src_root" >&2
    exit 1
fi

avg=$(awk -v s="$sum" -v n="$count" 'BEGIN { printf "%.1f", s / n }')
printf '%-28s %4s %4s %4s %4s %4s %4s %4s %4s %5s\n' \
    "average ($count skills)" "" "" "" "" "" "" "" "" "$avg"
echo
echo "Per-dimension detail: scripts/score.sh <skill-name>"
