# Review: comparison page and Perseveo-for pages

Local review of the website work merged to `main` at 095771c (templates e153fed, story format 8023ba6, comparison 823ccf9, /for content bcd1bf6). Reviewed on 27 December 2026. Nothing was pushed.

## The 7 URLs

| # | URL |
|---|---|
| 1 | https://perseveo.csmf.ro/compare/perseveo-vs-ticktick-vs-timealign |
| 2 | https://perseveo.csmf.ro/for/students |
| 3 | https://perseveo.csmf.ro/for/side-projects |
| 4 | https://perseveo.csmf.ro/for/content-creators |
| 5 | https://perseveo.csmf.ro/for/learning-an-instrument |
| 6 | https://perseveo.csmf.ro/for/multiple-projects |
| 7 | https://perseveo.csmf.ro/for/entrepreneurs |

## Tab titles and H1s

The short tab title plus the full approved title as the H1 is intended. Every tab title is 60 characters or fewer with the " · Perseveo" suffix.

| Page | `<title>` (tab) | H1 (approved title) |
|---|---|---|
| /compare/perseveo-vs-ticktick-vs-timealign | Perseveo vs TickTick vs TimeAlign: goal planners · Perseveo | Perseveo vs TickTick vs TimeAlign: which goal planner fits you? |
| /for/students | Study planner app for exams, booked to exam day · Perseveo | Study planner app for exams: a plan that holds until exam day |
| /for/side-projects | Side project planner: finish the thing after work · Perseveo | Side project planner: finish the thing after work |
| /for/content-creators | Content creator schedule app: make, edit, publish · Perseveo | A schedule app for content creators: make, edit, publish on rhythm |
| /for/learning-an-instrument | Music practice planner: a routine you’ll keep · Perseveo | Music practice planner: a practice routine you actually keep |
| /for/multiple-projects | Time blocking for multiple projects: split focus · Perseveo | Time blocking for multiple projects: split your focus without losing any |
| /for/entrepreneurs | Focus app for entrepreneurs: sales, build, admin · Perseveo | A focus app for entrepreneurs: protect time for sales, building and admin |

## How it was checked

- **Content.** Every claim in `web-app/lib/content/compare.ts` and `for.ts` was checked:
  - competitor claims against `docs/web/compare-sources.md` and `founder/competitors.md`/`.csv`, with a read-only re-check of the three public source pages;
  - Perseveo claims against `README.md`, `docs/PROJECTS.md`, `docs/FOCUS.md`, `founder/features.md` and, where the docs disagreed, the Flutter source.
- **Pages.** I built the site, ran `next start` on localhost and fetched each page. For each one I checked:
  - title, description, canonical, Open Graph and Twitter tags, H1, JSON-LD types, the story labels and note, image alt text, and internal links;
  - every internal `href` across the 7 pages: 21 unique links, all returned 200;
  - the 3 external source links: 200, plus one 301 (fixed below).
- **Screenshots.** Taken with headless Chrome through `playwright-core`. It was installed in the task's scratch folder (nothing global, no browser download) and drove the system Chrome. Each page was captured full page at 390 px and 1280 px. The script also:
  - measured horizontal overflow: none at either width;
  - computed the WCAG contrast of every visible text element in `main` and `footer` against its solid background: no element was below 4.5:1 (or 3:1 for large text). Text on gradient or image backgrounds was skipped.

## Findings and fixes

### Comparison page (`compare.ts`, `docs/web/compare-sources.md`)

