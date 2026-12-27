import Link from "next/link";
import { BandStoreCta } from "@/components/StoreCta";
import { COMPARE_PAGES, comparePath } from "@/lib/content/compare";
import { FOR_PAGES, forPath } from "@/lib/content/for";
import type { Cta, FaqItem } from "@/lib/content/types";

/* Sections shared by the /for and /compare pages, styled like the landing page. */

export function FaqSection({ faq }: { faq: FaqItem[] }) {
  return (
    <section id="faq" className="faq" aria-labelledby="faq-title">
      <h2 id="faq-title">Questions</h2>
      <div className="faq-list">
        {faq.map((f, i) => (
          <details key={f.q} open={i === 0}>
            <summary>{f.q}</summary>
            <p>{f.a}</p>
          </details>
        ))}
      </div>
    </section>
  );
}

export function CtaSection({ cta }: { cta: Cta }) {
  return (
    <section className="final-cta" aria-labelledby="final-title">
      <div className="final-card">
        <h2 id="final-title">{cta.heading}</h2>
        <p>{cta.body}</p>
        <BandStoreCta />
      </div>
    </section>
  );
}

/** Links to the other /for pages and the comparison pages, leaving out the current one. */
export function RelatedPages({ currentPath }: { currentPath: string }) {
  const forLinks = FOR_PAGES.map((p) => ({ href: forPath(p.slug), label: `Perseveo for ${p.label.toLowerCase()}` }));
  const compareLinks = COMPARE_PAGES.map((p) => ({ href: comparePath(p.slug), label: p.label }));
  const links = [...forLinks, ...compareLinks].filter((l) => l.href !== currentPath);
  if (links.length === 0) return null;
  return (
    <nav className="related" aria-labelledby="related-title">
      <h2 id="related-title">More from Perseveo</h2>
      <ul>
        {links.map((l) => (
          <li key={l.href}>
            <Link href={l.href}>{l.label}</Link>
          </li>
        ))}
      </ul>
    </nav>
  );
}
