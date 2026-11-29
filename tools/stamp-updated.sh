#!/bin/bash
# Sets a page's "Last updated" date to today, and the same page's lastmod in sitemap.xml.
#
#   tools/stamp-updated.sh <file>...     e.g. tools/stamp-updated.sh dda/index.html index.html
#   tools/stamp-updated.sh --self-test   runs on a temp copy of the site; changes nothing here
#
# It rewrites only: each `pdated <time datetime="YYYY-MM-DD">Month D, YYYY</time>` in the
# named page ("Last updated" in the footer; the roadmap also has "Updated" under its heading),
# and that page's <lastmod> in sitemap.xml. Nothing else.
# STAMP_ROOT and STAMP_DATE (YYYY-MM-DD) exist for the self-test.
set -euo pipefail

ROOT="${STAMP_ROOT:-$(cd "$(dirname "$0")/.." && pwd -P)}"
BASE="https://mcvickarlabs.com"

if [ "${1:-}" = "--self-test" ]; then
  [ $# -eq 1 ] || { echo "stamp-updated: --self-test takes no other argument" >&2; exit 2; }
  T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
  mkdir "$T/site" "$T/before"
  (cd "$ROOT" && tar cf - --exclude .git .) | (cd "$T/site" && tar xf -)
  cp -R "$T/site/." "$T/before/"
  fail() { echo "SELF-TEST FAILED: $1" >&2; exit 1; }
  norm() { perl -pe 's{(pdated <time datetime=")[^"]*(">)[^<]*}{$1D$2W}g; s{(<lastmod>)[^<]*}{$1D}g' "$1"; }

  STAMP_ROOT="$T/site" STAMP_DATE=2031-01-05 "$0" dda/index.html >/dev/null
  grep -q 'Last updated <time datetime="2031-01-05">January 5, 2031</time>' "$T/site/dda/index.html" || fail "the page's date was not set"
  grep -q "<loc>$BASE/dda/</loc><lastmod>2031-01-05</lastmod>" "$T/site/sitemap.xml" || fail "the page's lastmod was not set"
  [ "$(grep -c 2031-01-05 "$T/site/sitemap.xml")" = 1 ] || fail "another page's lastmod changed"
  [ "$(norm "$T/site/dda/index.html")" = "$(norm "$T/before/dda/index.html")" ] || fail "something other than the date changed in the page"
  [ "$(norm "$T/site/sitemap.xml")" = "$(norm "$T/before/sitemap.xml")" ] || fail "something other than a lastmod changed in sitemap.xml"
  rm "$T/site/dda/index.html" "$T/site/sitemap.xml" "$T/before/dda/index.html" "$T/before/sitemap.xml"
  diff -r "$T/site" "$T/before" >/dev/null || fail "a file that was not named changed"
  cp "$ROOT/sitemap.xml" "$T/site/sitemap.xml"
  if STAMP_ROOT="$T/site" STAMP_DATE=2031-01-05 "$0" 404.html >/dev/null 2>&1; then fail "a page with no date was accepted"; fi
  if STAMP_ROOT="$T/site" STAMP_DATE=2031-01-05 "$0" nowhere/index.html >/dev/null 2>&1; then fail "a missing file was accepted"; fi
  cmp -s "$ROOT/sitemap.xml" "$T/site/sitemap.xml" || fail "a refused page still changed sitemap.xml"
  echo "self-test passed"
  exit 0
fi

[ $# -ge 1 ] || { echo "usage: tools/stamp-updated.sh <file>... | --self-test" >&2; exit 2; }
ISO="${STAMP_DATE:-$(date +%Y-%m-%d)}"
WORDS="$(date -j -f %Y-%m-%d "$ISO" "+%B %-d, %Y")"
SITEMAP="$ROOT/sitemap.xml"

# Check everything first, so a bad name changes nothing.
urls=(); files=()
for arg in "$@"; do
  rel="${arg#./}"; rel="${rel#"$ROOT"/}"
  f="$ROOT/$rel"
  [ -f "$f" ] || { echo "stamp-updated: no such page: $arg" >&2; exit 1; }
  case "$rel" in
    index.html) url="$BASE/" ;;
    */index.html) url="$BASE/${rel%index.html}" ;;
    *) echo "stamp-updated: $arg is not a page with a date (expected …/index.html)" >&2; exit 1 ;;
  esac
  grep -q 'Last updated <time datetime="[0-9-]*">' "$f" || { echo "stamp-updated: $arg has no \"Last updated\" line" >&2; exit 1; }
  grep -q "<loc>$url</loc><lastmod>" "$SITEMAP" || { echo "stamp-updated: $url is not in sitemap.xml" >&2; exit 1; }
  files+=("$f"); urls+=("$url")
done

for i in "${!files[@]}"; do
  ISO="$ISO" WORDS="$WORDS" perl -i -pe 's{(pdated <time datetime=")\d{4}-\d\d-\d\d(">)[^<]*(</time>)}{$1$ENV{ISO}$2$ENV{WORDS}$3}g' "${files[$i]}"
  ISO="$ISO" URL="${urls[$i]}" perl -i -pe 's{(<loc>\Q$ENV{URL}\E</loc><lastmod>)[^<]*}{$1$ENV{ISO}}' "$SITEMAP"
  echo "${urls[$i]}  $WORDS"
done
