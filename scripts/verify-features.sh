#!/usr/bin/env bash
# Check that the AstroPaper features this site relies on still work.
# Run after every upstream sync.
#
#   pnpm run build && pnpm run preview      # in another terminal
#   scripts/verify-features.sh               # checks http://localhost:4321
#   scripts/verify-features.sh https://alex-wu.github.io   # checks the live site
#
# Exit code 0: every required check passed. Warnings never fail the run.
# Reads only. Never builds, commits or pushes.
set -uo pipefail

BASE="${1:-http://localhost:4321}"
BASE="${BASE%/}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

pass=0 fail=0 warn=0
ok()   { printf '  ok    %s\n' "$1"; pass=$((pass + 1)); }
bad()  { printf '  FAIL  %s\n' "$1"; fail=$((fail + 1)); }
note() { printf '  warn  %s\n' "$1"; warn=$((warn + 1)); }

# fetch <path> <file> -> prints "<status> <content-type>"
fetch() { curl -s -L -o "$TMP/$2" -w '%{http_code} %{content_type}' "$BASE$1"; }
has()   { grep -q -- "$2" "$TMP/$1"; }
count() { grep -o -- "$2" "$TMP/$1" | wc -l | tr -d ' '; }

echo "Checking $BASE"

echo
echo "Routes"
for route in / /posts/ /tags/ /archives/ /search/ /about/ /404.html; do
  read -r code _ < <(fetch "$route" page)
  [[ "$code" == 200 ]] && ok "$route" || bad "$route returned $code"
done

read -r code ctype < <(fetch /rss.xml rss)
[[ "$code" == 200 && "$ctype" == *xml* ]] && ok "/rss.xml ($(count rss '<item>') items)" || bad "/rss.xml returned $code $ctype"
read -r code _ < <(fetch /sitemap-index.xml sitemap)
[[ "$code" == 200 ]] && ok "/sitemap-index.xml" || bad "/sitemap-index.xml returned $code"
read -r code _ < <(fetch /robots.txt robots)
[[ "$code" == 200 ]] && has robots 'Sitemap:' && ok "/robots.txt points to the sitemap" || bad "/robots.txt missing or has no Sitemap line"
read -r code ctype < <(fetch /og.png og)
[[ "$code" == 200 && "$ctype" == image/png* ]] && ok "/og.png (generated default social image)" || bad "/og.png returned $code $ctype"
read -r code _ < <(fetch /pagefind/pagefind.js pagefind)
[[ "$code" == 200 ]] && ok "search index (/pagefind/pagefind.js)" || bad "search index missing: /pagefind/pagefind.js returned $code"

echo
echo "Home page"
fetch / home >/dev/null
has home 'id="featured"' && ok "Featured section" || note "no Featured section (fine only if no post has featured: true)"
has home 'rel="canonical"' && ok "canonical link" || bad "no canonical link"
has home 'application/rss+xml' && ok "RSS autodiscovery link" || bad "no RSS autodiscovery link"
og_home="$(grep -o 'property="og:image" content="[^"]*"' "$TMP/home" | head -1 | sed 's/.*content="//; s/"$//')"
if [[ -n "$og_home" ]]; then
  # Check the path on BASE, so a local preview checks its own file, not production.
  og_path="/${og_home#*://*/}"
  read -r code _ < <(fetch "$og_path" ogh)
  [[ "$code" == 200 ]] && ok "og:image resolves ($og_path)" || bad "og:image $og_path returned $code"
else
  bad "no og:image on home page"
fi
lang="$(grep -o '<html[^>]*lang="[^"]*"' "$TMP/home" | sed 's/.*lang="//; s/"$//')"
[[ -n "$lang" ]] && ok "html lang=\"$lang\"" || bad "html has no lang attribute"

echo
echo "Newest post (from RSS)"
post_url="$(grep -o '<link>[^<]*/posts/[^<]*</link>' "$TMP/rss" | head -1 | sed 's#<link>##; s#</link>##')"
if [[ -z "$post_url" ]]; then
  bad "RSS has no post links; cannot check a post page"
else
  post_path="/posts/${post_url#*/posts/}"
  read -r code _ < <(fetch "$post_path" post)
  if [[ "$code" != 200 ]]; then
    bad "$post_path returned $code"
  else
    ok "$post_path"
    has post 'application/ld+json' && ok "structured data (JSON-LD BlogPosting)" || bad "no JSON-LD"
    has post 'property="og:type" content="article"' && ok "og:type article" || bad "og:type is not article"
    has post 'data-pagefind-body' && ok "post body indexed for search" || bad "no data-pagefind-body"
    has post 'id="toc-side-label"' && ok "table of contents (side + floating)" || note "no table of contents (needs 2+ h2/h3 headings, toc on, no hideToc)"
    has post 'view-transition-name' && ok "view transitions" || note "no view-transition-name"
    n="$(count post 'data-callout=')"
    [[ "$n" -gt 0 ]] && ok "callouts render ($n)" || note "no callouts on this post (fine if it uses none)"
    n="$(count post 'class="table-wrapper"')"
    [[ "$n" -gt 0 ]] && ok "tables wrapped for scrolling ($n)" || note "no tables on this post (fine if it has none)"
    og_post="$(grep -o 'property="og:image" content="[^"]*"' "$TMP/post" | head -1 | sed 's/.*content="//; s/"$//')"
    og_path="/${og_post#*://*/}"
    read -r code _ < <(fetch "$og_path" ogp)
    [[ -n "$og_post" && "$code" == 200 ]] && ok "post og:image resolves ($og_path)" || bad "post og:image ${og_path:-missing} returned ${code:-n/a}"
  fi
fi

echo
echo "Tags"
tag_path="$(grep -o 'href="/tags/[^"]*/"' "$TMP/post" 2>/dev/null | head -1 | sed 's/href="//; s/"$//')"
if [[ -n "$tag_path" ]]; then
  read -r code _ < <(fetch "$tag_path" tag)
  [[ "$code" == 200 ]] && ok "tag page $tag_path" || bad "tag page $tag_path returned $code"
else
  note "no tag link found on the post"
fi

echo
printf 'Result: %d passed, %d failed, %d warnings\n' "$pass" "$fail" "$warn"
[[ "$fail" -eq 0 ]]
