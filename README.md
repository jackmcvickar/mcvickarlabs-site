# mcvickarlabs-site

The McVickar Labs website (mcvickarlabs.com), served by GitHub Pages from `main`. Never delete `CNAME`; never force-push.

When a page is added, add it to sitemap.xml.

When you change a page's content, run `tools/stamp-updated.sh` on it before committing. (A typo or style-only fix may skip it.) It sets the page's "Last updated" date and its `lastmod` in sitemap.xml to today; `tools/stamp-updated.sh --self-test` checks the script on a temp copy.

When something ships, add an entry to news/index.html AND feed.xml (same id and date), then stamp both.
