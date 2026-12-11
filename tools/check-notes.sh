#!/bin/bash
# Checks the working notes under notes/ (see README, "Working notes").
#
#   tools/check-notes.sh               compares with HEAD
#   tools/check-notes.sh --base <ref>  compares with another commit
#   tools/check-notes.sh --self-test   runs on a temp copy of the site; changes nothing here
#
# Fails (exit 1) when:
#   - a note's content differs from the base commit and the version at the top of its
#     Changes table is the same as in the base commit;
#   - a note's title line ("Published … · Last updated … · Version N.N"), its Changes table
#     (newest first) and its card on notes/index.html disagree about version or dates.
# "Content" is the text inside <article class="note">, without the title line's dates and
# version and without the Changes table. Styles, navigation and the footer are not content.
# NOTES_ROOT exists for the self-test.
set -euo pipefail
ROOT="${NOTES_ROOT:-$(cd "$(dirname "$0")/.." && pwd -P)}"

if [ "${1:-}" = "--self-test" ]; then
  T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
  mkdir "$T/site"; (cd "$ROOT" && tar cf - --exclude .git --exclude '*.mp4' .) | (cd "$T/site" && tar xf -)
  cd "$T/site" && git init -q . && git add -A && git -c user.name=t -c user.email=t@t commit -q -m base
  fail() { echo "SELF-TEST FAILED: $1" >&2; exit 1; }
  N="$(ls notes/*/index.html | head -1)"
  NOTES_ROOT="$T/site" "$0" >/dev/null || fail "the unchanged site did not pass"
  perl -i -pe 's{(<h2 id="[^"]*">)}{<p>A new sentence.</p>\n    $1} if /<h2 id=/ && !$d++' "$N"
  if NOTES_ROOT="$T/site" "$0" >/dev/null 2>&1; then fail "changed content with no new Changes row passed"; fi
  perl -i -pe 's{(Version )1\.0(</p>)}{${1}1.1$2}' "$N"
  perl -0 -i -pe 's{(<table class="cmp changes">.*?<tbody>\n)}{$1        <tr><td>1.1</td><td><time datetime="2026-12-10">December 10, 2026</time></td><td>Test.</td></tr>\n}s' "$N"
  if NOTES_ROOT="$T/site" "$0" >/dev/null 2>&1; then fail "a card with the old version passed"; fi
  SLUG="$(basename "$(dirname "$N")")"
  perl -0 -i -pe 's{(<article class="entry" id="\Q'"$SLUG"'\E">.*?· Version )1\.0}{${1}1.1}s' notes/index.html
  NOTES_ROOT="$T/site" "$0" >/dev/null || fail "changed content with a new version, row and card did not pass"
  git checkout -q -- . && perl -i -pe 's{<nav aria-label="Site">}{<nav aria-label="Site" data-x="1">}' "$N"
  NOTES_ROOT="$T/site" "$0" >/dev/null || fail "a change outside the note's content did not pass"
  echo "self-test passed"; exit 0
fi

BASE=HEAD
if [ "${1:-}" = "--base" ]; then BASE="${2:?--base needs a commit}"; fi
cd "$ROOT"
exec python3 - "$BASE" <<'PY'
import re, subprocess, sys, glob, os
base = sys.argv[1]; bad = []
TIME = r'<time datetime="(\d{4}-\d\d-\d\d)">[^<]*</time>'
def parts(html):
    a = re.search(r'<article class="note">(.*?)</article>', html, re.S)
    if not a: return None
    a = a.group(1)
    by = re.search(r'Published ' + TIME + r' · Last updated ' + TIME + r' · Version ([\d.]+)</p>', a)
    ch = re.search(r'<table class="cmp changes">(.*?)</table>', a, re.S)
    rows = re.findall(r'<tr><td>([\d.]+)</td><td>' + TIME + r'</td>', ch.group(1)) if ch else []
    body = re.sub(r'<p class="byline">.*?</p>', '', a, flags=re.S)
    body = re.sub(r'<table class="cmp changes">.*?</table>', '', body, flags=re.S)
    return by.groups() if by else None, rows, re.sub(r'\s+', ' ', body)
index = open('notes/index.html').read() if os.path.exists('notes/index.html') else ''
notes = sorted(glob.glob('notes/*/index.html'))
if not notes: bad.append('no notes found under notes/')
for f in notes:
    slug = f.split('/')[1]; p = parts(open(f).read())
    if p is None: bad.append(f'{f}: no <article class="note">'); continue
    by, rows, body = p
    if not by: bad.append(f'{f}: no "Published … · Last updated … · Version N.N" line under the title'); continue
    if not rows: bad.append(f'{f}: no Changes table'); continue
    pub, upd, ver = by
    if rows[0][0] != ver: bad.append(f'{f}: the title line says version {ver}, the top Changes row says {rows[0][0]}')
    if rows[0][1] != upd: bad.append(f'{f}: "Last updated" is {upd}, the top Changes row is dated {rows[0][1]} (content changed without a Changes row?)')
    if rows[-1][1] != pub: bad.append(f'{f}: "Published" is {pub}, the first version in Changes is dated {rows[-1][1]}')
    key = [tuple(int(x) for x in v.split('.')) for v, _ in rows]
    if key != sorted(key, reverse=True) or len(set(key)) != len(key): bad.append(f'{f}: the Changes rows are not newest first, each version once')
    card = re.search(r'<article class="entry" id="' + re.escape(slug) + r'">(.*?)</article>', index, re.S)
    if not card: bad.append(f'notes/index.html: no card with id "{slug}"')
    else:
        c = card.group(1)
        cp = re.search(r'Published ' + TIME, c); cu = re.search(r'Updated(?:&nbsp;| )' + TIME, c); cv = re.search(r'Version ([\d.]+)', c)
        if not cp or cp.group(1) != pub: bad.append(f'notes/index.html: the card for {slug} does not say Published {pub}')
        if not cv or cv.group(1) != ver: bad.append(f'notes/index.html: the card for {slug} does not say Version {ver}')
        if upd != pub and (not cu or cu.group(1) != upd): bad.append(f'notes/index.html: the card for {slug} does not say Updated {upd}')
        if upd == pub and cu: bad.append(f'notes/index.html: the card for {slug} shows Updated, but the note was not updated after it was published')
    old = subprocess.run(['git', 'show', f'{base}:{f}'], capture_output=True, text=True)
    if old.returncode == 0:
        q = parts(old.stdout)
        if q and q[1] and q[2] != body and q[1][0][0] == rows[0][0]:
            bad.append(f'{f}: the content differs from {base} but the version is still {ver}: bump it and add a Changes row')
for b in bad: print('check-notes: ' + b, file=sys.stderr)
if bad: sys.exit(1)
print(f'check-notes: {len(notes)} note(s) pass')
PY