| # | Finding | Fix |
|---|---|---|
| C1 | The TimeAlign App Store URL now returns 301. The app was renamed "TimeAlign: Plan Track Align" and has a new URL. | Updated the URL on the page and in compare-sources S3, with a note about the rename. |
| C2 | TimeAlign platforms said "iPhone (Apple Watch on Pro)". The listing says "Compatible with iPhone, iPad, and iPod touch". | Now "iPhone and iPad (Apple Watch on Pro)". The source line is updated. |
| C3 | The TimeAlign FAQ said Perseveo "runs on Android and the web as well as iPhone". That implies TimeAlign doesn't, but the founder files only say "Android not confirmed". | Now "it runs on iOS, Android and the web", with no implied gap. |
| C4 | TickTick was listed on "Mac and Windows". Neither the App Store listing nor the founder file names Windows; the CSV says "desktop". | Now "web and desktop", in both the table and the strengths. |
| C5 | The features table left out TimeAlign's $7.99/mo price, which the pricing card shows. | Added "or $7.99/mo" to the table. |
| C6 | The FAQ said the facts come "from each app’s public App Store listing and pricing page". TimeAlign has no pricing page as a source, and a few lines rest on the founder research (S4). | It now names the sources as they are: TickTick's listing and Premium page, TimeAlign's listing, and our own competitor research. |
| C7 | "Setup books weekly time blocks … without clashes". In the code, setup only warns about a clash and saves the block anyway (`createPlanFromWizard(allowOverlaps: true)`, docs/PROJECTS.md "Overlaps only warn here"). README.md is out of date here. | Now "and warns about clashes". The source line explains why. |
| C8 | The table said "after two slipped blocks" without "in a row". The rule is two in a row. | Added "in a row". |
| C9 | "A large, well-rated user base" goes slightly beyond the source, which only gives the rating count. | Now "Well rated by a lot of people: 4.9 stars from about 48,000 ratings". |
| C10 | The CTA said "Free on iPhone, iPad and Android" and left out the web. | Added the web. |
| OK | Prices match the live sources and compare-sources: TickTick $49.99/yr and $4.99/mo; TimeAlign $47.99/yr, $7.99/mo, Pro $59.99/yr, Pro Student $34.99/yr. "Last checked: 27 December 2026" is shown, and each card links its source. No figure marked "not captured" is stated. Every gap is worded as "not described", never as "doesn't have". No Perseveo price, Pro feature or AI claim. | None needed. |

### Perseveo-for pages (`for.ts`)

| # | Finding | Fix |
|---|---|---|
| F1 | "three starter tasks you can edit" (students, twice, and side projects). In the app the step fields start empty and the three starter tasks are only grey hint text (docs/PROJECTS.md step 6; `welcome_screen.dart`). README.md:30 is out of date. | Now "your first steps written as tasks (examples show you the idea)" and similar wording. |
| F2 | The students page had a section titled "An ‘on track for my date’ view". founder/features.md lists the "On track for your date" view as **not built**. What the app does have, per README and PROJECTS.md, is a countdown, "9 of 24 sessions done" and an hours bank. | Retitled "A countdown to exam day". The body only describes the built countdown and progress. |
| F3 | "Never clash", "can't overlap" and "won't let two subjects claim the same evening" were stated as absolute. That is only true in the block editor; the guided setup warns and allows the clash. | Changed to "checked for clashes", "checks the blocks for overlaps" and "won't save one that overlaps another" where the sentence is about adding or editing a block. The multiple-projects page now says setup warns instead. |
| F4 | The FAQ answer used on every page ("free on iPhone, iPad and Android, and on the web, with a few small ads") read as if the web shows ads. README says the web has none. | Now "The phone and tablet apps show a few small ads; the web app has none." |
| F5 | The side-projects FAQ said you can move a single session in advance "from the Week tab or the Plans change screen". Moving is only offered for a session that already went by unattended. | Now: edit a block's days and times at any time, or move a session that went by to a free slot later that week. |
| F6 | "The hours bank … only ever goes up". It goes down if a session is un-marked or a block is deleted. | Now "doesn't drop when you miss a day". |
| F7 | Entrepreneurs: "on iPhone, Shortcuts can turn on a Focus mode when the timer starts". iOS has no such trigger. The guide sets up one shortcut that does both (docs/FOCUS.md). | Now "a Shortcuts guide sets up one shortcut that starts the timer and turns on a Focus mode". |
| F8 | Instrument page: the copy implied picking a 25/5 timer for one session. The work and break lengths are a single Settings value. | Now "Set the work and break lengths that suit you in Settings…". Removed the per-session "(25 minutes on, 5 off)" from the example week. |
| F9 | "Blocks can be as short or long as you like". A block can't cross midnight. | Now "any length within a day". |
| F10 | The task reminder was described both as "the morning before" and as "the day before" (it fires at 09:00 the day before). | Now "the day before" everywhere. "Thursday morning" stays for the Friday upload, which is accurate. |
| OK | Example stories: every story (3 per page, 18 in total) is first name + situation + a third-person scenario, under "How people might use Perseveo" with "Illustrative examples, not customer reviews." and a visible "Example story" label. There are no quotes, surnames, photos or ratings. The only JSON-LD is FAQPage: no Review, AggregateRating or Testimonial. No paid plan, Plus, AI or Perseveo price appears anywhere. | None needed. |

