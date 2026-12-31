import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { CtaSection, FaqSection, RelatedPages } from "@/components/ContentSections";
import { GetAppButton } from "@/components/GetAppButton";
import { HeroStoreCta } from "@/components/StoreCta";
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
  // The title already names Perseveo, so it is used as is (no " · Perseveo" suffix).
  return pageMetadata({ title: page.title, description: page.description, path: comparePath(page.slug), absoluteTitle: true });
}

/** The product whose column the feature table highlights. */
const PERSEVEO = "Perseveo";

/** `text` with the first `highlight` shown in the brand colour. */
function HighlightedText({ text, highlight }: { text: string; highlight?: string }) {
  const at = highlight ? text.indexOf(highlight) : -1;
  if (!highlight || at < 0) return text;
  return (
    <>
      {text.slice(0, at)}
      <strong className="brand-word">{highlight}</strong>
      {text.slice(at + highlight.length)}
    </>
  );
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
          <p className="hero-lead">
            <HighlightedText text={page.hero.lead} highlight={page.hero.highlight} />
          </p>
          <HeroStoreCta />
          <p className="hero-note">{page.hero.note}</p>
        </section>

        <section className="choose" aria-labelledby="choose-title">
          <h2 id="choose-title">{page.choose.heading}</h2>
          <ul className="choose-list">
            {page.choose.items.map((c) => (
              <li key={c.product}>
                <strong>Choose {c.product}</strong> {c.text}
              </li>
            ))}
          </ul>
        </section>

        <section className="how" aria-labelledby="perseveo-title">
          <h2 id="perseveo-title">{page.perseveo.heading}</h2>
          <ol className="steps">
            {page.perseveo.points.map((s, i) => (
              <li key={s.title} className={`step step-${(i % 3) + 1}`}>
                <span className="step-number" aria-hidden="true">
                  {i + 1}
                </span>
                <div>
                  <h3>{s.title}</h3>
                  <p>{s.body}</p>
                </div>
              </li>
            ))}
          </ol>
        </section>

        <section className="recovery" aria-labelledby="recovery-title" data-analytics-placement="recovery">
          <h2 id="recovery-title">{page.recovery.heading}</h2>
          {page.recovery.paragraphs.map((p) => (
            <p key={p}>{p}</p>
          ))}
          <GetAppButton>{page.recovery.button}</GetAppButton>
        </section>

        <section className="compare-features" aria-labelledby="features-title">
          <h2 id="features-title">{page.features.heading}</h2>
          <div className="table-scroll" tabIndex={0} role="region" aria-labelledby="features-title">
            <table className="compare-table">
              <thead>
                <tr>
                  <th scope="col">
                    <span className="visually-hidden">Feature</span>
                  </th>
                  {page.products.map((p) => (
                    <th key={p} scope="col" className={p === PERSEVEO ? "is-perseveo" : undefined}>
                      {p}
                    </th>
                  ))}
                </tr>
              </thead>
              <tbody>
                {page.features.rows.map((row) => (
                  <tr key={row.feature}>
                    <th scope="row">{row.feature}</th>
                    {row.values.map((v, i) => (
                      <td key={page.products[i]} className={page.products[i] === PERSEVEO ? "is-perseveo" : undefined}>
                        {v}
                      </td>
                    ))}
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
          <p className="table-footnote">{page.features.footnote}</p>
        </section>

        <section className="pricing" aria-labelledby="pricing-title">
          <h2 id="pricing-title">{page.pricing.heading}</h2>
          <ul className="pricing-grid plan-cards" aria-label="Perseveo plans">
            {page.pricing.plans.map((plan) => (
              <li key={plan.name} className="price-card plan-card">
                <h3>{plan.name}</h3>
                <p className="price">
                  {plan.prices.map((line, i) => (
                    <span key={line} className="price-line">
                      {i > 0 && " "}
                      {line}
                    </span>
                  ))}
                </p>
                <ul>
                  {plan.includes.map((item) => (
                    <li key={item}>{item}</li>
                  ))}
                </ul>
                {plan.note && <p className="plan-note">{plan.note}</p>}
              </li>
            ))}
          </ul>
          {page.pricing.paragraphs.map((p) => (
            <p key={p}>{p}</p>
          ))}
          <p className="sources">
            Sources:{" "}
            {page.pricing.sources.map((s, i) => (
              <span key={s.url}>
                {i > 0 && ", "}
                <a href={s.url} rel="noopener noreferrer">
                  {s.label}
                </a>
              </span>
            ))}
            . US prices; store prices vary by country and change often.
          </p>
        </section>

        <section className="alternatives" aria-labelledby="alternatives-title">
          <h2 id="alternatives-title">{page.alternatives.heading}</h2>
          {page.alternatives.paragraphs.map((p) => (
            <p key={p}>{p}</p>
          ))}
        </section>

        <FaqSection faq={page.faq} />
        <CtaSection cta={page.cta} />
        <RelatedPages currentPath={path} />
      </main>
    </>
  );
}
