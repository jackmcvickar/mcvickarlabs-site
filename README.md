# mcvickarlabs-site

The McVickar Labs website (mcvickarlabs.com), served by GitHub Pages from `main`. Never delete `CNAME`; never force-push.

When a page is added, add it to sitemap.xml.

When you change a page's content, run `tools/stamp-updated.sh` on it before committing. (A typo or style-only fix may skip it.) It sets the page's "Last updated" date and its `lastmod` in sitemap.xml to today; `tools/stamp-updated.sh --self-test` checks the script on a temp copy.

## Brand

`brand.css` holds the fonts (Inter, self-hosted in `fonts/`), the colour tokens and the header and footer logo; every page loads it. The logo files in `brand/`, and `icon.svg`, are copies of the approved artwork: replace them, never edit them. The one exception: `brand/McVickarLabs_Header_*.svg` are the horizontal logos without the "Software Studio" subtitle (unreadable at header size), with the wordmark centred on the shield. Remake them if the artwork changes.

## Working notes (`/notes/`)

Working notes are living documents. Every note page shows, under its title, "Jack McVickar · Published <date> · Last updated <date> · Version N.N", and ends with a "Changes" table, newest first (Version · Date · What changed).

Any change to a note's content:

1. bumps its version: 1.0 → 1.1 for wording or additions, 2.0 for a rewrite;
2. adds a row at the top of its Changes table (the new version, today's date, what changed);
3. gets `tools/stamp-updated.sh` run on the note, which sets "Last updated" under the title, the page footer and the sitemap to today;
4. updates the note's card on `notes/index.html` ("Published <date> · Updated <date> · Version N.N"; "Updated" only when it differs from "Published"), and that page is stamped too. Write the card's date as `Updated&nbsp;<time …>`, with the `&nbsp;`, so stamping the index does not rewrite it;
5. gets a news + feed entry only for a 2.0-level change. The note's first feed entry keeps its published date.

Before committing a change under `notes/`, run `tools/check-notes.sh`. It fails when a note's content differs from the last commit without a new version at the top of its Changes table, and when a note's title line, its Changes table and its card disagree about version or dates. `tools/check-notes.sh --self-test` checks the script on a temp copy. A fix that changes no content (a style, the navigation) needs no version.

When something ships, add an entry to news/index.html AND feed.xml (same id and date), then stamp both.
