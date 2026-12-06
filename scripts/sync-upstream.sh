#!/usr/bin/env bash
# Apply an AstroPaper release to this site, on a throwaway branch, and test it.
#
#   scripts/sync-upstream.sh <tag> [base-branch]   start a sync (base defaults to draft)
#   scripts/sync-upstream.sh --check               re-run install + lint + build
#
# This repository does not contain AstroPaper's git history: the site is a
# snapshot of the theme plus the owner's own commits, so only the owner is a
# contributor. A sync therefore never merges upstream commits. It takes the
# changes between the theme release the site is on and the target release, as
# a diff, and applies them with a three-way merge. The result is committed by
# the owner as one ordinary commit.
#
# The current theme release is read from "version" in package.json, which the
# theme bumps on every release and this site never edits by hand.
#
# Never commits. Never pushes. Upstream tags are kept locally as upstream/v*;
# .githooks/pre-push refuses to push them.
set -euo pipefail
cd "$(dirname "$0")/.."

UPSTREAM_URL="${UPSTREAM_URL:-https://github.com/satnaing/astro-paper.git}"

# --- policy -------------------------------------------------------------------

# Upstream files replaced here. Upstream changes to them are not applied; the
# script lists them so you can port anything useful by hand.
KEEP_OURS=(
  "README.md"
  "src/content/pages/about.md"
  "public/favicon.svg"
)

# Upstream paths removed here. Upstream changes under them are not applied.
# Own files under these paths (own posts, own workflows) are untouched.
DROP_PATHS=(
  "src/content/posts/"
  "public/default-og.jpg"
  ".github/CODE_OF_CONDUCT.md"
  ".github/CONTRIBUTING.md"
  ".github/FUNDING.yml"
  ".github/ISSUE_TEMPLATE/"
  ".github/PULL_REQUEST_TEMPLATE.md"
  ".github/dependabot.yml"
)

# ------------------------------------------------------------------------------

say() { printf '\n==> %s\n' "$1"; }
die() { printf '\nERROR: %s\n' "$1" >&2; exit 1; }

run_checks() {
  say "Installing dependencies (lockfile must not change)"
  pnpm install --frozen-lockfile
  say "Lint"
  pnpm run lint
  say "Build (type check + site + search index)"
  pnpm run build
}

setup_upstream() {
  if ! git remote get-url upstream >/dev/null 2>&1; then
    git remote add upstream "$UPSTREAM_URL"
  fi
  # Release tags only, stored as upstream/vX.Y.Z so they never mix with ours.
  git config remote.upstream.tagOpt --no-tags
  git config --replace-all remote.upstream.fetch '+refs/tags/v*:refs/tags/upstream/v*'
  # Nothing is ever pushed to AstroPaper.
  git config remote.upstream.pushurl "no-push://upstream-is-read-only"
}

if [[ "${1:-}" == "--check" ]]; then
  run_checks
  say "Checks passed. Preview with: pnpm run preview"
  exit 0
fi

tag="${1:-}"
base="${2:-draft}"

setup_upstream

if [[ -z "$tag" ]]; then
  git fetch --quiet upstream || true
  echo "Usage: scripts/sync-upstream.sh <tag> [base-branch]"
  echo "Latest AstroPaper releases:"
  git tag -l 'upstream/v*' | sed 's#^upstream/##' | sort -V | tail -5
  exit 1
fi

current="v$(node -p "require('./package.json').version")"
from="refs/tags/upstream/$current"
to="refs/tags/upstream/$tag"
branch="sync/astropaper-$tag"

[[ -z "$(git status --porcelain --untracked-files=no)" ]] \
  || die "Working tree has uncommitted changes. Commit or stash first."

say "Fetching AstroPaper release tags"
git fetch upstream
git rev-parse --verify --quiet "$from" >/dev/null \
  || die "No upstream tag for the current theme version $current (from package.json)."
git rev-parse --verify --quiet "$to" >/dev/null \
  || die "No such release: $tag (see: git tag -l 'upstream/v*')"
git rev-parse --verify --quiet "$base" >/dev/null \
  || die "No such base branch: $base"
[[ "$current" != "$tag" ]] || { say "Already on $tag. Nothing to do."; exit 0; }

excludes=()
for path in "${KEEP_OURS[@]}" "${DROP_PATHS[@]}"; do
  excludes+=(":(exclude)$path")
done

patch="$(mktemp)"
trap 'rm -f "$patch"' EXIT
git diff --binary --full-index "$from" "$to" -- . "${excludes[@]}" > "$patch"

say "Creating $branch from $base"
git switch -c "$branch" "$base"

say "AstroPaper $current -> $tag changes these files"
git diff --stat=100 "$from" "$to" -- . "${excludes[@]}" | sed 's/^/  /'

kept="$(git diff --name-only "$from" "$to" -- "${KEEP_OURS[@]}")"
if [[ -n "$kept" ]]; then
  say "Upstream also changed files this site replaces (not applied, review by hand)"
  echo "$kept" | sed 's/^/  /'
  echo "  See: git diff $from $to -- <file>"
fi

if [[ -s "$patch" ]]; then
  say "Applying the changes (three-way)"
  git apply --3way --index "$patch" || true
else
  say "No changes to apply outside kept and dropped paths"
fi

conflicts="$(git diff --name-only --diff-filter=U)"
if [[ -n "$conflicts" ]]; then
  say "Conflicts left for you to resolve"
  echo "$conflicts" | sed 's/^/  /'
  cat <<EOF

These should all be AstroPaper files this site has edited.
For each: open it, keep upstream's change plus our edit, then: git add <file>
When none remain, run: scripts/sync-upstream.sh --check
To abandon: git reset --hard && git switch $base && git branch -D $branch
EOF
  exit 2
fi

run_checks

say "Changes are staged and build. Next steps"
cat <<EOF
  pnpm run preview                       # then, in another terminal:
  scripts/verify-features.sh
  git commit -m "chore: sync AstroPaper $tag"
  git switch $base
  git merge --ff-only $branch
  git branch -d $branch
EOF
