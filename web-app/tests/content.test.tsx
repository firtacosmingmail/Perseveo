import { render, screen, within } from "@testing-library/react";
import type { Metadata } from "next";
import { describe, expect, it, vi } from "vitest";

// next/font only works inside the Next compiler.
vi.mock("next/font/google", () => ({
  Fredoka: () => ({ variable: "font-fredoka" }),
  Nunito: () => ({ variable: "font-nunito" }),
}));

import Home, { metadata as homeMetadata } from "@/app/page";
import { metadata as supportMetadata } from "@/app/support/page";
import { metadata as privacyMetadata } from "@/app/privacy/page";
import { metadata as termsMetadata } from "@/app/terms/page";
import { metadata as deleteMetadata } from "@/app/delete-account/page";
import ForRoute, * as forRoute from "@/app/for/[slug]/page";
import CompareRoute, * as compareRoute from "@/app/compare/[slug]/page";
import robots from "@/app/robots";
import sitemap from "@/app/sitemap";
import { ExampleStories, ExampleStory } from "@/components/ExampleStory";
import { SiteFooter } from "@/components/SiteFooter";
import { COMPARE_PAGES, comparePath } from "@/lib/content/compare";
import { FOR_PAGES, forPath } from "@/lib/content/for";

const SITE = "https://perseveo.csmf.ro";
const params = (slug: string) => ({ params: Promise.resolve({ slug }), searchParams: Promise.resolve({}) });

async function renderFor(slug: string) {
  return render(await ForRoute(params(slug) as never));
}
async function renderCompare(slug: string) {
  return render(await CompareRoute(params(slug) as never));
}

/** Every JSON-LD node on the rendered page, flattened through @graph. */
function jsonLdNodes(container: HTMLElement): Record<string, unknown>[] {
  return [...container.querySelectorAll('script[type="application/ld+json"]')].flatMap((s) => {
    const data = JSON.parse(s.textContent ?? "{}");
    return (data["@graph"] ?? [data]) as Record<string, unknown>[];
  });
}

function expectNoReviewMarkup(container: HTMLElement) {
  const raw = [...container.querySelectorAll('script[type="application/ld+json"]')].map((s) => s.textContent).join("\n");
  expect(raw).not.toMatch(/"Review"|"AggregateRating"|"Testimonial"|aggregateRating|"review"|ratingValue/i);
  for (const n of jsonLdNodes(container)) expect(["Review", "AggregateRating", "Testimonial"]).not.toContain(n["@type"]);
  expect(container.textContent).not.toMatch(/★|☆|\d(\.\d)? ?\/ ?5 stars?/i);
}

function expectHeadingOrder(container: HTMLElement) {
  const levels = [...container.querySelectorAll("h1,h2,h3,h4,h5,h6")].map((h) => Number(h.tagName[1]));
  expect(levels[0]).toBe(1);
  expect(levels.filter((l) => l === 1)).toHaveLength(1);
  for (let i = 1; i < levels.length; i++) expect(levels[i] - levels[i - 1]).toBeLessThanOrEqual(1);
}

const allPages = [
  ...FOR_PAGES.map((p) => ({ path: forPath(p.slug), title: p.title, description: p.description })),
  ...COMPARE_PAGES.map((p) => ({ path: comparePath(p.slug), title: p.title, description: p.description })),
];

