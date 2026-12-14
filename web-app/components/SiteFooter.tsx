import Link from "next/link";
import { CookieSettingsLink } from "@/components/AnalyticsProvider";
import { GetTheAppLinks } from "@/components/StoreCta";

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
        <GetTheAppLinks />
        <span>© 2026 VV Software · Perseveo</span>
      </div>
    </footer>
  );
}