### Pages, SEO and accessibility

| Check | Result |
|---|---|
| Unique title and description | Yes. Tests check uniqueness across the whole site. |
| Canonical | `https://perseveo.csmf.ro/compare/…` and `https://perseveo.csmf.ro/for/…` on all 7 pages. |
| OG/Twitter | `og:title`, `og:description`, `og:url` (absolute), `og:image` (1200×630) and `twitter:card` = summary_large_image on all 7 pages. |
| Internal links | Each page's "More from Perseveo" block links the other 6 pages. The footer links all 7. All returned 200. |
| Headings | One H1 per page and no skipped levels (a test enforces this). The FAQ, stories and related links use H2, with H3 inside. |
| Alt text | Every `<img>` has alt text: the store badges and the QR code. The new pages have no other images. |
| Contrast | No failing text found (see above). Links in the related block and the footer use the site's purple on cream. |
| Mobile (390 px) | No horizontal overflow. The comparison table scrolls inside a focusable, labelled region. Cards stack into one column. |
| Home page "Perseveo for…" | Renders an H2 "Perseveo for…", a list of the 6 /for links and "Weighing up apps? Perseveo vs TickTick vs TimeAlign". |
| Footer | "Perseveo for: Students · Side projects · Content creators · Learning an instrument · Multiple projects · Entrepreneurs" and "Compare: Perseveo vs TickTick vs TimeAlign" on every page. |
| Screenshot note | In the first full-page captures the final call-to-action card looked empty. The cause was the store badges' `loading="lazy"`, not a site bug. The script now scrolls each page first, and the committed screenshots show the badges. |

### Left as is (not in scope, worth a follow-up)

- `README.md` lines 28–31 still say setup creates "three editable starter tasks" and blocks "that do not clash". docs/PROJECTS.md and the code say otherwise. The site copy now follows the code.
- `founder/features.md` lists the on-track view, the reminder check and the lighter plan as not built or partly built. README and PROJECTS.md document the countdown, progress and lighter plan as built. The site avoids the "on track" name and claims only what README, PROJECTS and the code show.
- The home page FAQ (existing copy, not part of this work) says "Pro features will come later". That describes the future, not a built feature, so I left it.
- `founder/competitors.csv` still has the old TimeAlign URL. founder/ is read-only for this task.

## Built sitemap.xml

