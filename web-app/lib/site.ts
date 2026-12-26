import type { Metadata } from "next";

export const SITE_URL = "https://perseveo.csmf.ro";
export const SITE_NAME = "Perseveo";
export const PUBLISHER = "VV Software";
/** The App Store subtitle (docs/store/app-store-listing.md). */
export const TAGLINE = "Plan it, book it, finish it";
export const SUPPORT_EMAIL = "vvsoftware2022@gmail.com";

/** Home page title and description: search terms first, ≤ 60 / ≤ 155 characters. */
export const HOME_TITLE = "Perseveo — Goal Planner & Focus Timer for iPhone and Android";
export const HOME_DESCRIPTION =
  "Pick one goal and Perseveo books the time for it: a nudge before each block, a focus timer when it starts, a kind way back when plans change. Free plan.";

/** 1200×630 share card, drawn from the landing page's hero (see README). */
export const OG_IMAGE = {
  url: "/og-image.png",
  width: 1200,
  height: 630,
  alt: "Perseveo: Finish the goal you keep putting off. The Today screen on a phone.",
};

/**
 * EFFECTIVE DATE of the Terms of Service (/terms). It must be the day the
 * page goes live: update it at merge/deploy time if that is not this date.
 * 26 December 2026: the plans and subscriptions revision (section 6); its
 * PR waits until the subscriptions are live, so set the deploy day on merge.
 */
export const TERMS_EFFECTIVE_DATE = "26 December 2026";

/**
 * Open Graph for one page. Next replaces (not merges) the layout's
 * openGraph when a page sets its own, so every page repeats the image.
 */
export function openGraph(title: string, description: string, path: string): Metadata["openGraph"] {
  return {
    title,
    description,
    url: path,
    siteName: SITE_NAME,
    type: "website",
    locale: "en_US",
    images: [OG_IMAGE],
  };
}

/** Title, description, canonical URL, Open Graph and Twitter card for one page. */
export function pageMetadata(opts: {
  title: string;
  /** The title used for social cards (defaults to "<title> · Perseveo"). */
  socialTitle?: string;
  description: string;
  path: string;
  absoluteTitle?: boolean;
}): Metadata {
  const social = opts.socialTitle ?? (opts.absoluteTitle ? opts.title : `${opts.title} · ${SITE_NAME}`);
  return {
    title: opts.absoluteTitle ? { absolute: opts.title } : opts.title,
    description: opts.description,
    // Next prints the root as "https://perseveo.csmf.ro"; for a bare origin that
    // is the same URL as "https://perseveo.csmf.ro/" (RFC 3986), so either is fine.
    alternates: { canonical: opts.path === "/" ? `${SITE_URL}/` : opts.path },
    openGraph: openGraph(social, opts.description, opts.path),
    twitter: {
      card: "summary_large_image",
      title: social,
      description: opts.description,
      images: [OG_IMAGE],
    },
  };
}
