import Link from "next/link";

/** Shared footer, rendered by the root layout under every page. */
export function SiteFooter() {
  return (
    <footer className="site-footer">
      <nav aria-label="Footer">
        <Link href="/support">Support</Link>
        <span aria-hidden="true"> · </span>
        <Link href="/privacy">Privacy</Link>
        <span aria-hidden="true"> · </span>
        <Link href="/terms">Terms</Link>
        <span aria-hidden="true"> · </span>
        <Link href="/delete-account">Delete account</Link>
        <span aria-hidden="true"> · </span>
        <span>© 2026 VV Software</span>
      </nav>
    </footer>
  );
}
