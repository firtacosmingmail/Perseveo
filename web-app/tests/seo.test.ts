import { describe, expect, it, vi } from "vitest";

// next/font only works inside the Next compiler.
vi.mock("next/font/google", () => ({
  Fredoka: () => ({ variable: "font-fredoka" }),
  Nunito: () => ({ variable: "font-nunito" }),
}));

import robots from "@/app/robots";
import sitemap from "@/app/sitemap";
import { metadata as layoutMetadata } from "@/app/layout";
import { metadata as privacyMetadata } from "@/app/privacy/page";
import { metadata as termsMetadata } from "@/app/terms/page";
import { metadata as deleteMetadata } from "@/app/delete-account/page";
import { metadata as callbackMetadata } from "@/app/delete-account/callback/page";
import { metadata as homeMetadata } from "@/app/page";
import { metadata as supportMetadata } from "@/app/support/page";
import nextConfig from "@/next.config";
import { FAQ } from "@/lib/landing";
import { homeJsonLd, jsonLdString } from "@/lib/jsonld";

describe("robots.txt", () => {
  it("allows everything and links the sitemap", () => {
    const r = robots();
    expect(r.rules).toEqual({ userAgent: "*", allow: "/" });
    expect(r.sitemap).toBe("https://perseveo.csmf.ro/sitemap.xml");
  });
});

describe("sitemap.xml", () => {
  it("lists every public page with lastModified, and not the callback", () => {
    const entries = sitemap();
    expect(entries.map((e) => e.url).slice(0, 5)).toEqual([
      "https://perseveo.csmf.ro/",
      "https://perseveo.csmf.ro/support",
      "https://perseveo.csmf.ro/privacy",
      "https://perseveo.csmf.ro/terms",
      "https://perseveo.csmf.ro/delete-account",
    ]);
    expect(entries.map((e) => e.url)).not.toContain("https://perseveo.csmf.ro/delete-account/callback");
    for (const e of entries) expect(e.lastModified).toMatch(/^\d{4}-\d{2}-\d{2}$/);
  });
});

describe("page metadata", () => {
  it("gives every page a unique title", () => {
    const titles = [homeMetadata, supportMetadata, privacyMetadata, termsMetadata, deleteMetadata, callbackMetadata].map((m) =>
      JSON.stringify(m.title),
    );
    expect(new Set(titles).size).toBe(titles.length);
  });

  it("gives the indexable pages a canonical URL and a 1200×630 share image", () => {
    for (const [m, path] of [
      [homeMetadata, "/"],
      [supportMetadata, "/support"],
      [privacyMetadata, "/privacy"],
      [termsMetadata, "/terms"],
      [deleteMetadata, "/delete-account"],
    ] as const) {
      expect(m.alternates).toEqual({ canonical: path === "/" ? "https://perseveo.csmf.ro/" : path });
      expect(m.openGraph).toMatchObject({ url: path, images: [expect.objectContaining({ width: 1200, height: 630 })] });
      expect(String(m.description).length).toBeLessThanOrEqual(155);
    }
  });

  it("keeps the delete-account callback out of search", () => {
    expect(callbackMetadata.robots).toEqual({ index: false, follow: false });
  });

  it("sets the site URL, the icons and the Twitter card in the layout", () => {
    expect(String(layoutMetadata.metadataBase)).toBe("https://perseveo.csmf.ro/");
    expect(layoutMetadata.icons).toMatchObject({ apple: [expect.objectContaining({ url: "/apple-touch-icon.png" })] });
    expect(layoutMetadata.twitter).toMatchObject({ card: "summary_large_image" });
    // Smart App Banner: <meta name="apple-itunes-app" content="app-id=6840350118">.
    expect(layoutMetadata.itunes).toEqual({ appId: "6840350118" });
    expect(layoutMetadata.openGraph).toMatchObject({ siteName: "Perseveo", type: "website" });
  });
});

describe("JSON-LD", () => {
  const graph = homeJsonLd()["@graph"] as Record<string, unknown>[];
  const byType = (t: string) => graph.find((n) => n["@type"] === t)!;

  it("describes the app with its free and Plus offers, published by VV Software, with no rating", () => {
    const app = byType("MobileApplication");
    expect(app).toMatchObject({
      name: "Perseveo",
      operatingSystem: "iOS, iPadOS, Android",
      applicationCategory: "BusinessApplication",
    });
    // The free plan plus Perseveo Plus monthly and yearly in USD and EUR (issue #61).
    expect(app.offers).toEqual([
      { "@type": "Offer", name: "Free", price: 0, priceCurrency: "USD" },
      { "@type": "Offer", name: "Perseveo Plus, monthly", price: 2.99, priceCurrency: "USD" },
      { "@type": "Offer", name: "Perseveo Plus, yearly", price: 29.99, priceCurrency: "USD" },
      { "@type": "Offer", name: "Perseveo Plus, monthly", price: 2.99, priceCurrency: "EUR" },
      { "@type": "Offer", name: "Perseveo Plus, yearly", price: 29.99, priceCurrency: "EUR" },
    ]);
    expect(app.aggregateRating).toBeUndefined();
    expect(app.review).toBeUndefined();
    expect(byType("Organization")).toMatchObject({ name: "VV Software", logo: "https://perseveo.csmf.ro/icon-512.png" });
    expect(byType("WebSite")).toMatchObject({ url: "https://perseveo.csmf.ro/" });
  });

  it("lists the live store URLs as sameAs and downloadUrl", () => {
    const urls = [
      "https://apps.apple.com/app/perseveo/id6840350118",
      "https://play.google.com/store/apps/details?id=ro.csm.perseveo",
    ];
    expect(byType("Organization").sameAs).toEqual(urls);
    expect(byType("MobileApplication")).toMatchObject({ sameAs: urls, downloadUrl: urls });
  });

  it("marks up exactly the visible FAQ", () => {
    const faq = byType("FAQPage").mainEntity as { name: string; acceptedAnswer: { text: string } }[];
    expect(faq.map((q) => q.name)).toEqual(FAQ.map((f) => f.q));
    expect(faq.map((q) => q.acceptedAnswer.text)).toEqual(FAQ.map((f) => f.a));
  });

  it("escapes < so the script tag can't be closed early", () => {
    expect(jsonLdString({ a: "</script>" })).toBe('{"a":"\\u003c/script>"}');
  });
});

describe("headers", () => {
  it("uses no-referrer only on the delete-account pages", async () => {
    const rules = await nextConfig.headers!();
    const referrer = (source: string) =>
      rules
        .filter((r) => r.source === source)
        .flatMap((r) => r.headers)
        .find((h) => h.key === "Referrer-Policy")?.value;
    expect(referrer("/:path*")).toBe("strict-origin-when-cross-origin");
    expect(referrer("/delete-account")).toBe("no-referrer");
    expect(referrer("/delete-account/:path*")).toBe("no-referrer");
    // The delete-account rules come last, so they win.
    expect(rules.at(-1)!.source).toBe("/delete-account/:path*");
    const all = rules[0].headers.map((h) => h.key);
    expect(all).toEqual(expect.arrayContaining(["X-Frame-Options", "Content-Security-Policy", "X-Content-Type-Options"]));
  });
});
