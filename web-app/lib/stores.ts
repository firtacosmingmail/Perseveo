/**
 * Store listings. All null until the listings are LIVE (no badges, links,
 * Smart App Banner or QR code before that: docs/store/play-listing.md).
 *
 * At launch fill these in and the page switches by itself: real store
 * links in the hero and the closing band, the right store per phone, a QR
 * code on desktop, the sticky install bar on phones, the Smart App Banner
 * (`apple-itunes-app`) and the store URLs in the JSON-LD `sameAs`.
 */
export type Stores = {
  /** Numeric App Store id, e.g. "6738123456" (App Store Connect → App Information → Apple ID). */
  appStoreId: string | null;
  /** e.g. "https://apps.apple.com/app/id6738123456" */
  appStoreUrl: string | null;
  /** e.g. "https://play.google.com/store/apps/details?id=com.vvs.habitquest" */
  playStoreUrl: string | null;
};

export const STORES: Stores = {
  appStoreId: null,
  appStoreUrl: null,
  playStoreUrl: null,
};

export function anyStoreLive(stores: Stores = STORES): boolean {
  return Boolean(stores.appStoreUrl || stores.playStoreUrl);
}

/** Live store URLs, for JSON-LD `sameAs`. */
export function storeUrls(stores: Stores = STORES): string[] {
  return [stores.appStoreUrl, stores.playStoreUrl].filter((u): u is string => Boolean(u));
}

/** Until launch the CTA is an email "tell me when it's out" (no dead buttons). */
export const NOTIFY_MAILTO =
  "mailto:vvsoftware2022@gmail.com?subject=Tell%20me%20when%20Perseveo%20launches&body=Please%20email%20me%20when%20Perseveo%20is%20in%20the%20stores.";

export type Platform = "ios" | "android" | "other";

/** iPhone, iPad (also iPadOS's desktop-class Safari) and Android from a user agent. */
export function detectPlatform(userAgent: string, maxTouchPoints = 0): Platform {
  if (/android/i.test(userAgent)) return "android";
  if (/iphone|ipad|ipod/i.test(userAgent)) return "ios";
  if (/macintosh/i.test(userAgent) && maxTouchPoints > 1) return "ios";
  return "other";
}
