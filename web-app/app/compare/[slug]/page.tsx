import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { CtaSection, FaqSection, RelatedPages } from "@/components/ContentSections";
import { COMPARE_PAGES, comparePath, getComparePage } from "@/lib/content/compare";
import { faqPageJsonLd, jsonLdString } from "@/lib/jsonld";
import { pageMetadata } from "@/lib/site";

/** Only the pages in lib/content/compare.ts exist; any other slug is a 404. */
export const dynamicParams = false;

export function generateStaticParams() {
  return COMPARE_PAGES.map((p) => ({ slug: p.slug }));
}

export async function generateMetadata({ params }: PageProps<"/compare/[slug]">): Promise<Metadata> {
  const page = getComparePage((await params).slug);
  if (!page) return {};
  return pageMetadata({ title: page.title, description: page.description, path: comparePath(page.slug) });
}

/* Comparison page, e.g. /compare/perseveo-vs-ticktick-vs-timealign. Copy lives in lib/content/compare.ts. */
export default async function ComparePage({ params }: PageProps<"/compare/[slug]">) {
  const page = getComparePage((await params).slug);
  if (!page) notFound();
  const path = comparePath(page.slug);

  return (
    <>
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: jsonLdString(faqPageJsonLd(page.faq, path)) }} />
      <main id="main" className="landing content-page">
        <section className="content-hero" aria-labelledby="hero-title">
          <p className="eyebrow-chip">{page.hero.eyebrow}</p>
          <h1 id="hero-title">{page.hero.heading}</h1>
          <p className="hero-lead">{page.hero.lead}</p>
          <p className="who-for">{page.whoFor}</p>
        </section>

        <section className="compare-features" aria-labelledby="features-title">
          <h2 id="features-title">Features side by side</h2>
          <div className="table-scroll" tabIndex={0} role="region" aria-labelledby="features-title">
            <table className="compare-table">
              <thead>
                <tr>
                  <th scope="col">Feature</th>
                  {page.products.map((p) => (
                    <th key={p} scope="col">
                      {p}
                    </th>
                  ))}
                </tr>
              </thead>
              <tbody>
                {page.features.map((row) => (
                  <tr key={row.feature}>
                    <th scope="row">{row.feature}</th>
                    {row.values.map((v, i) => (
                      <td key={page.products[i]}>{v}</td>
                    ))}
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>

        <section className="strengths" aria-labelledby="strengths-title">
          <h2 id="strengths-title">Where each one is stronger</h2>
          <div className="strengths-grid">
            {page.strengths.map((s) => (
              <div key={s.product} className="strength">
                <h3>{s.heading}</h3>
                <ul>
                  {s.points.map((p) => (
                    <li key={p}>{p}</li>
                  ))}
                </ul>
              </div>
            ))}
          </div>
        </section>

        <section className="pricing" aria-labelledby="pricing-title">
          <h2 id="pricing-title">Prices</h2>
          {page.pricing.intro && <p className="section-intro">{page.pricing.intro}</p>}
          <p className="last-checked">
            <strong>Last checked: {page.pricing.lastChecked}</strong>
          </p>
          <div className="pricing-grid">
            {page.pricing.rows.map((r) => (
              <div key={r.product} className="price-card">
                <h3>{r.product}</h3>
                <p className="price">{r.price}</p>
                {r.note && <p>{r.note}</p>}
                <p className="sources">
                  Source:{" "}
                  {r.sources.map((s, i) => (
                    <span key={s.url}>
                      {i > 0 && ", "}
                      <a href={s.url} rel="noopener noreferrer">
                        {s.label}
                      </a>
                    </span>
                  ))}
                </p>
              </div>
            ))}
          </div>
        </section>

        <FaqSection faq={page.faq} />
        <CtaSection cta={page.cta} />
        <RelatedPages currentPath={path} />
      </main>
    </>
  );
}
