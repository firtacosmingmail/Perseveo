import Link from "next/link";
import { CookieSettingsLink } from "@/components/AnalyticsProvider";
import { GetTheAppLinks } from "@/components/StoreCta";
import { COMPARE_PAGES, comparePath } from "@/lib/content/compare";
import { FOR_PAGES, forPath } from "@/lib/content/for";

/** Shared footer, rendered by the root layout under every page. */
export function SiteFooter() {
  return (
    <footer className="site-footer">
      <div className="site-footer-inner">
        <nav aria-label="Footer">
          <Link href="/support">Support</Link>
          <span aria-hidden="true"> · </span>
          <Link href="/privacy">Privacy</Link>
          <span aria-hidden="true"> · </span>
          <Link href="/terms">Terms</Link>
          <span aria-hidden="true"> · </span>
          <Link href="/delete-account">Delete account</Link>
          <CookieSettingsLink />
        </nav>
        <nav aria-label="Use cases and comparisons" className="footer-pages">
          <p>
            Perseveo for:{" "}
            {FOR_PAGES.map((p, i) => (
              <span key={p.slug}>
                {i > 0 && <span aria-hidden="true"> · </span>}
                <Link href={forPath(p.slug)}>{p.label}</Link>
              </span>
            ))}
          </p>
          <p>
            Compare:{" "}
            {COMPARE_PAGES.map((p, i) => (
              <span key={p.slug}>
                {i > 0 && <span aria-hidden="true"> · </span>}
                <Link href={comparePath(p.slug)}>{p.label}</Link>
              </span>
            ))}
          </p>
        </nav>
        <GetTheAppLinks />
        <span>© 2026 VV Software · Perseveo</span>
      </div>
    </footer>
  );
}
