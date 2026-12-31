import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { CtaSection, FaqSection, RelatedPages } from "@/components/ContentSections";
import { ExampleStories } from "@/components/ExampleStory";
import { HeroStoreCta } from "@/components/StoreCta";
import { FOR_PAGES, forPath, getForPage } from "@/lib/content/for";
import { faqPageJsonLd, jsonLdString } from "@/lib/jsonld";
import { pageMetadata } from "@/lib/site";

/** Only the pages in lib/content/for.ts exist; any other slug is a 404. */
export const dynamicParams = false;

export function generateStaticParams() {
  return FOR_PAGES.map((p) => ({ slug: p.slug }));
}

export async function generateMetadata({ params }: PageProps<"/for/[slug]">): Promise<Metadata> {
  const page = getForPage((await params).slug);
  if (!page) return {};
  return pageMetadata({ title: page.title, description: page.description, path: forPath(page.slug) });
}

/* "Perseveo for …" page. Copy lives in lib/content/for.ts. */
export default async function ForPage({ params }: PageProps<"/for/[slug]">) {
  const page = getForPage((await params).slug);
  if (!page) notFound();
  const path = forPath(page.slug);

  return (
    <>
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: jsonLdString(faqPageJsonLd(page.faq, path)) }} />
      <main id="main" className="landing content-page">
        <section className="content-hero" aria-labelledby="hero-title">
          <p className="eyebrow-chip">{page.hero.eyebrow}</p>
          <h1 id="hero-title">{page.hero.heading}</h1>
          <p className="hero-lead">{page.hero.lead}</p>
          <HeroStoreCta />
        </section>

        <section className="problem" aria-labelledby="problem-title">
          <h2 id="problem-title">{page.problem.heading}</h2>
          {page.problem.paragraphs.map((p) => (
            <p key={p}>{p}</p>
          ))}
        </section>

        <section className="how" aria-labelledby="helps-title">
          <h2 id="helps-title">{page.helps.heading}</h2>
          {page.helps.intro && <p className="section-intro">{page.helps.intro}</p>}
          <ol className="steps">
            {page.helps.points.map((s, i) => (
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

        <section className="example-week" aria-labelledby="week-title">
          <h2 id="week-title">{page.exampleWeek.heading}</h2>
          <p className="section-intro">{page.exampleWeek.intro}</p>
          <dl className="week-list">
            {page.exampleWeek.days.map((d) => (
              <div key={d.day} className="week-day">
                <dt>{d.day}</dt>
                <dd>{d.plan}</dd>
              </div>
            ))}
          </dl>
          {page.exampleWeek.note && <p className="section-note">{page.exampleWeek.note}</p>}
        </section>

        <ExampleStories stories={page.stories} />
        <FaqSection faq={page.faq} />
        <CtaSection cta={page.cta} />
        <RelatedPages currentPath={path} />
      </main>
    </>
  );
}
