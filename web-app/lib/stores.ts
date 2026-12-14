/**
 * The live store listings. They drive the official badges (hero, closing
 * band, /support), the footer's "Get the app" links, the sticky install bar
 * on phones, the Smart App Banner (`apple-itunes-app`) and the store URLs
 * in the JSON-LD. The App Store URL has no country segment (/ro/, /us/), so
 * Apple sends every visitor to their own storefront.
 */
export type Stores = {
  /** Numeric App Store id (App Store Connect → App Information → Apple ID). */
  appStoreId: string;
  appStoreUrl: string;
  playStoreUrl: string;
};

export const STORES: Stores = {
  appStoreId: "6840350118",
  appStoreUrl: "https://apps.apple.com/app/perseveo/id6840350118",
  playStoreUrl: "https://play.google.com/store/apps/details?id=ro.csm.perseveo",
};

/** Store URLs, for JSON-LD `sameAs` and `downloadUrl`. */
export function storeUrls(stores: Stores = STORES): string[] {
  return [stores.appStoreUrl, stores.playStoreUrl];
}

export type Platform = "ios" | "android" | "other";

/** iPhone, iPad (also iPadOS's desktop-class Safari) and Android from a user agent. */
export function detectPlatform(userAgent: string, maxTouchPoints = 0): Platform {
  if (/android/i.test(userAgent)) return "android";
  if (/iphone|ipad|ipod/i.test(userAgent)) return "ios";
  if (/macintosh/i.test(userAgent) && maxTouchPoints > 1) return "ios";
  return "other";
}
