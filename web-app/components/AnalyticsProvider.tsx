"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { createContext, useCallback, useContext, useEffect, useMemo, useState } from "react";
import { classifyLink, readAnalyticsConfig, readConsent, writeConsent, type Consent } from "@/lib/analytics";
import { denyAnalytics, grantAnalytics, startAnalytics, track, trackPageview } from "@/lib/posthog";

interface ConsentState {
  /** False when no PostHog key was built in: no banner, no settings link. */
  enabled: boolean;
  consent: Consent | null;
  openSettings: () => void;
}

const ConsentContext = createContext<ConsentState>({
  enabled: false,
  consent: null,
  openSettings: () => {},
});

export function useConsent(): ConsentState {
  return useContext(ConsentContext);
}

/**
 * The App Router analytics provider (root layout): starts PostHog after
 * mount (never on the server), sends a pageview for every route, tracks
 * store and mailto clicks, and shows the cookie banner until a choice.
 */
export function AnalyticsProvider({ children }: { children: React.ReactNode }) {
  const config = useMemo(() => readAnalyticsConfig(), []);
  const pathname = usePathname();
  const [mounted, setMounted] = useState(false);
  const [consent, setConsent] = useState<Consent | null>(null);
  const [bannerOpen, setBannerOpen] = useState(false);

  useEffect(() => {
    if (!config) return;
    const stored = readConsent();
    startAnalytics(config, stored);
    // localStorage is only readable after mount.
    /* eslint-disable react-hooks/set-state-in-effect */
    setConsent(stored);
    setBannerOpen(stored === null);
    setMounted(true);
    /* eslint-enable react-hooks/set-state-in-effect */
  }, [config]);

  // Every route, including client-side navigations.
  useEffect(() => {
    if (mounted) trackPageview();
  }, [mounted, pathname]);

  useEffect(() => {
    if (!config) return;
    function onClick(e: MouseEvent) {
      const anchor = (e.target as Element | null)?.closest?.("a[href]");
      if (!anchor) return;
      const placement =
        anchor.closest("[data-analytics-placement]")?.getAttribute("data-analytics-placement") ?? "page";
      const click = classifyLink(anchor.getAttribute("href") ?? "", placement);
      if (click) track(click.event, click.properties);
    }
    document.addEventListener("click", onClick, true);
    return () => document.removeEventListener("click", onClick, true);
  }, [config]);

  const choose = useCallback(
    (choice: Consent) => {
      if (!config) return;
      writeConsent(choice);
      if (choice === "granted") grantAnalytics(config);
      else denyAnalytics();
      setConsent(choice);
      setBannerOpen(false);
    },
    [config],
  );

  const openSettings = useCallback(() => setBannerOpen(true), []);
  const value = useMemo(
    () => ({ enabled: Boolean(config), consent, openSettings }),
    [config, consent, openSettings],
  );

  return (
    <ConsentContext.Provider value={value}>
      {children}
      {config && mounted && bannerOpen && (
        <CookieBanner consent={consent} onChoose={choose} onClose={consent ? () => setBannerOpen(false) : undefined} />
      )}
    </ConsentContext.Provider>
  );
}

export function CookieBanner({
  consent,
  onChoose,
  onClose,
}: {
  consent: Consent | null;
  onChoose: (c: Consent) => void;
  onClose?: () => void;
}) {
  return (
    <section className="cookie-banner" role="region" aria-labelledby="cookie-banner-title" data-testid="cookie-banner">
      <h2 id="cookie-banner-title">Cookies, only if you say yes</h2>
      <p>
        We use PostHog (EU) to count visits and see which pages help. Until
        you choose, nothing is stored on your device. <strong>Accept</strong>{" "}
        lets it remember your browser with a cookie; <strong>Decline</strong>{" "}
        turns analytics off. No ads, no personal data.{" "}
        <Link href="/privacy#website">Privacy policy</Link>
      </p>
      {consent && (
        <p className="cookie-current" data-testid="cookie-current">
          Your current choice: {consent === "granted" ? "accepted" : "declined"}.
        </p>
      )}
      <div className="cookie-actions">
        <button type="button" className="pill quiet" onClick={() => onChoose("denied")}>
          Decline
        </button>
        <button type="button" className="pill" onClick={() => onChoose("granted")}>
          Accept
        </button>
        {onClose && (
          <button type="button" className="cookie-close" onClick={onClose} aria-label="Close cookie settings">
            ×
          </button>
        )}
      </div>
    </section>
  );
}

/** "Cookie settings" for the shared footer; hidden when analytics is off. */
export function CookieSettingsLink() {
  const { enabled, openSettings } = useConsent();
  if (!enabled) return null;
  return (
    <>
      <span aria-hidden="true"> · </span>
      <button type="button" className="footer-link-button" onClick={openSettings}>
        Cookie settings
      </button>
    </>
  );
}