```xml
<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
<url><loc>https://perseveo.csmf.ro/</loc><lastmod>2026-12-09</lastmod><changefreq>monthly</changefreq><priority>1</priority></url>
<url><loc>https://perseveo.csmf.ro/support</loc><lastmod>2026-12-09</lastmod><changefreq>monthly</changefreq><priority>0.6</priority></url>
<url><loc>https://perseveo.csmf.ro/privacy</loc><lastmod>2026-12-14</lastmod><changefreq>monthly</changefreq><priority>0.4</priority></url>
<url><loc>https://perseveo.csmf.ro/terms</loc><lastmod>2026-12-11</lastmod><changefreq>monthly</changefreq><priority>0.4</priority></url>
<url><loc>https://perseveo.csmf.ro/delete-account</loc><lastmod>2026-12-07</lastmod><changefreq>monthly</changefreq><priority>0.3</priority></url>
<url><loc>https://perseveo.csmf.ro/for/students</loc><lastmod>2026-12-27</lastmod><changefreq>monthly</changefreq><priority>0.7</priority></url>
<url><loc>https://perseveo.csmf.ro/for/side-projects</loc><lastmod>2026-12-27</lastmod><changefreq>monthly</changefreq><priority>0.7</priority></url>
<url><loc>https://perseveo.csmf.ro/for/content-creators</loc><lastmod>2026-12-27</lastmod><changefreq>monthly</changefreq><priority>0.7</priority></url>
<url><loc>https://perseveo.csmf.ro/for/learning-an-instrument</loc><lastmod>2026-12-27</lastmod><changefreq>monthly</changefreq><priority>0.7</priority></url>
<url><loc>https://perseveo.csmf.ro/for/multiple-projects</loc><lastmod>2026-12-27</lastmod><changefreq>monthly</changefreq><priority>0.7</priority></url>
<url><loc>https://perseveo.csmf.ro/for/entrepreneurs</loc><lastmod>2026-12-27</lastmod><changefreq>monthly</changefreq><priority>0.7</priority></url>
<url><loc>https://perseveo.csmf.ro/compare/perseveo-vs-ticktick-vs-timealign</loc><lastmod>2026-12-27</lastmod><changefreq>monthly</changefreq><priority>0.7</priority></url>
</urlset>
```

(Next prints one tag per line. The tags are joined onto one line per `<url>` here for length; the content is the same.) All 7 new pages are listed.

## Built robots.txt

```
User-Agent: *
Allow: /

Sitemap: https://perseveo.csmf.ro/sitemap.xml
```

