#!/usr/bin/env bash
# Scan for confidential content before it can be published.
#
#   scripts/check-confidential.sh --staged       staged changes (used by pre-commit)
#   scripts/check-confidential.sh --tree [rev]   every tracked file at rev, default HEAD (used by pre-push)
#   scripts/check-confidential.sh --dist         the built site in dist/
#
# Exit 0 = nothing found. Exit 1 = findings printed.
#
# Two optional local files, never committed, extend the rules:
#   .git/info/confidential-denylist   private strings, one per line
#                                     (personal email, phone, address, client names)
#   .git/info/confidential-paths      extra forbidden path patterns, one
#                                     extended regex per line
set -uo pipefail
cd "$(git rev-parse --show-toplevel)"

# Credentials and keys. Extended regex, matched case-insensitively.
PATTERN='-----BEGIN [A-Z ]*PRIVATE KEY-----'
PATTERN+='|AKIA[0-9A-Z]{16}'
PATTERN+='|gh[pousr]_[A-Za-z0-9]{30,}'
PATTERN+='|github_pat_[A-Za-z0-9_]{30,}'
PATTERN+='|sk-ant-[A-Za-z0-9_-]{20,}'
PATTERN+='|sk-(proj-)?[A-Za-z0-9]{32,}'
PATTERN+='|xox[baprs]-[A-Za-z0-9-]{10,}'
PATTERN+='|AIza[0-9A-Za-z_-]{35}'
PATTERN+='|dapi[0-9a-f]{32}'
PATTERN+='|eyJ[A-Za-z0-9_-]{20,}\.eyJ[A-Za-z0-9_-]{20,}\.'
PATTERN+='|(password|passwd|secret|api[_-]?key|access[_-]?token|auth[_-]?token)["'"'"']?[[:space:]]*[:=][[:space:]]*["'"'"'][^"'"'"'[:space:]]{12,}["'"'"']'
# Local machine paths.
PATTERN+='|[A-Za-z]:[\\/]+Users[\\/]+[A-Za-z0-9._-]+|AppData[\\/]+(Local|Roaming)'

# Paths that must never be tracked.
BAD_PATHS='(^|/)\.env(\.|$)|\.(pem|key|p12|pfx|kdbx|keystore)$|(^|/)id_(rsa|ed25519)|(^|/)research/|(^|/)private/|(^|/)notes-private/|\.local\.(json|toml|md)$|\.private\.'
EXTRA_PATHS="$(git rev-parse --git-path info/confidential-paths)"
if [[ -f "$EXTRA_PATHS" ]]; then
  while IFS= read -r extra; do
    extra="${extra%$'\r'}"
    [[ -z "$extra" || "$extra" == \#* ]] && continue
    BAD_PATHS+="|$extra"
  done <"$EXTRA_PATHS"
fi

# Files allowed to contain the patterns themselves.
EXCLUDE=(':!pnpm-lock.yaml' ':!scripts/check-confidential.sh')

DENYLIST="$(git rev-parse --git-path info/confidential-denylist)"
deny_file=""
if [[ -f "$DENYLIST" ]]; then
  deny_file="$(mktemp)"
  grep -vE '^[[:space:]]*(#|$)' "$DENYLIST" | tr -d '\r' >"$deny_file" || true
  [[ -s "$deny_file" ]] || { rm -f "$deny_file"; deny_file=""; }
fi
cleanup() { [[ -n "$deny_file" ]] && rm -f "$deny_file"; return 0; }
trap cleanup EXIT

found=0
report() { found=1; printf '  [%s] %s\n' "$1" "$2"; }

mode="${1:---tree}"
case "$mode" in
  --staged)
    while IFS= read -r -d '' path; do
      [[ "$path" == "pnpm-lock.yaml" || "$path" == "scripts/check-confidential.sh" ]] && continue
      if echo "$path" | grep -qiE "$BAD_PATHS"; then report "path" "$path"; fi
      added="$(git diff --cached -U0 --no-color -- "$path" | grep -aE '^\+' | grep -avE '^\+\+\+ ' || true)"
      [[ -z "$added" ]] && continue
      if echo "$added" | grep -qaiE -e "$PATTERN"; then report "secret pattern" "$path"; fi
      if [[ -n "$deny_file" ]] && echo "$added" | grep -qaiF -f "$deny_file"; then
        report "denylist" "$path"
      fi
    done < <(git diff --cached --name-only -z --diff-filter=ACM)
    ;;
  --tree)
    rev="${2:-HEAD}"
    while IFS= read -r line; do report "path" "$line"; done \
      < <(git ls-tree -r --name-only "$rev" | grep -iE "$BAD_PATHS" || true)
    while IFS= read -r line; do report "secret pattern" "${line:0:160}"; done \
      < <(git grep -I -n -i -E -e "$PATTERN" "$rev" -- . "${EXCLUDE[@]}" || true)
    if [[ -n "$deny_file" ]]; then
      while IFS= read -r line; do report "denylist" "${line%%:*}:$(echo "$line" | cut -d: -f2-3)"; done \
        < <(git grep -I -n -i -F -f "$deny_file" "$rev" -- . || true)
    fi
    ;;
  --dist)
    [[ -d dist ]] || { echo "No dist/ folder. Run: pnpm run build" >&2; exit 1; }
    while IFS= read -r line; do report "secret pattern" "${line:0:160}"; done \
      < <(grep -rInaiE -e "$PATTERN" dist --include='*.html' --include='*.xml' --include='*.txt' --include='*.json' --include='*.css' || true)
    if [[ -n "$deny_file" ]]; then
      while IFS= read -r line; do report "denylist" "$(echo "$line" | cut -d: -f1-2)"; done \
        < <(grep -rInaiF -f "$deny_file" dist || true)
    fi
    ;;
  *)
    echo "Usage: scripts/check-confidential.sh --staged | --tree [rev] | --dist" >&2
    exit 2
    ;;
esac

if [[ "$found" -ne 0 ]]; then
  echo "" >&2
  echo "Confidential-content check FAILED ($mode). Items above must not be published." >&2
  exit 1
fi
echo "Confidential-content check passed ($mode)."
