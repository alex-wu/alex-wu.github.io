#!/usr/bin/env bash
# Check that commits follow this repository's identity rules.
#
#   scripts/check-commit-policy.sh                 # commits on HEAD not on origin/main
#   scripts/check-commit-policy.sh <rev-list args> # e.g. abc123..def456
#
# This repository holds only the owner's commits: AstroPaper is imported as a
# snapshot and later releases are applied as diffs (scripts/sync-upstream.sh),
# never merged. Rules, applied to every commit in the range:
#   1. The owner is the author. Never an upstream contributor.
#   2. No Co-authored-by lines and no tool attribution footers.
#   3. The owner is the committer.
#   4. When GH_TOKEN and GITHUB_REPOSITORY are set (CI), GitHub must report
#      every checked commit's signature as verified (the owner's own key).
#
# Exit 1 if any commit breaks a rule. Runs in CI (.github/workflows/commit-policy.yml).
set -uo pipefail

OWNER_EMAIL="${OWNER_EMAIL:-3050328+alex-wu@users.noreply.github.com}"

if [[ $# -eq 0 ]]; then
  set -- origin/main..HEAD
fi

commits="$(git rev-list "$@")" || {
  echo "check-commit-policy: cannot list commits for: $*" >&2
  exit 2
}

failures=0
checked=0
flag() { echo "  FAIL  ${1:0:7}  $2"; failures=$((failures + 1)); }

for sha in $commits; do
  checked=$((checked + 1))
  author_name="$(git log -1 --format=%an "$sha")"
  author_email="$(git log -1 --format=%ae "$sha")"
  committer_email="$(git log -1 --format=%ce "$sha")"
  body="$(git log -1 --format=%B "$sha")"

  if [[ "$author_email" != "$OWNER_EMAIL" ]]; then
    flag "$sha" "author is $author_name <$author_email>, not the owner"
  fi
  if grep -qiE '^[[:space:]]*co-authored-by:|^[^[:alnum:]]*generated with \[' <<< "$body"; then
    flag "$sha" "message has a co-author or attribution line"
  fi
  if [[ "$committer_email" != "$OWNER_EMAIL" ]]; then
    flag "$sha" "committer <$committer_email> is not the owner"
  fi
  if [[ -n "${GH_TOKEN:-}" && -n "${GITHUB_REPOSITORY:-}" ]]; then
    reason="$(gh api "repos/$GITHUB_REPOSITORY/commits/$sha" --jq '.commit.verification | "\(.verified) \(.reason)"' 2>/dev/null || echo "unknown lookup_failed")"
    [[ "$reason" == true* ]] || flag "$sha" "GitHub does not verify its signature (${reason#* })"
  fi
done

echo "Commit policy: checked $checked commit(s), $failures problem(s)."
[[ "$failures" -eq 0 ]]