Everything is allowed, including /for/* and /compare/*.

## Screenshots

`docs/web/screenshots/`: `<page>-390.png` and `<page>-1280.png`, full page, for `compare-perseveo-vs-ticktick-vs-timealign`, `for-students`, `for-side-projects`, `for-content-creators`, `for-learning-an-instrument`, `for-multiple-projects` and `for-entrepreneurs`. That is 14 files.

## Checks

`pnpm lint`, `pnpm typecheck`, `pnpm test` (140 tests, including a new regression test for the claims fixed above) and `pnpm build` (17 static pages) all pass.

## Diff summary

### `git diff --stat origin/main` (origin/main = 626fe34; includes everything merged for this project plus this review)

```
 docs/web/compare-sources.md                                             |  77 +++++++++++++
 docs/web/review.md                                                      | 204 +++++++++++++++++++++++++++++++++++
 docs/web/screenshots/compare-perseveo-vs-ticktick-vs-timealign-1280.png | Bin 0 -> 670020 bytes
 docs/web/screenshots/compare-perseveo-vs-ticktick-vs-timealign-390.png  | Bin 0 -> 537838 bytes
 docs/web/screenshots/for-content-creators-1280.png                      | Bin 0 -> 711356 bytes
 docs/web/screenshots/for-content-creators-390.png                       | Bin 0 -> 586481 bytes
 docs/web/screenshots/for-entrepreneurs-1280.png                         | Bin 0 -> 775408 bytes
 docs/web/screenshots/for-entrepreneurs-390.png                          | Bin 0 -> 622451 bytes
 docs/web/screenshots/for-learning-an-instrument-1280.png                | Bin 0 -> 691822 bytes
 docs/web/screenshots/for-learning-an-instrument-390.png                 | Bin 0 -> 561326 bytes
 docs/web/screenshots/for-multiple-projects-1280.png                     | Bin 0 -> 761609 bytes
 docs/web/screenshots/for-multiple-projects-390.png                      | Bin 0 -> 601490 bytes
 docs/web/screenshots/for-side-projects-1280.png                         | Bin 0 -> 724576 bytes
 docs/web/screenshots/for-side-projects-390.png                          | Bin 0 -> 575425 bytes
 docs/web/screenshots/for-students-1280.png                              | Bin 0 -> 777409 bytes
 docs/web/screenshots/for-students-390.png                               | Bin 0 -> 615509 bytes
 web-app/app/compare/[slug]/page.tsx                                     | 116 ++++++++++++++++++++
 web-app/app/for/[slug]/page.tsx                                         |  86 +++++++++++++++
 web-app/app/globals.css                                                 |  79 ++++++++++++++
 web-app/app/page.tsx                                                    |  19 ++++
 web-app/app/sitemap.ts                                                  |   7 +-
 web-app/components/ContentSections.tsx                                  |  55 ++++++++++
 web-app/components/ExampleStory.tsx                                     |  38 +++++++
 web-app/components/SiteFooter.tsx                                       |  22 ++++
 web-app/lib/content/compare.ts                                          | 237 ++++++++++++++++++++++++++++++++++++++++
 web-app/lib/content/for.ts                                              | 714 ++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
 web-app/lib/content/types.ts                                            |  23 ++++
 web-app/lib/jsonld.ts                                                   |  19 ++++
 web-app/tests/content.test.tsx                                          | 285 ++++++++++++++++++++++++++++++++++++++++++++++++
 web-app/tests/seo.test.ts                                               |   3 +-
 30 files changed, 1982 insertions(+), 2 deletions(-)
```

### One line per changed file

| File | What changed |
|---|---|
| docs/web/compare-sources.md | Claim → source list for the comparison page. This review: new TimeAlign URL, iPad, "desktop" for TickTick, setup clash wording, "in a row", FAQ sourcing note. |
| docs/web/review.md | This review. |
| docs/web/screenshots/*.png (14) | Full-page screenshots of the 7 pages at 390 px and 1280 px. |
| web-app/app/compare/[slug]/page.tsx | Comparison page template: hero, who-it's-for, three-column table, strengths, prices with Last checked and sources, FAQ, CTA, related links. |
| web-app/app/for/[slug]/page.tsx | Perseveo-for template: hero with store CTA, problem, how it helps, example week, example stories, FAQ, CTA, related links. |
| web-app/app/globals.css | Styles for the new sections: table, strengths, price cards, week list, stories, related links, footer pages, home "Perseveo for…". |
| web-app/app/page.tsx | Home page "Perseveo for…" section linking the 6 /for pages and the comparison page. |
| web-app/app/sitemap.ts | Adds the /for and /compare pages from the content files. |
| web-app/components/ContentSections.tsx | Shared FAQ, CTA band and "More from Perseveo" related-links sections. |
| web-app/components/ExampleStory.tsx | ExampleStory and ExampleStories: "Example story" label, heading and the "Illustrative examples" note; no review markup. |
| web-app/components/SiteFooter.tsx | Footer links to the 6 /for pages and the comparison page. |
| web-app/lib/content/compare.ts | Comparison page content. This review: fixes C1–C10. |
| web-app/lib/content/for.ts | Six Perseveo-for pages. This review: fixes F1–F10. |
| web-app/lib/content/types.ts | Shared FaqItem, ExampleStoryData and Cta types. |
| web-app/lib/jsonld.ts | `faqPageJsonLd` for the new pages (FAQPage only). |
| web-app/tests/content.test.tsx | Route, metadata, sitemap, robots, footer, home and story tests. This review: adds the claims regression test. |
| web-app/tests/seo.test.ts | The sitemap test checks the first 5 (fixed) entries and that the delete-account callback stays out, so new content pages can be added. |

### This review's own changes (vs main 095771c)

The four files above (compare-sources.md, compare.ts, for.ts, content.test.tsx), plus review.md and the 14 screenshots.
