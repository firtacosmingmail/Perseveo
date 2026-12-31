import Image from "next/image";
import Link from "next/link";

const NAV = [
  { href: "/#how", label: "How it works" },
  { href: "/#features", label: "Features" },
  { href: "/#plans", label: "Plans" },
  { href: "/#who-its-for", label: "Who it’s for" },
  { href: "/compare/perseveo-vs-ticktick-vs-timealign", label: "Compare" },
  { href: "/#faq", label: "FAQ" },
];

/**
 * Shared header, rendered by the root layout above every page. On phones
 * the links fold into a <details> menu, so it needs no JavaScript.
 */
export function SiteHeader() {
  return (
    <header className="site-header">
      <Link href="/" className="brand-link" aria-label="Perseveo home">
        <Image src="/logo-96.png" alt="" width={40} height={40} className="brand-icon" />
        <span>Perseveo</span>
      </Link>
      <nav aria-label="Main" className="main-nav">
        {NAV.map((n) => (
          <Link key={n.href} href={n.href}>
            {n.label}
          </Link>
        ))}
        <Link href="/#get" className="nav-cta">
          Get the app — free
        </Link>
      </nav>
      <details className="mobile-menu">
        <summary aria-label="Open menu">
          <svg aria-hidden="true" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round">
            <path d="M4 7h16M4 12h16M4 17h16" />
          </svg>
        </summary>
        <nav aria-label="Menu" className="mobile-menu-panel">
          {NAV.map((n) => (
            <Link key={n.href} href={n.href}>
              {n.label}
            </Link>
          ))}
          <Link href="/#get" className="nav-cta">
            Get the app — free
          </Link>
        </nav>
      </details>
    </header>
  );
}
