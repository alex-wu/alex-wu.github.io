#!/usr/bin/env bash
# Merge an AstroPaper release into a throwaway branch and test it.
#
#   scripts/sync-upstream.sh <tag> [base-branch]   start a sync (base defaults to draft)
#   scripts/sync-upstream.sh --check               re-run install + lint + build
#
# Never commits. Never pushes.
set -euo pipefail
cd "$(dirname "$0")/.."

# --- policy -------------------------------------------------------------------

# Upstream files replaced here. Our version always wins.
KEEP_OURS=(
  "README.md"
  "src/content/pages/about.md"
  "public/favicon.svg"
)

# Upstream paths removed here. Anything upstream adds or changes under them is
# dropped. Own files under these paths (own posts, own workflows) are untouched.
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

if [[ "${1:-}" == "--check" ]]; then
  run_checks
  say "Checks passed. Preview with: pnpm run preview"
  exit 0
fi

tag="${1:-}"
base="${2:-draft}"

if [[ -z "$tag" ]]; then
  git fetch --quiet upstream || true
  echo "Usage: scripts/sync-upstream.sh <tag> [base-branch]"
  echo "Latest AstroPaper releases:"
  git tag -l 'upstream/v*' | sed 's#^upstream/##' | sort -V | tail -5
  exit 1
fi

ref="refs/tags/upstream/$tag"
branch="sync/astropaper-$tag"

[[ -z "$(git status --porcelain --untracked-files=no)" ]] \
  || die "Working tree has uncommitted changes. Commit or stash first."

say "Fetching AstroPaper"
git fetch upstream
git rev-parse --verify --quiet "$ref" >/dev/null \
  || die "No such release: $tag (see: git tag -l 'upstream/v*')"
git rev-parse --verify --quiet "$base" >/dev/null \
  || die "No such base branch: $base"

if git merge-base --is-ancestor "$ref" "$base"; then
  say "$base already contains $tag. Nothing to do."
  exit 0
fi

say "Creating $branch from $base"
git switch -c "$branch" "$base"

say "Merging $tag (no commit yet)"
git merge --no-ff --no-commit "$ref" || true

say "Applying policy"
in_head() { git cat-file -e "HEAD:$1" 2>/dev/null; }

# Dropped paths: whatever the merge brought in that we do not have goes away.
while IFS= read -r -d '' path; do
  if ! in_head "$path"; then
    git rm -f -q --ignore-unmatch -- "$path"
    echo "  dropped  $path"
  fi
done < <(git ls-files -z -- "${DROP_PATHS[@]}" | sort -zu)

# Kept files: restore our version whatever upstream did.
for path in "${KEEP_OURS[@]}"; do
  if in_head "$path" && ! git diff --quiet HEAD -- "$path" 2>/dev/null; then
    git checkout HEAD -- "$path"
    echo "  kept ours  $path"
  fi
done

conflicts="$(git diff --name-only --diff-filter=U)"
if [[ -n "$conflicts" ]]; then
  say "Conflicts left for you to resolve"
  echo "$conflicts" | sed 's/^/  /'
  cat <<EOF

These should all be AstroPaper files this site has edited.
For each: open it, keep upstream's change plus our edit, then: git add <file>
When none remain, run: scripts/sync-upstream.sh --check
To abandon: git merge --abort && git switch $base && git branch -D $branch
EOF
  exit 2
fi

run_checks

say "Merge is staged and builds. Next steps"
cat <<EOF
  pnpm run preview                 # click through home, about, a post, search
  git commit                       # concludes the merge (keep the default message)
  git switch $base
  git merge --ff-only $branch      # never squash or rebase a sync merge
  git branch -d $branch
EOF