describe("content files", () => {
  it("have at least one entry each, with URL-safe, unique slugs", () => {
    expect(FOR_PAGES.length).toBeGreaterThan(0);
    expect(COMPARE_PAGES.map((p) => p.slug)).toContain("perseveo-vs-ticktick-vs-timealign");
    for (const p of [...FOR_PAGES, ...COMPARE_PAGES]) expect(p.slug).toMatch(/^[a-z0-9]+(-[a-z0-9]+)*$/);
    expect(new Set(allPages.map((p) => p.path)).size).toBe(allPages.length);
  });

  it("keep the whole <title> ≤ 60 characters and descriptions ≤ 155", () => {
    // /for titles get the layout's " · Perseveo" suffix; /compare titles are absolute (they already name Perseveo).
    const fullTitles = new Map([
      ...FOR_PAGES.map((p) => [forPath(p.slug), `${p.title} · Perseveo`] as const),
      ...COMPARE_PAGES.map((p) => [comparePath(p.slug), p.title] as const),
    ]);
    for (const p of allPages) {
      expect(fullTitles.get(p.path)!.length, p.path).toBeLessThanOrEqual(60);
      expect(p.description.length, p.path).toBeLessThanOrEqual(155);
      expect(p.description.length, p.path).toBeGreaterThan(50);
    }
  });

  it("give every comparison row one value per product, three products and sourced prices", () => {
    for (const p of COMPARE_PAGES) {
      expect(p.products).toEqual(["Perseveo", "TickTick", "TimeAlign"]);
      for (const row of p.features.rows) expect(row.values).toHaveLength(p.products.length);
      expect(p.choose.items.map((c) => c.product)).toEqual([...p.products]);
      // A "*" in the table needs the footnote that explains it.
      if (JSON.stringify(p.features.rows).includes("*")) expect(p.features.footnote).toMatch(/^\*/);
      expect(p.pricing.sources.length).toBeGreaterThan(0);
      for (const s of p.pricing.sources) expect(s.url).toMatch(/^https:\/\//);
    }
  });

  it("give every /for page 2–3 example stories: first name, situation and a third-person scenario", () => {
    for (const p of FOR_PAGES) {
      expect(p.stories.length, p.slug).toBeGreaterThanOrEqual(2);
      expect(p.stories.length, p.slug).toBeLessThanOrEqual(3);
      for (const s of p.stories) {
        expect(Object.keys(s).sort()).toEqual(["name", "scenario", "situation"]);
        expect(s.name, "first name only").toMatch(/^[A-Z][a-z]+$/);
        expect(s.situation).toMatch(/^[a-z]/);
        expect(s.scenario.startsWith(s.name), "third person, starting with the name").toBe(true);
        expect(s.scenario).not.toMatch(/[“”"]|\b(I|I’m|I'd|I’d|my|me)\b/);
      }
    }
  });

  it("make only claims the app and the sources back (review fixes, 27 Dec 2026)", async () => {
    const { readFileSync } = await import("node:fs");
    const { resolve } = await import("node:path");
    // vitest runs from web-app/.
    const sources = readFileSync(resolve(process.cwd(), "../docs/web/compare-sources.md"), "utf8");
    const all = JSON.stringify([FOR_PAGES, COMPARE_PAGES]);
    // Setup step fields start empty (the starter tasks are hint text) and setup only warns about clashes.
    expect(all).not.toMatch(/three starter tasks|three tasks you can rewrite|setup books[^"]*without clashes/i);
    // "On track for your date" is listed as not built in founder/features.md.
    expect(all).not.toMatch(/on track for (my|your) date/i);
    // The hours bank goes down if a session is un-marked or a block is deleted.
    expect(all).not.toMatch(/only ever goes up/);
    // No source names Mac or Windows for TickTick.
    expect(all).not.toMatch(/Mac and Windows/);
    // An old claim from before Cosmin said there is no web app (PR #83).
    expect(all).not.toMatch(/and on the web, with a few small ads/);
    // Every competitor source on the page is listed in docs/web/compare-sources.md.
    for (const p of COMPARE_PAGES) for (const s of p.pricing.sources) expect(sources, s.url).toContain(s.url);
    // Cosmin's rules (27 Dec 2026): never "free forever"; TimeAlign's listing names no iPad, and its
    // sources disagree on which plan has Apple Health, so neither is claimed.
    expect(all).not.toMatch(/free forever/i);
    const compare = JSON.stringify(COMPARE_PAGES);
    expect(compare).not.toMatch(/Apple Health/);
    for (const p of COMPARE_PAGES) for (const row of p.features.rows) expect(row.values[2]).not.toMatch(/iPad/);
    // No leftover jargon or pasted citation residue.
    expect(compare).not.toMatch(/whole loop|\btoki\b|timealignapp(?!\.com)|apps\.apple\.com"/i);
  });
});

describe("routes", () => {
  it("prerender exactly the content entries and 404 any other slug", () => {
    expect(forRoute.dynamicParams).toBe(false);
    expect(compareRoute.dynamicParams).toBe(false);
    expect(forRoute.generateStaticParams()).toEqual(FOR_PAGES.map((p) => ({ slug: p.slug })));
    expect(compareRoute.generateStaticParams()).toEqual(COMPARE_PAGES.map((p) => ({ slug: p.slug })));
  });

  it("call notFound for an unknown slug", async () => {
    await expect(ForRoute(params("nope") as never)).rejects.toThrow();
    await expect(CompareRoute(params("nope") as never)).rejects.toThrow();
  });
});

describe.each(FOR_PAGES)("/for/$slug", (page) => {
  it("renders the hero, problem, help, example week, stories, FAQ, CTA and related links", async () => {
    const { container } = await renderFor(page.slug);
    expect(screen.getByRole("heading", { level: 1 })).toHaveTextContent(page.hero.heading);
    for (const name of [page.problem.heading, page.helps.heading, page.exampleWeek.heading, "How people might use Perseveo", "Questions", page.cta.heading]) {
      expect(screen.getByRole("heading", { level: 2, name })).toBeInTheDocument();
    }
    for (const d of page.exampleWeek.days) expect(screen.getByText(d.day)).toBeInTheDocument();
    for (const f of page.faq) expect(screen.getByText(f.q)).toBeInTheDocument();
    // Store CTA (hero + closing band).
    expect(container.querySelectorAll('a[href="https://apps.apple.com/app/perseveo/id6840350118"]').length).toBeGreaterThan(0);
    // Related links: the other /for pages and the comparison, never itself.
    const related = screen.getByRole("navigation", { name: /more from perseveo/i });
    for (const c of COMPARE_PAGES) expect(within(related).getByRole("link", { name: c.label })).toHaveAttribute("href", comparePath(c.slug));
    for (const other of FOR_PAGES.filter((p) => p.slug !== page.slug)) {
      expect(within(related).getByRole("link", { name: new RegExp(other.label, "i") })).toHaveAttribute("href", forPath(other.slug));
    }
    expect(related.querySelector(`a[href="${forPath(page.slug)}"]`)).toBeNull();
    expectHeadingOrder(container);
  });

  it("shows the 'not customer reviews' note, labels every story, and has no Review/Testimonial JSON-LD", async () => {
    const { container } = await renderFor(page.slug);
    const section = screen.getByRole("heading", { level: 2, name: "How people might use Perseveo" }).closest("section")!;
    expect(within(section).getByText("Illustrative examples, not customer reviews.")).toBeVisible();
    for (const s of page.stories) expect(within(section).getByRole("heading", { level: 3, name: `${s.name}, ${s.situation}` })).toBeInTheDocument();
    expect(section.querySelector("img, blockquote, q, [itemtype]")).toBeNull();
    const stories = container.querySelectorAll(".example-story");
    expect(stories).toHaveLength(page.stories.length);
    for (const s of stories) expect(within(s as HTMLElement).getByText("Example story")).toBeVisible();
    expectNoReviewMarkup(container);
  });

  it("marks up exactly the visible FAQ as FAQPage", async () => {
    const { container } = await renderFor(page.slug);
    const nodes = jsonLdNodes(container);
    expect(nodes.map((n) => n["@type"])).toEqual(["FAQPage"]);
    const faq = nodes[0].mainEntity as { name: string; acceptedAnswer: { text: string } }[];
    expect(faq.map((q) => [q.name, q.acceptedAnswer.text])).toEqual(page.faq.map((f) => [f.q, f.a]));
  });
});

describe.each(COMPARE_PAGES)("/compare/$slug", (page) => {
  it("renders the hero with store badges, then Cosmin's sections in order", async () => {
    const { container } = await renderCompare(page.slug);
    expect(screen.getByRole("heading", { level: 1 })).toHaveTextContent(page.hero.heading);
    // Store badges in the hero, under the lead, followed by the note.
    const hero = container.querySelector(".content-hero") as HTMLElement;
    expect(within(hero).getByRole("img", { name: "Download on the App Store" })).toBeInTheDocument();
    expect(within(hero).getByRole("img", { name: "Get it on Google Play" })).toBeInTheDocument();
    expect(within(hero).getByText(page.hero.note)).toBeInTheDocument();
    const h2s = [...container.querySelectorAll("h2")].map((h) => h.textContent);
    expect(h2s).toEqual([
      page.choose.heading,
      page.perseveo.heading,
      page.recovery.heading,
      page.features.heading,
      page.pricing.heading,
      page.alternatives.heading,
      "Questions",
      page.cta.heading,
      "More from Perseveo",
    ]);
    expectHeadingOrder(container);
  });

  it("shows the three choices, the three Perseveo points and the recovery button to the stores", async () => {
    await renderCompare(page.slug);
    for (const c of page.choose.items) expect(screen.getByText(`Choose ${c.product}`)).toBeInTheDocument();
    for (const pt of page.perseveo.points) expect(screen.getByRole("heading", { level: 3, name: pt.title })).toBeInTheDocument();
    expect(screen.getByText(/37 days left\. 9 of 24 sessions done\./)).toBeInTheDocument();
    // Before hydration (and on a computer) the button jumps to the hero's badges and QR code.
    expect(screen.getByRole("link", { name: page.recovery.button })).toHaveAttribute("href", "#get");
    expect(document.getElementById("get")).not.toBeNull();
  });

  it("renders the side-by-side table with its footnote, prices with sources (no Last checked line), FAQ and CTA", async () => {
    const { container } = await renderCompare(page.slug);
    const table = screen.getByRole("table");
    const cols = within(table).getAllByRole("columnheader").map((c) => c.textContent);
    expect(cols).toEqual(["Feature", "Perseveo", "TickTick", "TimeAlign"]);
    expect(within(table).getAllByRole("row")).toHaveLength(page.features.rows.length + 1);
    expect(page.features.rows).toHaveLength(8);
    expect(screen.getByText(page.features.footnote)).toBeInTheDocument();
    // Cosmin (PR #83): the date stays in docs/web/compare-sources.md, not on the page.
    expect(container.textContent).not.toMatch(/last checked/i);
    for (const s of page.pricing.sources) expect(screen.getByRole("link", { name: s.label })).toHaveAttribute("href", s.url);
    for (const f of page.faq) expect(screen.getByText(f.q)).toBeInTheDocument();
    const cta = screen.getByRole("heading", { level: 2, name: page.cta.heading }).closest("section") as HTMLElement;
    expect(within(cta).getByRole("img", { name: "Download on the App Store" })).toBeInTheDocument();
    expect(within(cta).getByRole("img", { name: "Get it on Google Play" })).toBeInTheDocument();
    expect(container.querySelectorAll('a[href="https://play.google.com/store/apps/details?id=ro.csm.perseveo"]').length).toBeGreaterThan(0);
    const related = screen.getByRole("navigation", { name: /more from perseveo/i });
    for (const p of FOR_PAGES) expect(within(related).getByRole("link", { name: new RegExp(p.label, "i") })).toHaveAttribute("href", forPath(p.slug));
  });

  it("shows 'Perseveo' in the hero lead in the brand colour", async () => {
    const { container } = await renderCompare(page.slug);
    const lead = container.querySelector(".hero-lead") as HTMLElement;
    expect(lead).toHaveTextContent(page.hero.lead);
    const word = lead.querySelectorAll(".brand-word");
    expect(word).toHaveLength(1);
    expect(word[0]).toHaveTextContent(/^Perseveo$/);
    expect(word[0].tagName).toBe("STRONG");
  });

  it("highlights the Perseveo column, header and every cell, and no other", async () => {
    await renderCompare(page.slug);
    const table = screen.getByRole("table");
    const marked = [...table.querySelectorAll(".is-perseveo")];
    expect(marked).toHaveLength(page.features.rows.length + 1);
    expect(marked[0]).toHaveTextContent(/^Perseveo$/);
    for (const row of within(table).getAllByRole("row").slice(1)) {
      const cells = row.querySelectorAll("td");
      expect(cells[0]).toHaveClass("is-perseveo");
      expect(row.querySelectorAll(".is-perseveo")).toHaveLength(1);
    }
  });

  it("closes 'When another app is the better choice' with when Perseveo is the one, using built features only", async () => {
    await renderCompare(page.slug);
    const section = screen.getByRole("heading", { level: 2, name: page.alternatives.heading }).closest("section") as HTMLElement;
    const last = [...section.querySelectorAll("p")].at(-1)?.textContent ?? "";
    expect(last).toMatch(/^But if you have something to finish by a date and starting is the hard part, Perseveo is the one for you\./);
    expect(last).toMatch(/weekly blocks/);
    expect(last).toMatch(/15 minutes before/);
    expect(last).toMatch(/focus timer/);
    // Pending decisions (pricing, ads, several projects) stay out of it.
    expect(last).not.toMatch(/free|ad-free|\bads?\b|price|projects|\$|\bAI\b/i);
  });

  it("has FAQPage JSON-LD with the six questions, and no Review or rating markup", async () => {
    const { container } = await renderCompare(page.slug);
    const nodes = jsonLdNodes(container);
    expect(nodes.map((n) => n["@type"])).toEqual(["FAQPage"]);
    const faq = nodes[0].mainEntity as { name: string; acceptedAnswer: { text: string } }[];
    expect(faq).toHaveLength(6);
    expect(faq.map((q) => [q.name, q.acceptedAnswer.text])).toEqual(page.faq.map((f) => [f.q, f.a]));
    expectNoReviewMarkup(container);
  });

  it("shows the Free and Plus plans with the Plus prices and trial (issue #61)", async () => {
    const { container } = await renderCompare(page.slug);
    const pricing = screen.getByRole("heading", { level: 2, name: page.pricing.heading }).closest("section") as HTMLElement;
    const cards = within(pricing).getByRole("list", { name: "Perseveo plans" });
    expect(within(cards).getByRole("heading", { level: 3, name: "Free" })).toBeInTheDocument();
    expect(within(cards).getByRole("heading", { level: 3, name: "Perseveo Plus" })).toBeInTheDocument();
    expect(within(cards).getByText("$2.99 / €2.99 a month")).toBeInTheDocument();
    expect(within(cards).getByText("or $29.99 / €29.99 a year")).toBeInTheDocument();
    expect(within(cards).getByText("Unlimited projects")).toBeInTheDocument();
    expect(within(cards).getByText(/home-screen widgets, including the Pomodoro widget/)).toBeInTheDocument();
    expect(within(cards).getByText("2-week free trial on both plans")).toBeInTheDocument();
    expect(within(cards).getByText(/local currency/)).toBeInTheDocument();
    // The TickTick/TimeAlign free-plan sentence and the sources stay.
    expect(within(pricing).getByText(/TickTick and TimeAlign have free plans too/)).toBeInTheDocument();
    const table = screen.getByRole("table");
    expect(within(table).getByText("Plus: $29.99 a year or $2.99 a month (2-week free trial)")).toBeInTheDocument();
    expect(container.textContent).toMatch(/\$2\.99 a month or \$29\.99 a year, with a 2-week free trial/);
  });

  it("drops every 'no paid plan' line and stays within the decided prices (issue #61)", () => {
    const all = JSON.stringify([FOR_PAGES, COMPARE_PAGES]);
    expect(all).not.toMatch(/no paid plan|None today|paid plan today|free forever|founding|launch price/i);
    // Perseveo is never "Pro" (TimeAlign's Pro is a competitor's plan and only appears in its own cells).
    const perseveoCopy = JSON.stringify([
      FOR_PAGES,
      COMPARE_PAGES.map((p) => [
        p.hero,
        p.perseveo,
        p.pricing.plans,
        // "Does Perseveo use AI?" is answered "No."; the rest of the FAQ never names AI.
        p.faq.filter((f) => !/use AI\?$/.test(f.q)),
        p.cta,
        p.features.rows.map((r) => r.values[0]),
      ]),
    ]);
    expect(perseveoCopy).not.toMatch(/\bPro\b|\bAI\b|artificial intelligence/);
    const prices = perseveoCopy.match(/[$€]\d+(\.\d+)?/g) ?? [];
    for (const price of prices) expect(["$0", "$2.99", "€2.99", "$29.99", "€29.99"], price).toContain(price);
  });

  it("says plainly that several projects need Plus wherever a page relies on them", () => {
    for (const p of FOR_PAGES) {
      for (const f of p.faq) {
        if (/more than one|several|two (channels|instruments)/i.test(f.q)) expect(f.a, `${p.slug}: ${f.q}`).toMatch(/^Yes, with Perseveo Plus\..*free plan covers one project/);
      }
      for (const s of p.stories) {
        if (/(projects|a project for each)/.test(s.scenario)) expect(s.scenario, `${p.slug}: ${s.name}`).toMatch(/Perseveo Plus/);
      }
    }
    const multi = FOR_PAGES.find((p) => p.slug === "multiple-projects")!;
    expect(JSON.stringify(multi.helps)).toMatch(/free plan covers one project/);
    const founders = FOR_PAGES.find((p) => p.slug === "entrepreneurs")!;
    expect(JSON.stringify(founders.helps)).toMatch(/With Perseveo Plus, make a project for each area/);
    const goal = page.faq.find((f) => f.q === "Can I plan more than one goal?")!;
    expect(goal.a).toMatch(/^Yes, with Perseveo Plus\..*free plan covers one project\.$/);
  });

  it("sets the title as absolute, with no suffix", async () => {
    const m = await compareRoute.generateMetadata(params(page.slug) as never);
    expect(m.title).toEqual({ absolute: page.title });
    expect(page.title.length).toBeLessThanOrEqual(60);
    expect(m.openGraph).toMatchObject({ title: page.title });
  });
});

describe("metadata", () => {
  const meta = async (): Promise<{ path: string; m: Metadata }[]> => [
    ...(await Promise.all(FOR_PAGES.map(async (p) => ({ path: forPath(p.slug), m: await forRoute.generateMetadata(params(p.slug) as never) })))),
    ...(await Promise.all(
      COMPARE_PAGES.map(async (p) => ({ path: comparePath(p.slug), m: await compareRoute.generateMetadata(params(p.slug) as never) })),
    )),
  ];

  it("gives every new page its canonical URL, Open Graph and Twitter card", async () => {
    for (const { path, m } of await meta()) {
      expect(m.alternates).toEqual({ canonical: path });
      expect(m.openGraph).toMatchObject({ url: path, siteName: "Perseveo", images: [expect.objectContaining({ width: 1200, height: 630 })] });
      expect(m.twitter).toMatchObject({ card: "summary_large_image" });
    }
  });

  it("keeps titles, descriptions and canonicals unique across the whole site", async () => {
    const all = [homeMetadata, supportMetadata, privacyMetadata, termsMetadata, deleteMetadata, ...(await meta()).map((x) => x.m)];
    for (const key of ["title", "description"] as const) {
      const values = all.map((m) => JSON.stringify(m[key]));
      expect(new Set(values).size, key).toBe(values.length);
    }
    const canonicals = all.map((m) => JSON.stringify(m.alternates?.canonical));
    expect(new Set(canonicals).size).toBe(canonicals.length);
  });
});

describe("sitemap and robots", () => {
  it("lists every /for and /compare page", () => {
    const urls = sitemap().map((e) => e.url);
    for (const p of allPages) expect(urls).toContain(`${SITE}${p.path}`);
    expect(new Set(urls).size).toBe(urls.length);
  });

  it("lets crawlers reach them", () => {
    const r = robots();
    expect(r.rules).toEqual({ userAgent: "*", allow: "/" });
    expect(JSON.stringify(r.rules)).not.toMatch(/disallow/i);
  });
});

describe("links into the new pages", () => {
  it("are in the footer", () => {
    render(<SiteFooter />);
    const footer = screen.getByRole("contentinfo");
    for (const p of allPages) expect(footer.querySelector(`a[href="${p.path}"]`)).not.toBeNull();
  });

  it("are in the home page's 'Who Perseveo is for' section, with one card per page and the compare strip", () => {
    render(<Home />);
    const section = screen.getByRole("heading", { level: 2, name: "Who Perseveo is for" }).closest("section")!;
    expect(section).toHaveAttribute("id", "who-its-for");
    expect(within(section).getAllByRole("heading", { level: 2 })).toHaveLength(1);

    const cards = section.querySelectorAll<HTMLAnchorElement>("a.who-card");
    expect(cards).toHaveLength(FOR_PAGES.length);
    expect(cards).toHaveLength(6);
    FOR_PAGES.forEach((p, i) => {
      const card = cards[i];
      expect(card).toHaveAttribute("href", forPath(p.slug));
      expect(within(card).getByRole("heading", { level: 3, name: p.label })).toBeInTheDocument();
      expect(card).toHaveTextContent(p.teaser);
      expect(card).toHaveTextContent(/see how →/i);
    });

    const compare = within(section).getByRole("link", { name: /comparing apps\? see perseveo vs ticktick vs timealign/i });
    expect(compare).toHaveAttribute("href", comparePath("perseveo-vs-ticktick-vs-timealign"));
    for (const p of allPages) expect(section.querySelector(`a[href="${p.path}"]`)).not.toBeNull();
  });

  it("sit right after 'How it works' on the home page", () => {
    const { container } = render(<Home />);
    const ids = [...container.querySelectorAll("main > section")].map((s) => s.id).filter(Boolean);
    expect(ids.indexOf("who-its-for")).toBe(ids.indexOf("how") + 1);
  });

  it("each have a short teaser for the home page card", () => {
    for (const p of FOR_PAGES) {
      expect(p.teaser.length).toBeGreaterThan(20);
      expect(p.teaser.length).toBeLessThanOrEqual(100);
    }
    expect(new Set(FOR_PAGES.map((p) => p.teaser)).size).toBe(FOR_PAGES.length);
  });
});

describe("ExampleStory", () => {
  const story = { name: "Maya", situation: "preparing for finals", scenario: "Maya splits her week into four evening blocks." };

  it("shows the label, first name, situation and scenario, with no image, quote or rating", () => {
    const { container } = render(<ExampleStory story={story} />);
    expect(screen.getByText("Example story")).toBeVisible();
    expect(screen.getByRole("heading", { name: "Maya, preparing for finals" })).toBeInTheDocument();
    expect(screen.getByText(story.scenario)).toBeInTheDocument();
    expect(container.querySelector("img, svg, blockquote, q, [itemtype], [itemprop]")).toBeNull();
    expect(container.textContent).not.toMatch(/[“”★]/);
  });

  it("renders the section heading and the visible note above the stories", () => {
    const { container } = render(<ExampleStories stories={[story]} />);
    expect(screen.getByRole("heading", { level: 2, name: "How people might use Perseveo" })).toBeInTheDocument();
    expect(screen.getByText("Illustrative examples, not customer reviews.")).toBeVisible();
    expect(container.querySelector('script[type="application/ld+json"]')).toBeNull();
  });
});

/*
  Cosmin (PR #83): Perseveo has no web app. The marketing site stays, but no
  page may say the app runs in a browser. Competitors' platform lists (TickTick
  has a web app) are facts about them and are allowed in their own column.
*/
describe("no web app claims", () => {
  const WEB_CLAIM = /and the web|or the web|on the web|,\s*web\b|\bweb app|\bweb version|in (a|your) browser/i;

  /** Page text without the competitor columns of the comparison table. */
  function perseveoText(container: HTMLElement) {
    const copy = container.cloneNode(true) as HTMLElement;
    copy.querySelectorAll(".compare-table td:not(.is-perseveo)").forEach((td) => td.remove());
    const jsonLd = [...copy.querySelectorAll('script[type="application/ld+json"]')].map((s) => s.textContent).join(" ");
    return `${copy.textContent} ${jsonLd}`;
  }

  it("on the home page", () => {
    const { container } = render(<Home />);
    expect(perseveoText(container)).not.toMatch(WEB_CLAIM);
    expect(JSON.stringify(homeMetadata)).not.toMatch(WEB_CLAIM);
  });

  it("in the footer", () => {
    const { container } = render(<SiteFooter />);
    expect(container.textContent).not.toMatch(WEB_CLAIM);
  });

  it.each(FOR_PAGES.map((p) => p.slug))("on /for/%s, its JSON-LD and metadata", async (slug) => {
    const { container } = await renderFor(slug);
    expect(perseveoText(container)).not.toMatch(WEB_CLAIM);
    expect(container.textContent).not.toMatch(/\bweb\b/i);
    expect(JSON.stringify(await forRoute.generateMetadata(params(slug) as never))).not.toMatch(WEB_CLAIM);
  });

  it.each(COMPARE_PAGES.map((p) => p.slug))("on /compare/%s, its JSON-LD and metadata", async (slug) => {
    const { container } = await renderCompare(slug);
    expect(perseveoText(container)).not.toMatch(WEB_CLAIM);
    expect(JSON.stringify(await compareRoute.generateMetadata(params(slug) as never))).not.toMatch(WEB_CLAIM);
    const page = COMPARE_PAGES.find((p) => p.slug === slug)!;
    // Perseveo's own platform cell and every non-table string in the data.
    for (const row of page.features.rows) expect(row.values[0]).not.toMatch(/\bweb\b/i);
    expect(JSON.stringify({ ...page, features: null })).not.toMatch(/\bweb\b/i);
  });

  it("the test catches a web claim", () => {
    for (const bad of ["Free on iPhone, iPad, Android and the web.", "iPhone, iPad, Android, web; works offline", "The web app has none."]) {
      expect(bad).toMatch(WEB_CLAIM);
    }
    expect("Free on iPhone, iPad and Android.").not.toMatch(WEB_CLAIM);
  });
});
