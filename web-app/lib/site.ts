import type { Metadata } from "next";

export const SITE_URL = "https://perseveo.csmf.ro";
export const TAGLINE = "Finish one goal, one block at a time.";
export const SUPPORT_EMAIL = "vvsoftware2022@gmail.com";

/**
 * Open Graph for one page. Next replaces (not merges) the layout's
 * openGraph when a page sets its own, so every page repeats the image.
 */
export function openGraph(title: string, description: string, path: string): Metadata["openGraph"] {
  return {
    title,
    description,
    url: path,
    siteName: "Perseveo",
    type: "website",
    locale: "en_US",
    images: [{ url: "/og-image.png", width: 1024, height: 500, alt: `Perseveo: ${TAGLINE}` }],
  };
}
