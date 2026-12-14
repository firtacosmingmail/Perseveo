/**
 * Website analytics (PostHog EU), consent-gated.
 *
 * Consent design (GDPR; most visitors are in the EU):
 * - No key at build time: nothing loads, no banner, no "Cookie settings".
 * - No choice yet: PostHog runs with `persistence: "memory"`, so nothing is
 *   stored on the device (no cookie, no localStorage). Each page load is a
 *   new anonymous visitor; we only learn which pages are viewed.
 * - Accept: switch to `localStorage+cookie` (host-only cookie on this
 *   domain), so repeat visits are recognised.
 * - Decline: analytics OFF (opt-out). Nothing more is sent in this visit,
 *   PostHog's own storage is cleared, and on later visits PostHog is not
 *   even loaded. We chose opt-out over "cookieless" for Decline because it
 *   is what a visitor expects from that button.
 * - The choice itself is kept in localStorage (CONSENT_KEY), which is
 *   strictly necessary to remember it. "Cookie settings" in the footer
 *   reopens the banner.
 *
 * Events carry no personal data: no email, no ids, no typed text. URLs of
 * the delete-account callback lose their query and hash (the sign-in code).
 */

export const CONSENT_KEY = "perseveo.analytics-consent";
export const DEFAULT_POSTHOG_HOST = "https://eu.i.posthog.com";

export type Consent = "granted" | "denied";

export interface AnalyticsConfig {
  key: string;
  host: string;
}

/** NEXT_PUBLIC_POSTHOG_KEY / NEXT_PUBLIC_POSTHOG_HOST, inlined at build time. */
export function readAnalyticsConfig(): AnalyticsConfig | null {
  const key = (process.env.NEXT_PUBLIC_POSTHOG_KEY ?? "").trim();
  if (!key) return null;
  const host = (process.env.NEXT_PUBLIC_POSTHOG_HOST ?? "").trim().replace(/\/+$/, "");
  return { key, host: host || DEFAULT_POSTHOG_HOST };
}

export function readConsent(storage: Storage | undefined = safeLocalStorage()): Consent | null {
  try {
    const v = storage?.getItem(CONSENT_KEY);
    return v === "granted" || v === "denied" ? v : null;
  } catch {
    return null;
  }
}

export function writeConsent(consent: Consent, storage: Storage | undefined = safeLocalStorage()): void {
  try {
    storage?.setItem(CONSENT_KEY, consent);
  } catch {
    // Private mode or storage blocked: the choice lasts for this page only.
  }
}

function safeLocalStorage(): Storage | undefined {
  try {
    return typeof window === "undefined" ? undefined : window.localStorage;
  } catch {
    return undefined;
  }
}

/** Removes PostHog's own cookies and localStorage entries (after Decline). */
export function clearPostHogStorage(): void {
  if (typeof window === "undefined") return;
  try {
    const ls = window.localStorage;
    for (let i = ls.length - 1; i >= 0; i--) {
      const k = ls.key(i);
      if (k && k.startsWith("ph_")) ls.removeItem(k);
    }
  } catch {
    // ignore
  }
  for (const part of document.cookie.split(";")) {
    const name = part.split("=")[0]?.trim();
    if (name && name.startsWith("ph_")) {
      document.cookie = `${name}=; Max-Age=0; path=/; SameSite=Lax`;
    }
  }
}

const CALLBACK_URL = /(\/delete-account\/callback)[?#][^\s"']*/g;

/** Drops the query and hash from delete-account callback URLs (the sign-in code). */
export function sanitizeUrl(value: string): string {
  return value.replace(CALLBACK_URL, "$1");
}

function sanitizeRecord(record: Record<string, unknown> | undefined): void {
  if (!record) return;
  for (const [k, v] of Object.entries(record)) {
    if (typeof v === "string") record[k] = sanitizeUrl(v);
  }
}

/** PostHog `before_send` hook: every URL-like property is cleaned. */
export function sanitizeEvent<
  T extends { properties?: Record<string, unknown>; $set?: Record<string, unknown>; $set_once?: Record<string, unknown> },
>(event: T | null): T | null {
  if (!event) return event;
  sanitizeRecord(event.properties);
  sanitizeRecord(event.$set);
  sanitizeRecord(event.$set_once);
  return event;
}

export type StoreName = "app_store" | "google_play";
export type MailTopic = "support" | "account_deletion" | "launch_notify" | "other";

/** What a click on a link means for analytics, or null when it isn't tracked. */
export type LinkClick =
  | { event: "store_link_clicked"; properties: { store: StoreName; placement: string } }
  | { event: "support_email_clicked"; properties: { topic: MailTopic; placement: string } };

export function classifyLink(href: string, placement = "page"): LinkClick | null {
  if (href.startsWith("mailto:")) {
    const subject = decodeSafe(/[?&]subject=([^&]*)/i.exec(href)?.[1] ?? "").toLowerCase();
    const topic: MailTopic = subject.includes("deletion")
      ? "account_deletion"
      : subject.includes("launch")
        ? "launch_notify"
        : subject.includes("support")
          ? "support"
          : "other";
    return { event: "support_email_clicked", properties: { topic, placement } };
  }
  let host: string;
  try {
    host = new URL(href).hostname;
  } catch {
    return null;
  }
  if (host === "apps.apple.com" || host === "itunes.apple.com") {
    return { event: "store_link_clicked", properties: { store: "app_store", placement } };
  }
  if (host === "play.google.com") {
    return { event: "store_link_clicked", properties: { store: "google_play", placement } };
  }
  return null;
}

function decodeSafe(s: string): string {
  try {
    return decodeURIComponent(s.replace(/\+/g, " "));
  } catch {
    return s;
  }
}
