import Link from "next/link";
import { COMPARE_PAGES, comparePath } from "@/lib/content/compare";
import { FOR_PAGES, forPath } from "@/lib/content/for";

/** Decorative icon per /for page; a new page without one gets the fallback. */
const ICONS: Record<string, string> = {
  students: "🎓",
  "side-projects": "🛠️",
  "content-creators": "🎬",
  "learning-an-instrument": "🎸",
  "multiple-projects": "🧩",
  entrepreneurs: "💼",
};
const FALLBACK_ICON = "🎯";

/**
 * The home page's "Who Perseveo is for" section (id "who-its-for", linked
 * from the header). One card per /for page and a strip per comparison
 * page, both read from lib/content so new pages show up here on their own.
 */
export function WhoItsFor() {
  return (
    <section id="who-its-for" className="who-its-for" aria-labelledby="who-title">
      <h2 id="who-title">Who Perseveo is for</h2>
      <p className="who-intro">One goal, a booked week and a kind way back. Here’s how that looks for you.</p>
      <ul className="who-grid">
        {FOR_PAGES.map((p) => (
          <li key={p.slug}>
            <Link href={forPath(p.slug)} className="who-card">
              <span className="who-icon" aria-hidden="true">
                {ICONS[p.slug] ?? FALLBACK_ICON}
              </span>
              <h3>{p.label}</h3>
              <p>{p.teaser}</p>
              <span className="who-more">
                See how{"\u00a0"}<span aria-hidden="true">→</span>
              </span>
            </Link>
          </li>
        ))}
      </ul>
      {COMPARE_PAGES.map((p) => (
        <Link key={p.slug} href={comparePath(p.slug)} className="who-compare">
          <span className="who-compare-lead">Comparing apps?</span>{" "}
          <span className="who-compare-link">
            See {p.label}{"\u00a0"}<span aria-hidden="true">→</span>
          </span>
        </Link>
      ))}
    </section>
  );
}
