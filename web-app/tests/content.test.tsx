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

  it("keep titles ≤ 60 characters with the suffix and descriptions ≤ 155", () => {
    for (const p of allPages) {
      expect(`${p.title} · Perseveo`.length, p.path).toBeLessThanOrEqual(60);
      expect(p.description.length, p.path).toBeLessThanOrEqual(155);
      expect(p.description.length, p.path).toBeGreaterThan(50);
    }
  });

  it("give every comparison row one value per product, three products, and a Last checked date", () => {
    for (const p of COMPARE_PAGES) {
      expect(p.products).toEqual(["Perseveo", "TickTick", "TimeAlign"]);
      for (const row of p.features) expect(row.values).toHaveLength(p.products.length);
      expect(p.strengths.map((s) => s.product)).toEqual([...p.products]);
      expect(p.pricing.lastChecked).toMatch(/^\d{1,2} [A-Z][a-z]+ \d{4}$/);
      for (const r of p.pricing.rows) {
        expect(r.sources.length, r.product).toBeGreaterThan(0);
        for (const s of r.sources) expect(s.url).toMatch(/^https:\/\//);
      }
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
    // The web app shows no ads.
    expect(all).not.toMatch(/and on the web, with a few small ads/);
    // Every competitor source on the page is listed in docs/web/compare-sources.md.
    for (const p of COMPARE_PAGES)
      for (const r of p.pricing.rows.filter((r) => r.product !== "Perseveo"))
        for (const s of r.sources) expect(sources, s.url).toContain(s.url);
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
  it("renders the three-column table, strengths, prices with Last checked and sources, FAQ and CTA", async () => {
    const { container } = await renderCompare(page.slug);
    expect(screen.getByRole("heading", { level: 1 })).toHaveTextContent(page.hero.heading);
    const table = screen.getByRole("table");
    const cols = within(table).getAllByRole("columnheader").map((c) => c.textContent);
    expect(cols).toEqual(["Feature", "Perseveo", "TickTick", "TimeAlign"]);
    expect(within(table).getAllByRole("row")).toHaveLength(page.features.length + 1);
    expect(screen.getByRole("heading", { level: 2, name: /where each one is stronger/i })).toBeInTheDocument();
    expect(screen.getByText(`Last checked: ${page.pricing.lastChecked}`)).toBeVisible();
    for (const r of page.pricing.rows) {
      for (const s of r.sources) expect(screen.getByRole("link", { name: s.label })).toHaveAttribute("href", s.url);
    }
    for (const f of page.faq) expect(screen.getByText(f.q)).toBeInTheDocument();
    expect(screen.getByRole("heading", { level: 2, name: page.cta.heading })).toBeInTheDocument();
    expect(container.querySelectorAll('a[href="https://play.google.com/store/apps/details?id=ro.csm.perseveo"]').length).toBeGreaterThan(0);
    const related = screen.getByRole("navigation", { name: /more from perseveo/i });
    for (const p of FOR_PAGES) expect(within(related).getByRole("link", { name: new RegExp(p.label, "i") })).toHaveAttribute("href", forPath(p.slug));
    expectHeadingOrder(container);
  });

  it("has FAQPage JSON-LD only, no Review or rating markup", async () => {
    const { container } = await renderCompare(page.slug);
    expect(jsonLdNodes(container).map((n) => n["@type"])).toEqual(["FAQPage"]);
    expectNoReviewMarkup(container);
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
