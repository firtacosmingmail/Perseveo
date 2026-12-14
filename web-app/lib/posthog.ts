import posthog from "posthog-js";
import {
  clearPostHogStorage,
  sanitizeEvent,
  sanitizeUrl,
  type AnalyticsConfig,
  type Consent,
} from "@/lib/analytics";

/**
 * The only place that talks to posthog-js (browser only). Every function is
 * a no-op until `startAnalytics` ran, and after the visitor declined.
 */

let started = false;
let active = false;

type Persistence = "memory" | "localStorage+cookie";

function persistenceFor(consent: Consent | null): Persistence {
  return consent === "granted" ? "localStorage+cookie" : "memory";
}

/** Loads PostHog unless the visitor declined. Returns whether it is running. */
export function startAnalytics(config: AnalyticsConfig, consent: Consent | null): boolean {
  if (consent === "denied") return false;
  if (started) return active;
  posthog.init(config.key, {
    api_host: config.host,
    persistence: persistenceFor(consent),
    // A host-only cookie: never shared with other *.csmf.ro sites.
    cross_subdomain_cookie: false,
    // Pageviews are sent by the App Router hook (client navigations too).
    capture_pageview: false,
    capture_pageleave: false,
    // Only the explicit events listed in the README.
    autocapture: false,
    rageclick: false,
    capture_dead_clicks: false,
    capture_heatmaps: false,
    capture_exceptions: false,
    capture_performance: false,
    disable_session_recording: true,
    disable_surveys: true,
    disable_product_tours: true,
    disable_conversations: true,
    disable_web_experiments: true,
    // No feature flags; also avoids loading remote config and extra scripts.
    advanced_disable_flags: true,
    disable_external_dependency_loading: true,
    // Anonymous events only; the site never identifies anyone.
    person_profiles: "identified_only",
    before_send: (event) => sanitizeEvent(event),
  });
  started = true;
  active = true;
  return true;
}

/** Accept: keep PostHog running and let it remember the browser. */
export function grantAnalytics(config: AnalyticsConfig): void {
  if (!started) {
    startAnalytics(config, "granted");
    trackPageview();
    return;
  }
  if (!active) {
    posthog.opt_in_capturing({ captureEventName: false });
    active = true;
  }
  posthog.set_config({ persistence: "localStorage+cookie" });
}

/** Decline: stop sending anything and forget the browser. */
export function denyAnalytics(): void {
  if (started && active) {
    posthog.opt_out_capturing();
    posthog.set_config({ persistence: "memory" });
  }
  active = false;
  clearPostHogStorage();
}

export function isAnalyticsActive(): boolean {
  return active;
}

export function trackPageview(): void {
  if (!active || typeof window === "undefined") return;
  posthog.capture("$pageview", { $current_url: sanitizeUrl(window.location.href) });
}

export type TrackedEvent =
  | "store_link_clicked"
  | "support_email_clicked"
  | "delete_account_link_requested"
  | "delete_account_confirmed";

/** Sends one of the site's events. Properties must never hold personal data. */
export function track(event: TrackedEvent, properties?: Record<string, string>): void {
  if (!active) return;
  posthog.capture(event, properties);
}

/** Tests only. */
export function resetAnalyticsForTests(): void {
  started = false;
  active = false;
}
